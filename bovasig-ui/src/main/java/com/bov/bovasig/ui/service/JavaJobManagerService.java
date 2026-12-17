package com.bov.bovasig.ui.service;

import com.bov.bovasig.ui.config.BovasigProperties;
import com.bov.bovasig.ui.model.*;
import com.bov.bovasig.ui.repository.BovasigDbRepository;
import jakarta.annotation.PreDestroy;
import org.springframework.stereotype.Service;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;

@Service
public class JavaJobManagerService {

    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")
            .withZone(ZoneId.systemDefault());
    private static final List<String> BOVASIG_CLASS_MARKERS = List.of(
            "class-bovasig", "EOD_PROCESS_HANDLER", "STATEMENTS.XmlBOV", "STATEMENTS.LoanStatements",
            "STATEMENTS.BOV_charges", "CSVREPORTS.FEE_REPORTS", "CSVREPORTS.CORONA_FILES",
            "CSVREPORTS.COR83_", "CSVREPORTS.COR89_", "CSVREPORTS.COR90_", "CSVREPORTS.COR91_",
            "CSVREPORTS.COR92_", "CSVREPORTS.COR93_", "CSVREPORTS.VAT_INVOICING"
    );

    private final BovasigProperties props;
    private final JobCatalogService catalogService;
    private final BovasigDbRepository dbRepo;
    private final ExecutorService executor = Executors.newCachedThreadPool();
    private final Map<String, ManagedJob> jobs = new ConcurrentHashMap<>();

    public JavaJobManagerService(BovasigProperties props,
                                 JobCatalogService catalogService,
                                 BovasigDbRepository dbRepo) {
        this.props = props;
        this.catalogService = catalogService;
        this.dbRepo = dbRepo;
    }

    public List<JavaJobExecutionDto> listManagedJobs() {
        return jobs.values().stream()
                .sorted(Comparator.comparing((ManagedJob j) -> j.startedEpochMs).reversed())
                .map(j -> j.toDto(false))
                .toList();
    }

    public List<JavaJobExecutionDto> listActiveOrRecentManagedJobs(int limit) {
        return jobs.values().stream()
                .sorted(Comparator.comparing((ManagedJob j) -> "RUNNING".equals(j.status) ? 0 : 1)
                        .thenComparing(Comparator.comparing((ManagedJob j) -> j.startedEpochMs).reversed()))
                .limit(limit)
                .map(j -> j.toDto(false))
                .toList();
    }

    public Optional<JobProgressDto> getJobProgress(String executionId) {
        ManagedJob mj = jobs.get(executionId);
        return mj == null ? Optional.empty() : Optional.of(mj.progressTracker.toDto(true));
    }

    public Optional<JobProgressDto> getJobProgressSummary(String executionId) {
        ManagedJob mj = jobs.get(executionId);
        return mj == null ? Optional.empty() : Optional.of(mj.progressTracker.toDto(false));
    }

    public Optional<String> getJobProgressManifestCsv(String executionId) {
        ManagedJob mj = jobs.get(executionId);
        return mj == null ? Optional.empty() : Optional.of(mj.progressTracker.toCsvManifest());
    }

    public int countRunningManagedJobs() {
        return (int) jobs.values().stream().filter(j -> "RUNNING".equals(j.status)).count();
    }

    public Optional<JavaJobExecutionDto> getJob(String executionId) {
        ManagedJob mj = jobs.get(executionId);
        return mj == null ? Optional.empty() : Optional.of(mj.toDto(true));
    }

    public String getActiveEodExecutionId() {
        for (ManagedJob mj : jobs.values()) {
            if ("RUNNING".equals(mj.status) && "EOD_PROCESS_HANDLER".equals(mj.item.mainClass())) {
                return mj.executionId;
            }
        }
        return null;
    }

    public boolean isEodRunning() {
        if (getActiveEodExecutionId() != null) {
            return true;
        }
        return discoverExternalHostProcesses().stream()
                .anyMatch(p -> p.mainClass() != null && p.mainClass().contains("EOD_PROCESS_HANDLER"));
    }

    public JavaJobExecutionDto awaitCompletion(String executionId) throws InterruptedException {
        ManagedJob mj = jobs.get(executionId);
        if (mj == null) return null;
        mj.completionLatch.await();
        return mj.toDto(false);
    }

    public ActionResponseDto restartManagedJob(String executionId, boolean force, String username) {
        ManagedJob prev = jobs.get(executionId);
        if (prev == null) {
            return ActionResponseDto.error("Managed job not found: " + executionId);
        }
        if ("RUNNING".equals(prev.status)) {
            stopManagedJob(executionId, force, false, username);
            try {
                boolean finished = prev.completionLatch.await(5, TimeUnit.SECONDS);
                if (!finished && !force) {
                    stopManagedJob(executionId, true, false, username);
                    prev.completionLatch.await(3, TimeUnit.SECONDS);
                }
            } catch (InterruptedException ie) {
                Thread.currentThread().interrupt();
            }
        }
        StartJavaJobRequest req = new StartJavaJobRequest(
                prev.item.key(),
                prev.environment,
                prev.mode,
                prev.processId,
                prev.highMemory,
                false,
                null, null, null, null
        );
        ActionResponseDto res = startJob(req, username);
        if (res.success() && res.data() instanceof JavaJobExecutionDto started) {
            return ActionResponseDto.ok(
                    "Restarted " + prev.item.displayName() + " (new exec " + started.executionId() + ")",
                    started
            );
        }
        return res;
    }

    public List<JavaJobExecutionDto> discoverExternalHostProcesses() {
        Set<Long> managedPids = new HashSet<>();
        for (ManagedJob mj : jobs.values()) {
            if (mj.pid != null && "RUNNING".equals(mj.status)) {
                managedPids.add(mj.pid);
            }
        }
        long selfPid = ProcessHandle.current().pid();
        List<JavaJobExecutionDto> found = new ArrayList<>();
        ProcessHandle.allProcesses().forEach(ph -> {
            long pid = ph.pid();
            if (pid == selfPid || managedPids.contains(pid)) return;
            ProcessHandle.Info info = ph.info();
            String cmdLine = info.commandLine().orElse("");
            String cmd = info.command().orElse("");
            String combined = cmd + " " + cmdLine;
            if (combined.toLowerCase().contains("bovasig-ui")) return;
            for (String marker : BOVASIG_CLASS_MARKERS) {
                if (combined.contains(marker)) {
                    String started = info.startInstant().map(TS::format).orElse("-");
                    found.add(new JavaJobExecutionDto(
                            "host-" + pid,
                            "external",
                            "External JVM (" + marker + ")",
                            marker,
                            props.getEnvironment(),
                            null,
                            null,
                            cmdLine.isBlank() ? List.of(cmd) : List.of(cmdLine),
                            pid,
                            "RUNNING",
                            null,
                            started,
                            null,
                            info.user().orElse("host"),
                            combined.contains("-Xmx5G"),
                            true,
                            0,
                            null
                    ));
                    break;
                }
            }
        });
        return found;
    }

    public ActionResponseDto startJob(StartJavaJobRequest req, String username) {
        JavaJobCatalogItemDto item = catalogService.findByKey(req.jobKey())
                .orElseThrow(() -> new IllegalArgumentException("Unknown job key: " + req.jobKey()));

        String env = (req.environment() != null && !req.environment().isBlank())
                ? req.environment().trim().toUpperCase()
                : props.getEnvironment();
        if (!List.of("GSIT", "TEST", "DEV").contains(env)) {
            return ActionResponseDto.error("Invalid environment: " + env + " (allowed: GSIT, TEST, DEV)");
        }

        String mode = req.mode();
        if (item.supportsMode()) {
            if (mode == null || mode.isBlank()) {
                mode = item.availableModes().get(0);
            } else if (!item.availableModes().contains(mode)) {
                return ActionResponseDto.error("Invalid mode '" + mode + "' for " + item.displayName());
            }
        }

        Long effectiveProcessId = req.processId();
        if (req.createManualDbProcess() && item.prType() != null && effectiveProcessId == null) {
            ActionResponseDto dbRes = dbRepo.createManualProcess(
                    new ManualProcessRequest(
                            item.prType(),
                            req.bankDate(),
                            req.reason() != null && !req.reason().isBlank() ? req.reason() : "MANUAL",
                            req.branch() != null && !req.branch().isBlank() ? req.branch() : "301",
                            "MANUALY",
                            req.adhocAccount()
                    ), username);
            if (!dbRes.success()) {
                return ActionResponseDto.error("Could not create DB process: " + dbRes.message());
            }
            if (dbRes.data() instanceof Map<?, ?> map && map.get("prId") instanceof Number num) {
                effectiveProcessId = num.longValue();
            }
        }

        boolean useHighMem = req.highMemory() || item.highMemoryDefault();
        List<String> command = buildCommand(item, env, mode, effectiveProcessId, useHighMem);

        String execId = UUID.randomUUID().toString().substring(0, 8);
        ManagedJob managed = new ManagedJob(execId, item, env, mode, effectiveProcessId, command,
                username, useHighMem, props.getMaxLogLinesPerJob());
        jobs.put(execId, managed);

        if (props.isMockJobExecution()) {
            launchSimulatedJob(managed);
        } else {
            launchRealSubprocess(managed);
        }

        return ActionResponseDto.ok("Started " + item.displayName() + " (exec " + execId + ")", managed.toDto(false));
    }

    private List<String> buildCommand(JavaJobCatalogItemDto item, String env, String mode,
                                      Long processId, boolean highMemory) {
        List<String> cmd = new ArrayList<>();
        cmd.add(props.getJavaExecutable());
        if (props.getFcubsSchema() != null && !props.getFcubsSchema().isBlank()) {
            cmd.add("-Dbovasig.fcubs.schema=" + props.getFcubsSchema().trim());
        }
        if (props.getBovsecuritySchema() != null && !props.getBovsecuritySchema().isBlank()) {
            cmd.add("-Dbovasig.bovsecurity.schema=" + props.getBovsecuritySchema().trim());
        }
        if (highMemory) {
            cmd.add("-Xms1G");
            cmd.add("-Xmx5G");
        }
        cmd.add("-cp");
        cmd.add(new File(props.getJarPath()).getAbsolutePath());
        cmd.add(item.mainClass());
        if (!"EOD_PROCESS_HANDLER".equals(item.mainClass())) {
            cmd.add(env);
        }
        if (item.supportsMode() && mode != null && !mode.isBlank()) {
            cmd.add(mode);
        }
        if (item.supportsProcessId() && processId != null && processId > 0) {
            cmd.add(String.valueOf(processId));
        }
        return cmd;
    }

    private void launchRealSubprocess(ManagedJob job) {
        executor.submit(() -> {
            try {
                File workDir = new File(props.getWorkingDir()).getAbsoluteFile();
                ProcessBuilder pb = new ProcessBuilder(job.command);
                pb.directory(workDir);
                pb.redirectErrorStream(true);
                job.appendLine("[UI] Working dir: " + workDir.getAbsolutePath());
                job.appendLine("[UI] Command: " + String.join(" ", job.command));

                Process process = pb.start();
                job.process = process;
                job.pid = process.pid();
                job.appendLine("[UI] Spawned PID " + job.pid);

                try (BufferedReader br = new BufferedReader(
                        new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                    String line;
                    while ((line = br.readLine()) != null) {
                        job.handleOutputLine(line);
                    }
                }

                int exit = process.waitFor();
                job.exitCode = exit;
                job.endedAt = TS.format(Instant.now());
                if (job.stopRequested.get()) {
                    job.status = "STOPPED";
                    job.appendLine("[UI] Process stopped by operator (exit code " + exit + ")");
                } else {
                    job.status = exit == 0 ? "COMPLETED" : "FAILED";
                    job.appendLine("[UI] Process finished with exit code " + exit);
                }
            } catch (Exception e) {
                job.status = "FAILED";
                job.exitCode = -1;
                job.endedAt = TS.format(Instant.now());
                job.appendLine("[UI ERROR] " + e.getClass().getSimpleName() + ": " + e.getMessage());
            } finally {
                job.progressTracker.markTerminalStatus(job.status);
                job.broadcastProgress(true);
                job.completeEmitters();
            }
        });
    }

    private void launchSimulatedJob(ManagedJob job) {
        job.pid = ThreadLocalRandom.current().nextLong(21000, 49000);
        executor.submit(() -> {
            try {
                job.appendLine("[MOCK] Working dir: " + new File(props.getWorkingDir()).getAbsolutePath());
                job.appendLine("[MOCK] Command: " + String.join(" ", job.command));
                job.appendLine("[MOCK] Connected to BOVASIG (" + job.environment + ") — simulated execution PID " + job.pid);
                job.appendLine("Info: Loading configuration from BV_PARAMETRII and checking BV_PROCESSES"
                        + (job.processId != null ? " for PR_ID=" + job.processId : "") + "...");
                if (!sleepInterruptibly(job, 450)) return;

                String key = job.item.key();
                String mode = job.mode != null ? job.mode.toLowerCase(Locale.ROOT) : "batch";
                String stamp = DateTimeFormatter.ofPattern("yyyyMMddHHmmss")
                        .withZone(ZoneId.systemDefault()).format(Instant.now());

                if ("eod-handler".equals(key)) {
                    job.handleOutputLine("@@BOVASIG_PROGRESS|phase=INIT|event=SUBJOB_START|subJob=CASA Statements (XmlBOV)|processId=90415");
                    if (!simulateCasaJob(job, "batch", stamp, 16)) return;
                    job.handleOutputLine("@@BOVASIG_PROGRESS|phase=INIT|event=SUBJOB_START|subJob=Statement Charges (BOV_charges)");
                    if (!simulateChargesJob(job, stamp)) return;
                } else if ("xml-bov".equals(key)) {
                    if (!simulateCasaJob(job, mode, stamp, "batch".equals(mode) ? 24 : 6)) return;
                } else if ("loan-statements".equals(key)) {
                    if (!simulatePackagedXmlJob(job, "LOANS", "/u01/file_exchange/bovasig/LoanOutput/20260402",
                            "loan_batch", "group_by_ADDRESS", "batch".equals(mode) || "smeinvest".equals(mode), stamp, 16)) return;
                } else if ("fee-reports".equals(key)) {
                    if (!simulatePackagedXmlJob(job, "SOFF", "/u01/file_exchange/bovasig/FeeOutput/20260402",
                            "sof_batch", "XML", "batch".equals(mode), stamp, 14)) return;
                } else if ("vat-invoicing".equals(key)) {
                    if (!simulatePackagedXmlJob(job, "VAT", "/u01/file_exchange/bovasig/VatOutput/20260402",
                            "VAT_INVOICE", "VAT_Invoices", true, stamp, 12)) return;
                } else if ("bov-charges".equals(key)) {
                    if (!simulateChargesJob(job, stamp)) return;
                } else if ("cor83-utility".equals(key)) {
                    if (!simulateSimpleFilesJob(job, "/u01/file_exchange/bovasig/UtilityOutput/20260402",
                            List.of("ARMS_MALTA.dat", "ENEMALTA.dat", "MELITA_PLC.dat", "GO_MOBILE.dat", "EPIC_MT.dat", "WATER_SVC.dat"))) return;
                } else if ("corona-files".equals(key)) {
                    if (!simulateSimpleFilesJob(job, "/u01/file_exchange/bovasig/CoronaOutput/20260402",
                            List.of("CORONA_EUR_001.txt", "CORONA_USD_002.txt", "CORONA_GBP_003.txt", "CORONA_CHF_004.txt", "CORONA_AUD_005.txt"))) return;
                } else {
                    String csvName = switch (key) {
                        case "cor89-fw-new" -> stamp.substring(0, 8) + "BOVMMXLIVE1.csv";
                        case "cor90-fw-cust" -> stamp.substring(0, 8) + "BOVMXTDELEGATELIVE1.csv";
                        case "cor91-fw-bank" -> stamp.substring(0, 8) + "BOVMXTLIVE1.csv";
                        case "cor92-fw-mtm" -> stamp.substring(0, 8) + "BOVMVULIVE1.csv";
                        case "cor93-fw-collat" -> stamp.substring(0, 8) + "BOVMCULIVE1.csv";
                        default -> "SOFF_EOY_" + stamp + ".xml";
                    };
                    if (!simulateSimpleFilesJob(job, "/u01/file_exchange/bovasig/ReportsOutput/20260402", List.of(csvName))) return;
                }

                job.status = "COMPLETED";
                job.exitCode = 0;
                job.endedAt = TS.format(Instant.now());
                job.appendLine("[MOCK] Job " + job.item.displayName() + " completed successfully (exit 0).");
            } catch (InterruptedException ie) {
                Thread.currentThread().interrupt();
                job.status = "STOPPED";
                job.exitCode = 143;
                job.endedAt = TS.format(Instant.now());
                job.appendLine("[MOCK] Interrupted and stopped.");
            } finally {
                job.progressTracker.markTerminalStatus(job.status);
                job.broadcastProgress(true);
                job.completeEmitters();
            }
        });
    }

    private boolean simulateCasaJob(ManagedJob job, String mode, String stamp, int count) throws InterruptedException {
        boolean isBatch = "batch".equals(mode);
        String outDir = isBatch
                ? "/u01/file_exchange/bovasig/XmlOutput/20260402"
                : "/u01/file_exchange/bovasig/AdhocOutput";
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_START|completed=0|total=" + count + "|percent=0.0|dir=" + outDir);

        List<String[]> foreignCasa = new ArrayList<>();
        List<String[]> foreignTerm = new ArrayList<>();
        List<String[]> localCasa = new ArrayList<>();
        List<String[]> localTerm = new ArrayList<>();

        for (int i = 1; i <= count; i++) {
            String subdir = (i % 3 == 0) ? "group_by_ACCOUNT" : "group_by_ADDRESS";
            String prefix = (i % 4 == 0) ? "term_batch" : "casa_batch";
            String cat = (i % 3 == 1) ? "FOREIGN" : "LOCAL";
            String acct = String.format("4002%07d", 10400 + i * 17);
            String baseName = isBatch
                    ? (prefix + "_" + cat + "_" + acct + "_" + (100 + i) + ".xml")
                    : ("casa_adhoc_" + acct + "_" + stamp + ".xml");
            String relPath = isBatch ? (subdir + "/" + baseName) : baseName;
            int txns = 4 + (i * 7) % 45;
            long bytes = 4200L + txns * 380L;

            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_START|file=" + relPath
                    + "|dir=" + outDir + "|account=" + acct + "|completed=" + (i - 1) + "|total=" + count);
            if (!sleepInterruptibly(job, 220)) return false;
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_DONE|file=" + relPath
                    + "|dir=" + outDir + "|account=" + acct + "|records=" + txns + "|bytes=" + bytes
                    + "|completed=" + i + "|total=" + count);

            if (isBatch) {
                String[] entry = new String[]{baseName, subdir, String.valueOf(bytes)};
                if ("FOREIGN".equals(cat)) {
                    if ("casa_batch".equals(prefix)) foreignCasa.add(entry); else foreignTerm.add(entry);
                } else {
                    if ("casa_batch".equals(prefix)) localCasa.add(entry); else localTerm.add(entry);
                }
            }
        }
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_DONE|completed=" + count + "|total=" + count + "|percent=100.0");
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=FINALIZING|event=PHASE_START|message=Calling insert_stmt_charges");
        if (!sleepInterruptibly(job, 350)) return false;

        if (isBatch) {
            if (!simulateShellConcatCategory(job, outDir, "FOREIGN", stamp, foreignCasa, foreignTerm)) return false;
            if (!simulateShellConcatCategory(job, outDir, "LOCAL", stamp, localCasa, localTerm)) return false;
        }
        return true;
    }

    private boolean simulateShellConcatCategory(ManagedJob job, String outDir, String category, String stamp,
                                                List<String[]> casaFiles, List<String[]> termFiles) throws InterruptedException {
        int totalCat = casaFiles.size() + termFiles.size();
        int totalBatches = (casaFiles.isEmpty() ? 0 : 1) + (termFiles.isEmpty() ? 0 : 1);
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_START|category=" + category
                + "|completed=0|total=" + totalCat + "|totalBatches=" + totalBatches + "|percent=0.0|dir=" + outDir);
        int done = 0;
        int batchIdx = 0;
        for (int pass = 0; pass < 2; pass++) {
            List<String[]> list = (pass == 0) ? termFiles : casaFiles;
            String prefix = (pass == 0) ? "term_batch" : "casa_batch";
            if (list.isEmpty()) continue;
            batchIdx++;
            String subdir = list.get(0)[1];
            String batchName = prefix.toUpperCase(Locale.ROOT) + "_" + category + "_" + stamp + "_FILE1.xml";
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=" + batchName
                    + "|dir=" + subdir + "|category=" + category + "|prefix=" + prefix + "|chunkSize=" + list.size()
                    + "|batchIndex=" + batchIdx + "|totalBatches=" + totalBatches + "|completed=" + done + "|total=" + totalCat);
            long batchBytes = 256L;
            for (String[] item : list) {
                String fname = item[0];
                long fBytes = Long.parseLong(item[2]);
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_START|file=" + fname
                        + "|target=" + batchName + "|dir=" + item[1] + "|category=" + category
                        + "|completed=" + done + "|total=" + totalCat);
                if (!sleepInterruptibly(job, 160)) return false;
                done++;
                batchBytes += fBytes;
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=" + fname
                        + "|target=" + batchName + "|dir=" + item[1] + "|category=" + category
                        + "|bytes=" + fBytes + "|completed=" + done + "|total=" + totalCat);
            }
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_DONE|outputFile=" + batchName
                    + "|dir=" + subdir + "|category=" + category + "|prefix=" + prefix
                    + "|filesInBatch=" + list.size() + "|bytes=" + batchBytes + "|completed=" + done + "|total=" + totalCat);
        }
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_DONE|category=" + category
                + "|completed=" + done + "|total=" + totalCat + "|percent=100.0");
        return true;
    }

    private boolean simulatePackagedXmlJob(ManagedJob job, String tip, String outDir, String filePrefix,
                                           String subdir, boolean doConcat, String stamp, int count) throws InterruptedException {
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_START|completed=0|total=" + count + "|percent=0.0|dir=" + outDir);
        List<String[]> generated = new ArrayList<>();
        for (int i = 1; i <= count; i++) {
            String acct = String.format("3005%07d", 20000 + i * 29);
            String fname = filePrefix + "_" + acct + "_" + stamp + ".xml";
            String cat = (i % 4 == 0) ? "FOREIGN" : "LOCAL";
            long bytes = 5800L + (i * 512L);
            int recs = 6 + (i * 3) % 25;
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_START|file=" + subdir + "/" + fname
                    + "|dir=" + outDir + "|account=" + acct + "|completed=" + (i - 1) + "|total=" + count);
            if (!sleepInterruptibly(job, 200)) return false;
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_DONE|file=" + subdir + "/" + fname
                    + "|dir=" + outDir + "|account=" + acct + "|records=" + recs + "|bytes=" + bytes
                    + "|completed=" + i + "|total=" + count);
            generated.add(new String[]{fname, cat, String.valueOf(bytes)});
        }
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_DONE|completed=" + count + "|total=" + count + "|percent=100.0");

        if (doConcat) {
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_START|category=ALL|completed=0|total=" + count + "|percent=0.0|dir=" + outDir);
            String localBatch = tip + "_BATCH_LOCAL_" + stamp + "_FILE1.xml";
            String foreignBatch = tip + "_BATCH_FOREIGN_" + stamp + "_FILE1.xml";
            int localCount = (int) generated.stream().filter(g -> "LOCAL".equals(g[1])).count();
            int foreignCount = count - localCount;
            if (localCount > 0) {
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=" + localBatch
                        + "|dir=" + subdir + "|category=LOCAL|prefix=" + tip.toLowerCase(Locale.ROOT)
                        + "|chunkSize=" + localCount + "|completed=0|total=" + count);
            }
            if (foreignCount > 0) {
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=" + foreignBatch
                        + "|dir=" + subdir + "|category=FOREIGN|prefix=" + tip.toLowerCase(Locale.ROOT)
                        + "|chunkSize=" + foreignCount + "|completed=0|total=" + count);
            }
            int done = 0;
            long localBytes = 256L, foreignBytes = 256L;
            for (String[] g : generated) {
                String target = "LOCAL".equals(g[1]) ? localBatch : foreignBatch;
                long b = Long.parseLong(g[2]);
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_START|file=" + g[0]
                        + "|target=" + target + "|dir=" + subdir + "|category=" + g[1] + "|completed=" + done + "|total=" + count);
                if (!sleepInterruptibly(job, 150)) return false;
                done++;
                if ("LOCAL".equals(g[1])) localBytes += b; else foreignBytes += b;
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=" + g[0]
                        + "|target=" + target + "|dir=" + subdir + "|category=" + g[1] + "|bytes=" + b + "|completed=" + done + "|total=" + count);
            }
            if (localCount > 0) {
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_DONE|outputFile=" + localBatch
                        + "|dir=" + subdir + "|category=LOCAL|prefix=" + tip.toLowerCase(Locale.ROOT)
                        + "|filesInBatch=" + localCount + "|bytes=" + localBytes + "|completed=" + done + "|total=" + count);
            }
            if (foreignCount > 0) {
                job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_DONE|outputFile=" + foreignBatch
                        + "|dir=" + subdir + "|category=FOREIGN|prefix=" + tip.toLowerCase(Locale.ROOT)
                        + "|filesInBatch=" + foreignCount + "|bytes=" + foreignBytes + "|completed=" + done + "|total=" + count);
            }
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_DONE|category=ALL|completed=" + done + "|total=" + count + "|percent=100.0");
        }
        return true;
    }

    private boolean simulateChargesJob(ManagedJob job, String stamp) throws InterruptedException {
        String dir = "/u01/file_exchange/bovasig/ChargesOutput";
        List<String> files = List.of(
                "BOVASIG_" + stamp + "_HDR.txt",
                "BOVASIG_" + stamp + "_DTL.txt",
                "BOVASIG_" + stamp + "_CRC.txt"
        );
        return simulateSimpleFilesJob(job, dir, files);
    }

    private boolean simulateSimpleFilesJob(ManagedJob job, String dir, List<String> files) throws InterruptedException {
        int total = files.size();
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_START|completed=0|total=" + total + "|percent=0.0|dir=" + dir);
        for (int i = 0; i < total; i++) {
            String f = files.get(i);
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_START|file=" + f
                    + "|dir=" + dir + "|completed=" + i + "|total=" + total);
            if (!sleepInterruptibly(job, 550)) return false;
            int recs = 120 + (i * 85);
            long bytes = 14800L + (i * 9400L);
            job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_DONE|file=" + f
                    + "|dir=" + dir + "|records=" + recs + "|bytes=" + bytes + "|completed=" + (i + 1) + "|total=" + total);
        }
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_DONE|completed=" + total + "|total=" + total + "|percent=100.0");
        job.handleOutputLine("@@BOVASIG_PROGRESS|phase=FINALIZING|event=PHASE_START|message=Updating BV_PROCESSES status to 10");
        return sleepInterruptibly(job, 300);
    }

    private boolean sleepInterruptibly(ManagedJob job, long ms) throws InterruptedException {
        long deadline = System.currentTimeMillis() + ms;
        while (System.currentTimeMillis() < deadline) {
            if (job.stopRequested.get()) {
                job.status = "STOPPED";
                job.exitCode = 143;
                job.endedAt = TS.format(Instant.now());
                job.appendLine("[MOCK] Received stop signal — gracefully terminated.");
                return false;
            }
            Thread.sleep(Math.min(50, Math.max(10, deadline - System.currentTimeMillis())));
        }
        return !job.stopRequested.get();
    }

    public ActionResponseDto stopManagedJob(String executionId, boolean force, boolean markDbProcessStopped, String username) {
        ManagedJob job = jobs.get(executionId);
        if (job == null) {
            return ActionResponseDto.error("Managed job not found: " + executionId);
        }
        job.stopRequested.set(true);
        job.appendLine("[UI] Stop requested by " + username + (force ? " (FORCE)" : " (GRACEFUL)"));

        if (job.process != null && job.process.isAlive()) {
            if (force) {
                job.process.destroyForcibly();
            } else {
                job.process.destroy();
            }
        } else if (props.isMockJobExecution() && "RUNNING".equals(job.status)) {
            job.status = "STOPPED";
            job.exitCode = force ? 137 : 143;
            job.endedAt = TS.format(Instant.now());
            job.appendLine("[MOCK] Terminated by " + username);
            job.progressTracker.markTerminalStatus(job.status);
            job.broadcastProgress(true);
            job.completeEmitters();
        }

        if (markDbProcessStopped && job.processId != null) {
            dbRepo.stopDbProcess(job.processId, username);
        }
        return ActionResponseDto.ok("Stop signal sent to " + job.item.displayName() + " (" + executionId + ")", job.toDto(false));
    }

    public ActionResponseDto stopExternalHostProcess(long pid, boolean force, String username) {
        Optional<ProcessHandle> opt = ProcessHandle.of(pid);
        if (opt.isEmpty()) {
            return ActionResponseDto.error("Process PID " + pid + " not found");
        }
        ProcessHandle ph = opt.get();
        String cmdLine = ph.info().commandLine().orElse("") + " " + ph.info().command().orElse("");
        boolean isBovasig = BOVASIG_CLASS_MARKERS.stream().anyMatch(cmdLine::contains)
                && !cmdLine.toLowerCase().contains("bovasig-ui");
        if (!isBovasig) {
            return ActionResponseDto.error("Refused to stop PID " + pid + ": does not match a BOVASIG job process");
        }
        boolean stopped = force ? ph.destroyForcibly() : ph.destroy();
        return stopped
                ? ActionResponseDto.ok("Sent " + (force ? "SIGKILL" : "SIGTERM") + " to PID " + pid + " by " + username)
                : ActionResponseDto.error("OS declined stop request for PID " + pid);
    }

    public List<String> getLogs(String executionId) {
        ManagedJob job = jobs.get(executionId);
        return job == null ? List.of() : job.snapshotLogs();
    }

    public SseEmitter streamLogs(String executionId) {
        SseEmitter emitter = new SseEmitter(0L);
        ManagedJob job = jobs.get(executionId);
        if (job == null) {
            emitter.complete();
            return emitter;
        }
        job.addEmitter(emitter);
        return emitter;
    }

    @PreDestroy
    public void shutdown() {
        executor.shutdownNow();
    }

    private static class ManagedJob {
        final String executionId;
        final JavaJobCatalogItemDto item;
        final String environment;
        final String mode;
        final Long processId;
        final List<String> command;
        final String triggeredBy;
        final boolean highMemory;
        final long startedEpochMs;
        final String startedAt;
        final int maxLines;
        final AtomicBoolean stopRequested = new AtomicBoolean(false);
        final CountDownLatch completionLatch = new CountDownLatch(1);
        final Deque<String> logs = new ArrayDeque<>();
        final Set<SseEmitter> emitters = ConcurrentHashMap.newKeySet();
        final JobProgressTracker progressTracker;
        long lastProgressBroadcastMs = 0L;

        volatile Process process;
        volatile Long pid;
        volatile String status = "RUNNING";
        volatile Integer exitCode;
        volatile String endedAt;

        ManagedJob(String executionId, JavaJobCatalogItemDto item, String environment, String mode,
                   Long processId, List<String> command, String triggeredBy, boolean highMemory, int maxLines) {
            this.executionId = executionId;
            this.item = item;
            this.environment = environment;
            this.mode = mode;
            this.processId = processId;
            this.command = command;
            this.triggeredBy = triggeredBy;
            this.highMemory = highMemory;
            this.maxLines = maxLines;
            this.startedEpochMs = System.currentTimeMillis();
            this.startedAt = TS.format(Instant.ofEpochMilli(startedEpochMs));
            this.progressTracker = new JobProgressTracker(item.key(), mode, this.startedEpochMs);
        }

        void handleOutputLine(String rawLine) {
            JobProgressTracker.ParseResult parsed = progressTracker.processLine(rawLine);
            if (parsed.protocolLine()) {
                if (parsed.milestoneLog() != null) {
                    appendLine(parsed.milestoneLog());
                }
                broadcastProgress(parsed.significantChange());
            } else {
                appendLine(rawLine);
                if (parsed.significantChange()) {
                    broadcastProgress(true);
                }
            }
        }

        synchronized void broadcastProgress(boolean force) {
            if (emitters.isEmpty()) return;
            long now = System.currentTimeMillis();
            if (!force && (now - lastProgressBroadcastMs) < 120L) {
                return;
            }
            lastProgressBroadcastMs = now;
            JobProgressDto dto = progressTracker.toDto(true);
            for (SseEmitter emitter : emitters) {
                try {
                    emitter.send(SseEmitter.event().name("progress").data(dto));
                } catch (IOException e) {
                    emitters.remove(emitter);
                }
            }
        }

        synchronized void appendLine(String line) {
            String stamped = "[" + TS.format(Instant.now()) + "] " + line;
            if (logs.size() >= maxLines) {
                logs.removeFirst();
            }
            logs.addLast(stamped);
            for (SseEmitter emitter : emitters) {
                try {
                    emitter.send(SseEmitter.event().name("log").data(stamped));
                } catch (IOException e) {
                    emitters.remove(emitter);
                }
            }
        }

        synchronized List<String> snapshotLogs() {
            return new ArrayList<>(logs);
        }

        synchronized void addEmitter(SseEmitter emitter) {
            emitter.onCompletion(() -> emitters.remove(emitter));
            emitter.onTimeout(() -> emitters.remove(emitter));
            try {
                emitter.send(SseEmitter.event().name("progress").data(progressTracker.toDto(true)));
            } catch (IOException e) {
                return;
            }
            for (String existing : logs) {
                try {
                    emitter.send(SseEmitter.event().name("log").data(existing));
                } catch (IOException e) {
                    return;
                }
            }
            if (!"RUNNING".equals(status)) {
                try {
                    emitter.send(SseEmitter.event().name("status").data(status));
                } catch (IOException ignored) {}
                emitter.complete();
            } else {
                emitters.add(emitter);
            }
        }

        void completeEmitters() {
            completionLatch.countDown();
            for (SseEmitter emitter : emitters) {
                try {
                    emitter.send(SseEmitter.event().name("status").data(status));
                    emitter.complete();
                } catch (Exception ignored) {}
            }
            emitters.clear();
        }

        synchronized JavaJobExecutionDto toDto(boolean includeProgressDetails) {
            return new JavaJobExecutionDto(
                    executionId, item.key(), item.displayName(), item.mainClass(),
                    environment, mode, processId, command, pid, status, exitCode,
                    startedAt, endedAt, triggeredBy, highMemory, false, logs.size(),
                    progressTracker.toDto(includeProgressDetails)
            );
        }
    }
}
