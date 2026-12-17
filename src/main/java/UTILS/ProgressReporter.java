package UTILS;

import java.util.Locale;

/**
 * Emits lightweight, single-line structured progress telemetry to stdout
 * so the BOVASIG Operations Console (and CLI operators) can track the exact
 * file currently being generated or concatenated, completed counts, batch
 * files, and completion percentages in real time.
 */
public final class ProgressReporter {

    public static final String PREFIX = "@@BOVASIG_PROGRESS|";

    private ProgressReporter() {}

    public static void subJobStart(String subJobName, Long processId) {
        StringBuilder sb = base("INIT", "SUBJOB_START");
        append(sb, "subJob", subJobName);
        if (processId != null && processId > 0) {
            append(sb, "processId", String.valueOf(processId));
        }
        emit(sb);
    }

    public static void generationPhaseStart(int totalFiles, String directory) {
        StringBuilder sb = base("GENERATION", "PHASE_START");
        append(sb, "completed", "0");
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", "0.0");
        append(sb, "dir", directory);
        emit(sb);
    }

    public static void generationFileStart(String fileName, String directory, String accountNumber,
                                           int completedSoFar, int totalFiles) {
        StringBuilder sb = base("GENERATION", "FILE_START");
        append(sb, "file", fileName);
        append(sb, "dir", directory);
        append(sb, "account", accountNumber);
        append(sb, "completed", String.valueOf(completedSoFar));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedSoFar, totalFiles));
        emit(sb);
    }

    public static void generationFileDone(String fileName, String directory, String accountNumber,
                                          int records, long bytes, int completedFiles, int totalFiles) {
        StringBuilder sb = base("GENERATION", "FILE_DONE");
        append(sb, "file", fileName);
        append(sb, "dir", directory);
        append(sb, "account", accountNumber);
        if (records >= 0) {
            append(sb, "records", String.valueOf(records));
        }
        if (bytes >= 0) {
            append(sb, "bytes", String.valueOf(bytes));
        }
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedFiles, totalFiles));
        emit(sb);
    }

    public static void generationPhaseDone(int completedFiles, int totalFiles) {
        int effectiveTotal = totalFiles > 0 ? totalFiles : completedFiles;
        StringBuilder sb = base("GENERATION", "PHASE_DONE");
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(effectiveTotal));
        append(sb, "percent", effectiveTotal > 0 ? "100.0" : "100.0");
        emit(sb);
    }

    public static void concatenationPhaseStart(String category, int totalFiles, int totalBatches, String directory) {
        StringBuilder sb = base("CONCATENATION", "PHASE_START");
        append(sb, "category", category);
        append(sb, "completed", "0");
        append(sb, "total", String.valueOf(totalFiles));
        if (totalBatches >= 0) {
            append(sb, "totalBatches", String.valueOf(totalBatches));
        }
        append(sb, "percent", "0.0");
        append(sb, "dir", directory);
        emit(sb);
    }

    public static void concatenationBatchStart(String batchFileName, String directory, String category,
                                               String prefix, int chunkSize, int batchIndex, int totalBatches,
                                               int completedFiles, int totalFiles) {
        StringBuilder sb = base("CONCATENATION", "BATCH_START");
        append(sb, "outputFile", batchFileName);
        append(sb, "dir", directory);
        append(sb, "category", category);
        append(sb, "prefix", prefix);
        if (chunkSize >= 0) {
            append(sb, "chunkSize", String.valueOf(chunkSize));
        }
        if (batchIndex > 0) {
            append(sb, "batchIndex", String.valueOf(batchIndex));
        }
        if (totalBatches > 0) {
            append(sb, "totalBatches", String.valueOf(totalBatches));
        }
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedFiles, totalFiles));
        emit(sb);
    }

    public static void concatenationFileStart(String sourceFileName, String targetBatchFile, String directory,
                                              String category, int completedSoFar, int totalFiles) {
        StringBuilder sb = base("CONCATENATION", "FILE_START");
        append(sb, "file", sourceFileName);
        append(sb, "target", targetBatchFile);
        append(sb, "dir", directory);
        append(sb, "category", category);
        append(sb, "completed", String.valueOf(completedSoFar));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedSoFar, totalFiles));
        emit(sb);
    }

    public static void concatenationFileDone(String sourceFileName, String targetBatchFile, String directory,
                                             String category, long bytes, int completedFiles, int totalFiles) {
        StringBuilder sb = base("CONCATENATION", "FILE_DONE");
        append(sb, "file", sourceFileName);
        append(sb, "target", targetBatchFile);
        append(sb, "dir", directory);
        append(sb, "category", category);
        if (bytes >= 0) {
            append(sb, "bytes", String.valueOf(bytes));
        }
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedFiles, totalFiles));
        emit(sb);
    }

    public static void concatenationBatchDone(String batchFileName, String directory, String category,
                                              String prefix, int filesInBatch, long bytes,
                                              int completedFiles, int totalFiles) {
        StringBuilder sb = base("CONCATENATION", "BATCH_DONE");
        append(sb, "outputFile", batchFileName);
        append(sb, "dir", directory);
        append(sb, "category", category);
        append(sb, "prefix", prefix);
        append(sb, "filesInBatch", String.valueOf(filesInBatch));
        if (bytes >= 0) {
            append(sb, "bytes", String.valueOf(bytes));
        }
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(totalFiles));
        append(sb, "percent", formatPercent(completedFiles, totalFiles));
        emit(sb);
    }

    public static void concatenationPhaseDone(String category, int completedFiles, int totalFiles) {
        int effectiveTotal = totalFiles > 0 ? totalFiles : completedFiles;
        StringBuilder sb = base("CONCATENATION", "PHASE_DONE");
        append(sb, "category", category);
        append(sb, "completed", String.valueOf(completedFiles));
        append(sb, "total", String.valueOf(effectiveTotal));
        append(sb, "percent", "100.0");
        emit(sb);
    }

    public static void finalizingPhase(String message) {
        StringBuilder sb = base("FINALIZING", "PHASE_START");
        append(sb, "message", message);
        emit(sb);
    }

    public static void fileError(String phase, String fileName, String error) {
        StringBuilder sb = base(phase, "FILE_ERROR");
        append(sb, "file", fileName);
        append(sb, "error", error);
        emit(sb);
    }

    public static String formatPercent(int completed, int total) {
        if (total <= 0) {
            return "-1";
        }
        double pct = Math.min(100.0, (completed * 100.0) / total);
        return String.format(Locale.US, "%.1f", pct);
    }

    private static StringBuilder base(String phase, String event) {
        StringBuilder sb = new StringBuilder(160);
        sb.append(PREFIX).append("phase=").append(sanitize(phase))
                .append("|event=").append(sanitize(event));
        return sb;
    }

    private static void append(StringBuilder sb, String key, String value) {
        if (value == null || value.isEmpty()) {
            return;
        }
        sb.append('|').append(key).append('=').append(sanitize(value));
    }

    private static String sanitize(String value) {
        if (value == null) {
            return "";
        }
        return value.replace('|', '/').replace('\r', ' ').replace('\n', ' ').trim();
    }

    private static void emit(StringBuilder sb) {
        System.out.println(sb.toString());
    }
}
