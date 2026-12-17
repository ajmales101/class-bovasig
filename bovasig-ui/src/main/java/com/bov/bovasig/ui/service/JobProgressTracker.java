package com.bov.bovasig.ui.service;

import com.bov.bovasig.ui.model.*;

import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Tracks real-time file generation and concatenation progress for a managed Java job execution
 * by parsing structured {@code @@BOVASIG_PROGRESS|...} telemetry lines (with legacy log fallbacks).
 */
public class JobProgressTracker {

    public static final String PROTOCOL_PREFIX = "@@BOVASIG_PROGRESS|";
    private static final int MAX_RECENT_FILES = 400;
    private static final int MAX_BATCH_SAMPLE_FILES = 25;

    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("HH:mm:ss")
            .withZone(ZoneId.systemDefault());

    private static final Pattern LEGACY_XML_DONE = Pattern.compile("XML file generation finished:\\s+([^\\s]+)");
    private static final Pattern LEGACY_BATCH_FILE = Pattern.compile("batch file name:\\s+(.+)$");
    private static final Pattern LEGACY_EMPTY_BATCH = Pattern.compile("Deleted empty batch file:\\s+(.+)$");

    public record ParseResult(boolean protocolLine, boolean significantChange, String milestoneLog) {}

    private final long jobStartedEpochMs;
    private final boolean expectsConcatenation;

    private String currentPhase = "INIT";
    private String activeSubJob;
    private String statusMessage = "Initializing job...";
    private String currentFile;
    private String currentDirectory;
    private String currentCategory;
    private String currentTargetBatch;
    private long updatedAtEpochMs;
    private long sequenceCounter = 0;

    private final PhaseState generation = new PhaseState();
    private final PhaseState concatenation = new PhaseState();
    private final Map<String, CategoryState> categories = new LinkedHashMap<>();
    private final Map<String, BatchState> concatBatches = new LinkedHashMap<>();
    private final Deque<FileState> recentFiles = new ArrayDeque<>();
    private final Map<String, FileState> inFlightFiles = new HashMap<>();
    private boolean multiCategoryConcatMode = false;

    public JobProgressTracker(String jobKey, String mode, long startedEpochMs) {
        this.jobStartedEpochMs = startedEpochMs;
        this.updatedAtEpochMs = startedEpochMs;
        this.expectsConcatenation = doesExpectConcatenation(jobKey, mode);
        if (!this.expectsConcatenation) {
            this.concatenation.status = "SKIPPED";
        }
    }

    private static boolean doesExpectConcatenation(String jobKey, String mode) {
        if (jobKey == null) return false;
        return switch (jobKey) {
            case "xml-bov", "fee-reports" -> mode == null || "batch".equalsIgnoreCase(mode);
            case "loan-statements" -> mode == null || "batch".equalsIgnoreCase(mode) || "smeinvest".equalsIgnoreCase(mode);
            case "vat-invoicing", "eod-handler" -> true;
            default -> false;
        };
    }

    public synchronized ParseResult processLine(String rawLine) {
        if (rawLine == null) {
            return new ParseResult(false, false, null);
        }
        String line = rawLine.trim();
        if (line.startsWith(PROTOCOL_PREFIX)) {
            return handleProtocolLine(line.substring(PROTOCOL_PREFIX.length()));
        }
        return handleLegacyLine(line);
    }

    public synchronized void markTerminalStatus(String jobStatus) {
        long now = System.currentTimeMillis();
        this.updatedAtEpochMs = now;
        this.currentFile = null;
        this.currentCategory = null;
        this.currentTargetBatch = null;

        // Close any still-in-flight file markers cleanly
        for (FileState fs : inFlightFiles.values()) {
            if ("PROCESSING".equals(fs.status)) {
                fs.status = "COMPLETED".equals(jobStatus) ? "COMPLETED" : "FAILED";
                fs.completedEpochMs = now;
            }
        }
        inFlightFiles.clear();

        if ("COMPLETED".equals(jobStatus)) {
            this.currentPhase = "COMPLETED";
            this.statusMessage = "Completed";
            if ("RUNNING".equals(generation.status)) {
                generation.status = "COMPLETED";
                generation.endedEpochMs = now;
                generation.currentFile = null;
            }
            if ("RUNNING".equals(concatenation.status)) {
                concatenation.status = "COMPLETED";
                concatenation.endedEpochMs = now;
                concatenation.currentFile = null;
            } else if ("PENDING".equals(concatenation.status)) {
                concatenation.status = "SKIPPED";
            }
            for (CategoryState cs : categories.values()) {
                if ("RUNNING".equals(cs.status)) {
                    cs.status = "COMPLETED";
                }
            }
            for (BatchState bs : concatBatches.values()) {
                if ("BUILDING".equals(bs.status)) {
                    bs.status = "COMPLETED";
                    bs.completedEpochMs = now;
                }
            }
        } else if ("STOPPED".equals(jobStatus)) {
            this.currentPhase = "STOPPED";
            this.statusMessage = "Stopped by operator";
            if ("RUNNING".equals(generation.status)) {
                generation.status = "FAILED";
                generation.endedEpochMs = now;
            }
            if ("RUNNING".equals(concatenation.status)) {
                concatenation.status = "FAILED";
                concatenation.endedEpochMs = now;
            }
        } else if ("FAILED".equals(jobStatus)) {
            this.currentPhase = "FAILED";
            this.statusMessage = "Execution failed";
            if ("RUNNING".equals(generation.status)) {
                generation.status = "FAILED";
                generation.endedEpochMs = now;
            }
            if ("RUNNING".equals(concatenation.status)) {
                concatenation.status = "FAILED";
                concatenation.endedEpochMs = now;
            }
        }
    }

    private ParseResult handleProtocolLine(String payload) {
        Map<String, String> kv = parseKeyValues(payload);
        String phase = kv.getOrDefault("phase", "").toUpperCase(Locale.ROOT);
        String event = kv.getOrDefault("event", "").toUpperCase(Locale.ROOT);
        long now = System.currentTimeMillis();
        this.updatedAtEpochMs = now;

        switch (event) {
            case "SUBJOB_START" -> {
                String subJob = kv.get("subJob");
                String pid = kv.get("processId");
                this.activeSubJob = subJob;
                this.currentPhase = "INIT";
                this.statusMessage = "Starting " + subJob + (pid != null ? " (PR_ID " + pid + ")" : "");
                return new ParseResult(true, true, "[PROGRESS] Sub-job started: " + subJob + (pid != null ? " (PR_ID=" + pid + ")" : ""));
            }
            case "PHASE_START" -> {
                if ("GENERATION".equals(phase)) {
                    int total = parseInt(kv.get("total"), -1);
                    String dir = kv.get("dir");
                    this.currentPhase = "GENERATION";
                    generation.status = "RUNNING";
                    generation.startedEpochMs = generation.startedEpochMs == 0 ? now : generation.startedEpochMs;
                    generation.completedFiles = 0;
                    generation.totalFiles = total;
                    generation.currentDirectory = dir;
                    this.currentDirectory = dir;
                    this.currentCategory = null;
                    this.currentTargetBatch = null;
                    this.statusMessage = total >= 0
                            ? "Generating " + total + " output file(s)..."
                            : "Generating output files...";
                    return new ParseResult(true, true,
                            "[PROGRESS] File generation started" + (total >= 0 ? " (" + total + " files expected)" : "") + (dir != null ? " -> " + dir : ""));
                } else if ("CONCATENATION".equals(phase)) {
                    String cat = kv.getOrDefault("category", "ALL").toUpperCase(Locale.ROOT);
                    int total = parseInt(kv.get("total"), -1);
                    int totalBatches = parseInt(kv.get("totalBatches"), -1);
                    String dir = kv.get("dir");
                    this.currentPhase = "CONCATENATION";
                    if (generation.status.equals("RUNNING")) {
                        generation.status = "COMPLETED";
                        generation.endedEpochMs = now;
                        generation.currentFile = null;
                    }
                    concatenation.status = "RUNNING";
                    if (concatenation.startedEpochMs == 0) {
                        concatenation.startedEpochMs = now;
                    }
                    concatenation.currentDirectory = dir;
                    this.currentDirectory = dir;

                    if (!"ALL".equals(cat)) {
                        multiCategoryConcatMode = true;
                        this.currentCategory = cat;
                        CategoryState cs = categories.computeIfAbsent(cat, CategoryState::new);
                        cs.status = "RUNNING";
                        cs.completedFiles = 0;
                        cs.totalFiles = Math.max(0, total);
                        cs.totalBatches = Math.max(0, totalBatches);
                        recomputeAggregatedConcatTotals();
                    } else {
                        this.currentCategory = null;
                        concatenation.completedFiles = 0;
                        concatenation.totalFiles = total;
                    }
                    this.statusMessage = "Concatenating " + ("ALL".equals(cat) ? "" : cat + " ")
                            + (total >= 0 ? total + " XML file(s)..." : "XML files...");
                    return new ParseResult(true, true,
                            "[PROGRESS] Concatenation started" + (!"ALL".equals(cat) ? " [" + cat + "]" : "")
                                    + (total >= 0 ? " (" + total + " input files" + (totalBatches > 0 ? ", ~" + totalBatches + " batches" : "") + ")" : ""));
                } else if ("FINALIZING".equals(phase)) {
                    String msg = kv.getOrDefault("message", "Finalizing process...");
                    this.currentPhase = "FINALIZING";
                    this.currentFile = null;
                    this.statusMessage = msg;
                    return new ParseResult(true, true, "[PROGRESS] Finalizing: " + msg);
                }
            }
            case "FILE_START" -> {
                String file = kv.get("file");
                String dir = kv.get("dir");
                String account = kv.get("account");
                String cat = kv.get("category");
                String target = kv.get("target");
                int completed = parseInt(kv.get("completed"), -1);
                int total = parseInt(kv.get("total"), -1);

                this.currentFile = file;
                if (dir != null) this.currentDirectory = dir;
                if (cat != null) this.currentCategory = cat.toUpperCase(Locale.ROOT);
                if (target != null) this.currentTargetBatch = target;

                if ("GENERATION".equals(phase)) {
                    this.currentPhase = "GENERATION";
                    if (!"RUNNING".equals(generation.status)) {
                        generation.status = "RUNNING";
                        if (generation.startedEpochMs == 0) generation.startedEpochMs = now;
                    }
                    generation.currentFile = file;
                    if (dir != null) generation.currentDirectory = dir;
                    if (completed >= 0) generation.completedFiles = Math.max(generation.completedFiles, completed);
                    if (total >= 0) generation.totalFiles = total;
                    this.statusMessage = "Generating " + file;
                } else if ("CONCATENATION".equals(phase)) {
                    this.currentPhase = "CONCATENATION";
                    if (!"RUNNING".equals(concatenation.status)) {
                        concatenation.status = "RUNNING";
                        if (concatenation.startedEpochMs == 0) concatenation.startedEpochMs = now;
                    }
                    concatenation.currentFile = file;
                    if (dir != null) concatenation.currentDirectory = dir;
                    updateConcatCounts(cat, completed, total);
                    if (target != null) {
                        BatchState bs = concatBatches.get(target);
                        if (bs != null) {
                            bs.addSampleFile(file);
                        }
                    }
                    this.statusMessage = "Concatenating " + file + (target != null ? " -> " + target : "");
                }

                FileState fs = new FileState(++sequenceCounter, phase, file, dir,
                        cat != null ? cat.toUpperCase(Locale.ROOT) : null, account, target, "PROCESSING", now);
                pushRecentFile(fs);
                inFlightFiles.put(phase + ":" + file, fs);
                return new ParseResult(true, false, null);
            }
            case "FILE_DONE" -> {
                String file = kv.get("file");
                String dir = kv.get("dir");
                String account = kv.get("account");
                String cat = kv.get("category");
                String target = kv.get("target");
                int completed = parseInt(kv.get("completed"), -1);
                int total = parseInt(kv.get("total"), -1);
                int records = parseInt(kv.get("records"), -1);
                long bytes = parseLong(kv.get("bytes"), -1L);

                if ("GENERATION".equals(phase)) {
                    if (completed >= 0) {
                        generation.completedFiles = completed;
                    } else {
                        generation.completedFiles++;
                    }
                    if (total >= 0) generation.totalFiles = total;
                    if (bytes > 0) generation.bytesWritten += bytes;
                    if (records > 0) generation.recordsProcessed += records;
                } else if ("CONCATENATION".equals(phase)) {
                    updateConcatCounts(cat, completed, total);
                    if (target != null) {
                        BatchState bs = concatBatches.get(target);
                        if (bs != null) {
                            bs.processedInBatch++;
                            bs.addSampleFile(file);
                        }
                    }
                }

                FileState fs = inFlightFiles.remove(phase + ":" + file);
                if (fs == null) {
                    fs = new FileState(++sequenceCounter, phase, file, dir,
                            cat != null ? cat.toUpperCase(Locale.ROOT) : null, account, target, "COMPLETED", now);
                    pushRecentFile(fs);
                } else {
                    fs.status = "COMPLETED";
                }
                fs.completedEpochMs = now;
                if (records >= 0) fs.records = records;
                if (bytes >= 0) fs.bytes = bytes;
                return new ParseResult(true, false, null);
            }
            case "BATCH_START" -> {
                String outFile = kv.get("outputFile");
                String dir = kv.get("dir");
                String cat = kv.getOrDefault("category", "").toUpperCase(Locale.ROOT);
                String prefix = kv.get("prefix");
                int chunkSize = parseInt(kv.get("chunkSize"), -1);
                int completed = parseInt(kv.get("completed"), -1);
                int total = parseInt(kv.get("total"), -1);

                this.currentPhase = "CONCATENATION";
                this.currentTargetBatch = outFile;
                if (dir != null) this.currentDirectory = dir;
                if (!cat.isEmpty()) this.currentCategory = cat;
                if (!"RUNNING".equals(concatenation.status)) {
                    concatenation.status = "RUNNING";
                    if (concatenation.startedEpochMs == 0) concatenation.startedEpochMs = now;
                }
                updateConcatCounts(cat, completed, total);

                if (outFile != null) {
                    BatchState bs = new BatchState(outFile, dir, cat, prefix, chunkSize, now);
                    concatBatches.put(outFile, bs);
                }
                this.statusMessage = "Building batch " + outFile + (chunkSize > 0 ? " (" + chunkSize + " files)" : "");
                return new ParseResult(true, true,
                        "[PROGRESS] Building batch file: " + outFile + (chunkSize > 0 ? " (" + chunkSize + " source files)" : ""));
            }
            case "BATCH_DONE", "BATCH_SKIPPED" -> {
                String outFile = kv.get("outputFile");
                String dir = kv.get("dir");
                String cat = kv.getOrDefault("category", "").toUpperCase(Locale.ROOT);
                String prefix = kv.get("prefix");
                int filesInBatch = parseInt(kv.get("filesInBatch"), -1);
                long bytes = parseLong(kv.get("bytes"), 0L);
                int completed = parseInt(kv.get("completed"), -1);
                int total = parseInt(kv.get("total"), -1);
                boolean skipped = "BATCH_SKIPPED".equals(event);

                updateConcatCounts(cat, completed, total);
                if (!skipped && bytes > 0) {
                    concatenation.bytesWritten += bytes;
                }
                if (outFile != null) {
                    BatchState bs = concatBatches.computeIfAbsent(outFile,
                            k -> new BatchState(outFile, dir, cat, prefix, filesInBatch, now));
                    bs.status = skipped ? "EMPTY_SKIPPED" : "COMPLETED";
                    if (filesInBatch >= 0) {
                        bs.processedInBatch = filesInBatch;
                        if (bs.expectedInBatch <= 0) {
                            bs.expectedInBatch = filesInBatch;
                        }
                    }
                    bs.bytes = Math.max(0L, bytes);
                    bs.completedEpochMs = now;
                }
                if (!cat.isEmpty() && !skipped) {
                    CategoryState cs = categories.computeIfAbsent(cat, CategoryState::new);
                    cs.batchesCompleted++;
                }
                return new ParseResult(true, true,
                        "[PROGRESS] Batch " + (skipped ? "skipped (empty): " : "completed: ") + outFile
                                + (filesInBatch > 0 ? " (" + filesInBatch + " files" + (bytes > 0 ? ", " + formatBytes(bytes) : "") + ")" : ""));
            }
            case "PHASE_DONE" -> {
                if ("GENERATION".equals(phase)) {
                    int completed = parseInt(kv.get("completed"), generation.completedFiles);
                    int total = parseInt(kv.get("total"), Math.max(generation.totalFiles, completed));
                    generation.completedFiles = completed;
                    generation.totalFiles = Math.max(total, completed);
                    generation.status = "COMPLETED";
                    generation.endedEpochMs = now;
                    generation.currentFile = null;
                    this.currentFile = null;
                    this.statusMessage = "File generation complete (" + completed + " files)";
                    return new ParseResult(true, true,
                            "[PROGRESS] File generation complete: " + completed + " file(s) generated");
                } else if ("CONCATENATION".equals(phase)) {
                    String cat = kv.getOrDefault("category", "ALL").toUpperCase(Locale.ROOT);
                    int completed = parseInt(kv.get("completed"), -1);
                    int total = parseInt(kv.get("total"), -1);
                    if (!"ALL".equals(cat) && multiCategoryConcatMode) {
                        CategoryState cs = categories.computeIfAbsent(cat, CategoryState::new);
                        if (completed >= 0) cs.completedFiles = completed;
                        if (total >= 0) cs.totalFiles = Math.max(total, cs.completedFiles);
                        cs.status = "COMPLETED";
                        recomputeAggregatedConcatTotals();
                        // If both FOREIGN and LOCAL are done (or all started categories done), update message
                        this.statusMessage = "Concatenation [" + cat + "] complete (" + cs.completedFiles + " files)";
                        return new ParseResult(true, true,
                                "[PROGRESS] Concatenation [" + cat + "] complete: " + cs.completedFiles + " file(s) merged");
                    } else {
                        if (completed >= 0) concatenation.completedFiles = completed;
                        if (total >= 0) concatenation.totalFiles = Math.max(total, concatenation.completedFiles);
                        concatenation.status = "COMPLETED";
                        concatenation.endedEpochMs = now;
                        concatenation.currentFile = null;
                        this.currentFile = null;
                        this.currentTargetBatch = null;
                        this.statusMessage = "Concatenation complete (" + concatenation.completedFiles + " files)";
                        return new ParseResult(true, true,
                                "[PROGRESS] Concatenation complete: " + concatenation.completedFiles + " file(s) merged");
                    }
                }
            }
            case "FILE_ERROR" -> {
                String file = kv.get("file");
                String error = kv.getOrDefault("error", "Error");
                if ("CONCATENATION".equals(phase)) {
                    concatenation.failedFiles++;
                } else {
                    generation.failedFiles++;
                }
                FileState fs = inFlightFiles.remove(phase + ":" + file);
                if (fs == null) {
                    fs = new FileState(++sequenceCounter, phase, file, currentDirectory, currentCategory, null, currentTargetBatch, "FAILED", now);
                    pushRecentFile(fs);
                } else {
                    fs.status = "FAILED";
                }
                fs.error = error;
                fs.completedEpochMs = now;
                return new ParseResult(true, true, "[PROGRESS ERROR] " + phase + " failed for " + file + ": " + error);
            }
            default -> {
                // ignore unknown event
            }
        }
        return new ParseResult(true, false, null);
    }

    private void updateConcatCounts(String cat, int completed, int total) {
        String normCat = (cat != null && !cat.isBlank()) ? cat.toUpperCase(Locale.ROOT) : null;
        if (multiCategoryConcatMode && normCat != null && !"ALL".equals(normCat)) {
            CategoryState cs = categories.computeIfAbsent(normCat, CategoryState::new);
            if (completed >= 0) cs.completedFiles = Math.max(cs.completedFiles, completed);
            if (total >= 0) cs.totalFiles = Math.max(cs.totalFiles, total);
            recomputeAggregatedConcatTotals();
        } else {
            if (completed >= 0) concatenation.completedFiles = Math.max(concatenation.completedFiles, completed);
            if (total >= 0) concatenation.totalFiles = Math.max(concatenation.totalFiles, total);
            if (normCat != null && !"ALL".equals(normCat)) {
                // In single-pass REPORT_UTILS.packageFiles, track category completed count dynamically
                CategoryState cs = categories.computeIfAbsent(normCat, CategoryState::new);
                cs.status = "RUNNING";
                if (completed > 0) {
                    cs.completedFiles++;
                }
            }
        }
    }

    private void recomputeAggregatedConcatTotals() {
        int sumCompleted = 0;
        int sumTotal = 0;
        for (CategoryState cs : categories.values()) {
            sumCompleted += cs.completedFiles;
            sumTotal += Math.max(cs.totalFiles, cs.completedFiles);
        }
        concatenation.completedFiles = sumCompleted;
        concatenation.totalFiles = sumTotal;
    }

    private ParseResult handleLegacyLine(String line) {
        long now = System.currentTimeMillis();
        Matcher mXml = LEGACY_XML_DONE.matcher(line);
        if (mXml.find()) {
            String file = mXml.group(1);
            this.updatedAtEpochMs = now;
            this.currentPhase = "GENERATION";
            if (!"RUNNING".equals(generation.status)) {
                generation.status = "RUNNING";
                generation.startedEpochMs = now;
            }
            generation.completedFiles++;
            generation.currentFile = file;
            this.currentFile = file;
            this.statusMessage = "Generated " + file;
            FileState fs = new FileState(++sequenceCounter, "GENERATION", file, currentDirectory, null, null, null, "COMPLETED", now);
            fs.completedEpochMs = now;
            pushRecentFile(fs);
            return new ParseResult(false, false, null);
        }
        if (line.contains("FILE PACK FOR") && line.contains("HAS STARTED")) {
            this.updatedAtEpochMs = now;
            this.currentPhase = "CONCATENATION";
            if ("RUNNING".equals(generation.status)) {
                generation.status = "COMPLETED";
                generation.endedEpochMs = now;
            }
            concatenation.status = "RUNNING";
            if (concatenation.startedEpochMs == 0) concatenation.startedEpochMs = now;
            this.statusMessage = "Concatenating XML statements...";
            return new ParseResult(false, true, null);
        }
        Matcher mBatch = LEGACY_BATCH_FILE.matcher(line);
        if (mBatch.find()) {
            String fullPath = mBatch.group(1).trim();
            String base = fullPath.contains("/") ? fullPath.substring(fullPath.lastIndexOf('/') + 1) : fullPath;
            this.updatedAtEpochMs = now;
            this.currentPhase = "CONCATENATION";
            this.currentTargetBatch = base;
            concatBatches.putIfAbsent(base, new BatchState(base, null, base.contains("FOREIGN") ? "FOREIGN" : "LOCAL", null, -1, now));
            return new ParseResult(false, true, null);
        }
        Matcher mEmpty = LEGACY_EMPTY_BATCH.matcher(line);
        if (mEmpty.find()) {
            String fullPath = mEmpty.group(1).trim();
            String base = fullPath.contains("/") ? fullPath.substring(fullPath.lastIndexOf('/') + 1) : fullPath;
            BatchState bs = concatBatches.get(base);
            if (bs != null) {
                bs.status = "EMPTY_SKIPPED";
                bs.completedEpochMs = now;
            }
            return new ParseResult(false, true, null);
        }
        if (line.contains("Concatenation has ended")) {
            this.updatedAtEpochMs = now;
            concatenation.status = "COMPLETED";
            concatenation.endedEpochMs = now;
            concatenation.currentFile = null;
            this.currentTargetBatch = null;
            for (BatchState bs : concatBatches.values()) {
                if ("BUILDING".equals(bs.status)) {
                    bs.status = "COMPLETED";
                    bs.completedEpochMs = now;
                }
            }
            return new ParseResult(false, true, null);
        }
        return new ParseResult(false, false, null);
    }

    private void pushRecentFile(FileState fs) {
        if (recentFiles.size() >= MAX_RECENT_FILES) {
            recentFiles.removeFirst();
        }
        recentFiles.addLast(fs);
    }

    public synchronized JobProgressDto toDto(boolean includeDetails) {
        long now = System.currentTimeMillis();
        long elapsedMs = Math.max(0L, now - jobStartedEpochMs);

        PhaseProgressDto genDto = generation.toDto(now);
        PhaseProgressDto concatDto = concatenation.toDto(now);

        double overallPct = computeOverallPercent(genDto, concatDto);

        // Compute throughput & ETA for active phase
        double rate = 0.0;
        Long etaSec = null;
        PhaseState activeState = "CONCATENATION".equals(currentPhase) ? concatenation : generation;
        if ("RUNNING".equals(activeState.status) && activeState.startedEpochMs > 0 && activeState.completedFiles > 0) {
            double sec = Math.max(0.25, (now - activeState.startedEpochMs) / 1000.0);
            rate = Math.round((activeState.completedFiles / sec) * 10.0) / 10.0;
            if (activeState.totalFiles > activeState.completedFiles && rate > 0.05) {
                etaSec = Math.max(1L, Math.round((activeState.totalFiles - activeState.completedFiles) / rate));
            }
        }

        long totalBytes = generation.bytesWritten + concatenation.bytesWritten;
        int batchesCreated = (int) concatBatches.values().stream()
                .filter(b -> !"EMPTY_SKIPPED".equals(b.status))
                .count();

        List<CategoryProgressDto> catList = categories.values().stream()
                .map(CategoryState::toDto)
                .toList();

        List<ConcatBatchDto> batchList = includeDetails
                ? concatBatches.values().stream().map(b -> b.toDto(now)).toList()
                : List.of();

        List<FileProgressItemDto> fileList;
        if (includeDetails) {
            List<FileProgressItemDto> reversed = new ArrayList<>(recentFiles.size());
            Iterator<FileState> it = recentFiles.descendingIterator();
            while (it.hasNext()) {
                reversed.add(it.next().toDto(now));
            }
            fileList = reversed;
        } else {
            fileList = List.of();
        }

        return new JobProgressDto(
                currentPhase,
                activeSubJob,
                statusMessage,
                overallPct,
                currentFile,
                currentDirectory,
                currentCategory,
                currentTargetBatch,
                rate,
                etaSec,
                elapsedMs,
                totalBytes,
                batchesCreated,
                expectsConcatenation,
                genDto,
                concatDto,
                catList,
                batchList,
                fileList,
                updatedAtEpochMs
        );
    }

    public synchronized String toCsvManifest() {
        long now = System.currentTimeMillis();
        StringBuilder sb = new StringBuilder();
        sb.append("Section,Phase,Status,FileName,Directory,Category,Account,TargetBatch,RecordsOrFiles,Bytes,DurationMs,StartedAt,CompletedAt,Error\n");
        for (BatchState bs : concatBatches.values()) {
            ConcatBatchDto dto = bs.toDto(now);
            sb.append("BATCH,CONCATENATION,")
                    .append(csv(dto.status())).append(',')
                    .append(csv(dto.batchFileName())).append(',')
                    .append(csv(dto.directory())).append(',')
                    .append(csv(dto.category())).append(',')
                    .append(',')
                    .append(csv(dto.prefix())).append(',')
                    .append(dto.processedInBatch()).append(',')
                    .append(dto.bytes()).append(',')
                    .append(dto.durationMs()).append(',')
                    .append(csv(dto.startedAt())).append(',')
                    .append(csv(dto.completedAt())).append(",\n");
        }
        for (FileState fs : recentFiles) {
            FileProgressItemDto dto = fs.toDto(now);
            sb.append("FILE,")
                    .append(csv(dto.phase())).append(',')
                    .append(csv(dto.status())).append(',')
                    .append(csv(dto.fileName())).append(',')
                    .append(csv(dto.directory())).append(',')
                    .append(csv(dto.category())).append(',')
                    .append(csv(dto.accountNumber())).append(',')
                    .append(csv(dto.targetBatch())).append(',')
                    .append(dto.records() != null ? dto.records() : "").append(',')
                    .append(dto.bytes() != null ? dto.bytes() : "").append(',')
                    .append(dto.durationMs() != null ? dto.durationMs() : "").append(',')
                    .append(csv(dto.startedAt())).append(',')
                    .append(csv(dto.completedAt())).append(',')
                    .append(csv(dto.error())).append('\n');
        }
        return sb.toString();
    }

    private double computeOverallPercent(PhaseProgressDto gen, PhaseProgressDto concat) {
        if ("COMPLETED".equals(currentPhase)) return 100.0;
        if ("INIT".equals(currentPhase)) return 2.0;

        boolean hasConcat = expectsConcatenation || !"SKIPPED".equals(concat.status()) && !"PENDING".equals(concat.status());
        double genPct = Math.max(0.0, gen.percent());
        double concatPct = Math.max(0.0, concat.percent());

        if (hasConcat) {
            if ("GENERATION".equals(currentPhase)) {
                return round1(2.0 + (genPct * 0.63));
            } else if ("CONCATENATION".equals(currentPhase)) {
                return round1(65.0 + (concatPct * 0.33));
            } else if ("FINALIZING".equals(currentPhase)) {
                return "COMPLETED".equals(concat.status()) ? 98.0 : 64.0;
            }
        } else {
            if ("GENERATION".equals(currentPhase)) {
                return round1(2.0 + (genPct * 0.94));
            } else if ("FINALIZING".equals(currentPhase)) {
                return 98.0;
            }
        }
        return round1(Math.max(genPct, concatPct));
    }

    private static double round1(double v) {
        return Math.min(100.0, Math.max(0.0, Math.round(v * 10.0) / 10.0));
    }

    private static Map<String, String> parseKeyValues(String payload) {
        Map<String, String> map = new HashMap<>();
        String[] parts = payload.split("\\|");
        for (String part : parts) {
            int eq = part.indexOf('=');
            if (eq > 0) {
                map.put(part.substring(0, eq).trim(), part.substring(eq + 1).trim());
            }
        }
        return map;
    }

    private static int parseInt(String val, int fallback) {
        if (val == null || val.isBlank()) return fallback;
        try {
            return Integer.parseInt(val.trim());
        } catch (NumberFormatException e) {
            return fallback;
        }
    }

    private static long parseLong(String val, long fallback) {
        if (val == null || val.isBlank()) return fallback;
        try {
            return Long.parseLong(val.trim());
        } catch (NumberFormatException e) {
            return fallback;
        }
    }

    private static String csv(String v) {
        if (v == null) return "";
        if (v.contains(",") || v.contains("\"") || v.contains("\n")) {
            return "\"" + v.replace("\"", "\"\"") + "\"";
        }
        return v;
    }

    private static String formatBytes(long bytes) {
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return String.format(Locale.US, "%.1f KB", bytes / 1024.0);
        return String.format(Locale.US, "%.2f MB", bytes / (1024.0 * 1024.0));
    }

    private static class PhaseState {
        String status = "PENDING";
        int completedFiles = 0;
        int totalFiles = -1;
        int failedFiles = 0;
        String currentFile;
        String currentDirectory;
        long startedEpochMs = 0;
        long endedEpochMs = 0;
        long bytesWritten = 0;
        long recordsProcessed = 0;

        PhaseProgressDto toDto(long now) {
            double pct;
            if ("COMPLETED".equals(status)) {
                pct = 100.0;
            } else if ("SKIPPED".equals(status) || "PENDING".equals(status)) {
                pct = 0.0;
            } else if (totalFiles > 0) {
                pct = round1((completedFiles * 100.0) / totalFiles);
            } else if (totalFiles == 0) {
                pct = 100.0;
            } else {
                pct = -1.0;
            }
            long dur = startedEpochMs > 0
                    ? Math.max(0L, (endedEpochMs > 0 ? endedEpochMs : now) - startedEpochMs)
                    : 0L;
            return new PhaseProgressDto(
                    status,
                    completedFiles,
                    totalFiles,
                    failedFiles,
                    pct,
                    currentFile,
                    currentDirectory,
                    startedEpochMs > 0 ? TS.format(Instant.ofEpochMilli(startedEpochMs)) : null,
                    endedEpochMs > 0 ? TS.format(Instant.ofEpochMilli(endedEpochMs)) : null,
                    dur,
                    bytesWritten,
                    recordsProcessed
            );
        }
    }

    private static class CategoryState {
        final String category;
        String status = "PENDING";
        int completedFiles = 0;
        int totalFiles = 0;
        int batchesCompleted = 0;
        int totalBatches = 0;

        CategoryState(String category) {
            this.category = category;
        }

        CategoryProgressDto toDto() {
            double pct;
            if ("COMPLETED".equals(status)) {
                pct = 100.0;
            } else if (totalFiles > 0) {
                pct = round1((completedFiles * 100.0) / totalFiles);
            } else {
                pct = 0.0;
            }
            return new CategoryProgressDto(category, status, completedFiles, totalFiles, pct, batchesCompleted, totalBatches);
        }
    }

    private static class BatchState {
        final String batchFileName;
        final String directory;
        final String category;
        final String prefix;
        String status = "BUILDING";
        int processedInBatch = 0;
        int expectedInBatch;
        long bytes = 0;
        final long startedEpochMs;
        long completedEpochMs = 0;
        final Deque<String> sampleFiles = new ArrayDeque<>();

        BatchState(String batchFileName, String directory, String category, String prefix, int expectedInBatch, long startedEpochMs) {
            this.batchFileName = batchFileName;
            this.directory = directory;
            this.category = category;
            this.prefix = prefix;
            this.expectedInBatch = expectedInBatch;
            this.startedEpochMs = startedEpochMs;
        }

        void addSampleFile(String fileName) {
            if (fileName == null || fileName.isBlank()) return;
            if (sampleFiles.contains(fileName)) return;
            if (sampleFiles.size() >= MAX_BATCH_SAMPLE_FILES) {
                sampleFiles.removeFirst();
            }
            sampleFiles.addLast(fileName);
        }

        ConcatBatchDto toDto(long now) {
            double pct;
            if ("COMPLETED".equals(status) || "EMPTY_SKIPPED".equals(status)) {
                pct = 100.0;
            } else if (expectedInBatch > 0) {
                pct = round1((processedInBatch * 100.0) / expectedInBatch);
            } else {
                pct = processedInBatch > 0 ? 50.0 : 0.0;
            }
            long dur = Math.max(0L, (completedEpochMs > 0 ? completedEpochMs : now) - startedEpochMs);
            return new ConcatBatchDto(
                    batchFileName,
                    directory,
                    category,
                    prefix,
                    status,
                    processedInBatch,
                    expectedInBatch,
                    pct,
                    bytes,
                    TS.format(Instant.ofEpochMilli(startedEpochMs)),
                    completedEpochMs > 0 ? TS.format(Instant.ofEpochMilli(completedEpochMs)) : null,
                    dur,
                    new ArrayList<>(sampleFiles)
            );
        }
    }

    private static class FileState {
        final long sequence;
        final String phase;
        final String fileName;
        final String directory;
        final String category;
        final String accountNumber;
        final String targetBatch;
        String status;
        Integer records;
        Long bytes;
        final long startedEpochMs;
        long completedEpochMs;
        String error;

        FileState(long sequence, String phase, String fileName, String directory, String category,
                  String accountNumber, String targetBatch, String status, long startedEpochMs) {
            this.sequence = sequence;
            this.phase = phase;
            this.fileName = fileName;
            this.directory = directory;
            this.category = category;
            this.accountNumber = accountNumber;
            this.targetBatch = targetBatch;
            this.status = status;
            this.startedEpochMs = startedEpochMs;
        }

        FileProgressItemDto toDto(long now) {
            Long dur = completedEpochMs > 0
                    ? Math.max(0L, completedEpochMs - startedEpochMs)
                    : Math.max(0L, now - startedEpochMs);
            return new FileProgressItemDto(
                    sequence,
                    phase,
                    fileName,
                    directory,
                    category,
                    accountNumber,
                    targetBatch,
                    status,
                    records,
                    bytes,
                    TS.format(Instant.ofEpochMilli(startedEpochMs)),
                    completedEpochMs > 0 ? TS.format(Instant.ofEpochMilli(completedEpochMs)) : null,
                    dur,
                    error
            );
        }
    }
}
