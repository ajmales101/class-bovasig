package com.bov.bovasig.ui.repository;

import com.bov.bovasig.ui.model.*;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicLong;

/**
 * In-memory realistic BOVASIG dataset for local development and demo without a live Oracle DB.
 * Activate live Oracle with --spring.profiles.active=oracle.
 */
@Repository
@Profile("!oracle")
public class MockBovasigDbRepository implements BovasigDbRepository {

    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss");
    private static final DateTimeFormatter DT = DateTimeFormatter.ofPattern("yyyy-MM-dd");

    private final AtomicLong procSeq = new AtomicLong(90420);
    private final AtomicLong logSeq = new AtomicLong(501200);
    private final AtomicLong paramSeq = new AtomicLong(300);
    private final AtomicLong trnLimSeq = new AtomicLong(40);
    private final AtomicLong tmplDetSeq = new AtomicLong(120);
    private final AtomicLong feeClassSeq = new AtomicLong(60);

    private final Map<Long, DbProcessDto> processes = new ConcurrentHashMap<>();
    private final List<RunLogDto> runLogs = new CopyOnWriteArrayList<>();
    private final List<RunLogDto> onlineLogs = new CopyOnWriteArrayList<>();
    private final Map<String, SchedulerJobDto> schedulerJobs = new ConcurrentHashMap<>();
    private final Map<String, List<SchedulerRunDetailDto>> schedulerHistory = new ConcurrentHashMap<>();

    private final Map<Long, ParameterDto> parameters = new ConcurrentHashMap<>();
    private final Map<Long, TrnLimitParamDto> trnLimits = new ConcurrentHashMap<>();
    private final Map<Long, TemplateDetailDto> templateDetails = new ConcurrentHashMap<>();
    private final List<String> templateDescriptions = List.of(
            "SEPA Credit Transfer", "OBPM Domestic Transfer", "Card POS Purchase",
            "ATM Cash Withdrawal", "Direct Debit Utility", "Standing Order Payment",
            "Loan Principal Repayment", "Interest Liquidation"
    );
    private final Map<Long, FeeAccountClassDto> feeClasses = new ConcurrentHashMap<>();
    private final Map<String, ChargeExceptionDto> chargeExceptions = new ConcurrentHashMap<>();

    public MockBovasigDbRepository() {
        seedData();
    }

    private void seedData() {
        String today = LocalDate.now().format(DT);
        String yesterday = LocalDate.now().minusDays(1).format(DT);
        String now = LocalDateTime.now().format(TS);

        // Seed BV_PROCESSES across realistic EOD + Adhoc + Manual lifecycle states
        addSeedProcess(90418, 1, 10, yesterday, 0, today + " 01:12:04", today + " 01:38:42", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90417, 3, 4, yesterday, 0, today + " 01:40:10", null, "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90416, 4, 3, yesterday, 0, today + " 01:45:00", null, "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90415, 10, 3, yesterday, 0, today + " 01:52:18", null, "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90414, 11, 10, yesterday, 0, today + " 01:58:02", today + " 02:01:19", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90413, 14, 10, yesterday, 1, today + " 02:03:11", today + " 02:04:40", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90412, 5, 10, yesterday, 0, today + " 02:05:10", today + " 02:06:01", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90411, 6, 10, yesterday, 0, today + " 02:06:03", today + " 02:07:12", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90410, 1, 10, today, 0, today + " 09:14:22", today + " 09:14:38", "ADHOC", "MANUALY", "40012345678", "301", "OP_MARIA");
        addSeedProcess(90409, 12, 10, yesterday, 0, today + " 02:08:11", today + " 02:09:44", "EOD", "AUTOMATIC", null, "301", "SYSTEM");
        addSeedProcess(90408, 20, 1, yesterday, 0, null, null, "EOY", "MANUALY", null, "301", "ADMIN");

        // Seed BV_RUN_LOG
        appendLog(90418L, 1, "STATEMENTGEN_ADHOC.accounts_set", yesterday, "Prepared 42,810 CASA statements for batch", "SYSTEM", "batch", null);
        appendLog(90418L, 1, "STATEMENTS.XmlBOV", yesterday, "Generated XML files and packaged 22 LOCAL + 5 FOREIGN batches", "SYSTEM", "batch", null);
        appendLog(90417L, 1, "LOAN_STATEMENTS.loan_accounts_set", yesterday, "Prepared 11,420 Loan statements", "SYSTEM", "batch", null);
        appendLog(90417L, 1, "STATEMENTS.LoanStatements", yesterday, "Generating XML batch files (progress: 6,200 / 11,420)", "SYSTEM", "batch", null);
        appendLog(90413L, 2, "CSVREPORTS.VAT_INVOICING", yesterday, "ORA-01403 warning on invoice #88122 — skipped and logged", "SYSTEM", "batch", null);
        appendLog(90410L, 1, "STATEMENTS.XmlBOV", today, "Adhoc statement generated for account 40012345678", "OP_MARIA", "adhoc", "40012345678");

        onlineLogs.add(new RunLogDto(logSeq.incrementAndGet(), 8801L, 1, "INFO", "ONLINE_DAILY_TRN.GET_ONLINE_DAILY_TRN",
                today, "Enriched 1,420 online transactions from OBPM", now, "SYSTEM", "online", null));

        // Seed Oracle DBMS_SCHEDULER jobs
        addSchedulerJob("IS_EOD_JOB", "STORED_PROCEDURE", "BOVASIG.IS_EOD", true, "SCHEDULED", false,
                "FREQ=MINUTELY;INTERVAL=5", today + " 01:05:00", "+000 00:48:12", today + " 17:00:00", 1420, 3,
                "Main EOD detector and PL/SQL staging orchestrator", null, null);
        addSchedulerJob("ONLINE_DAILY_TRN_JOB", "STORED_PROCEDURE", "BOVASIG.ONLINE_DAILY_TRN.GET_ONLINE_DAILY_TRN", true, "RUNNING", true,
                "FREQ=MINUTELY;INTERVAL=2", now, "+000 00:00:18", today + " 17:02:00", 98412, 14,
                "Near-real-time OBPM / IB transaction enrichment", 412L, "+000 00:00:09");
        addSchedulerJob("EOD_LOANS_JOB", "PLSQL_BLOCK", "BEGIN LOAN_STATEMENTS.LOAN_ACCOUNTS_SET(...); END;", true, "SCHEDULED", false,
                "FREQ=DAILY;BYHOUR=1;BYMINUTE=30", today + " 01:30:00", "+000 00:14:22", LocalDate.now().plusDays(1) + " 01:30:00", 365, 1,
                "Loan statement staging job spawned during EOD", null, null);
        addSchedulerJob("DELETE_STG_TABELS_JOB", "STORED_PROCEDURE", "BOVASIG.DELETE_STG_TABELS", true, "SCHEDULED", false,
                "FREQ=WEEKLY;BYDAY=SUN;BYHOUR=4", yesterday + " 04:00:00", "+000 00:02:05", LocalDate.now().plusDays(4) + " 04:00:00", 52, 0,
                "Housekeeping cleanup of dated backup staging tables", null, null);
        addSchedulerJob("RUN_SOF_EOY_JOB", "STORED_PROCEDURE", "BOVASIG.RUN_SOF_EOY", false, "DISABLED", false,
                "FREQ=YEARLY;BYMONTH=JAN;BYMONTHDAY=2;BYHOUR=3", "2026-01-02 03:00:00", "+000 02:18:45", null, 4, 0,
                "Annual Statement of Fees (EOY) staging job", null, null);

        // Seed BV_PARAMETRII
        addParam("FCUBS_SCHEMA", "FCUBS", null, null);
        addParam("BOVSECURITY_SCHEMA", "BOVASIG", null, null);
        addParam("XML_OUTPUT_DIR", "/u01/file_exchange/bovasig/XmlOutput/CASA/", null, null);
        addParam("LOAN_OUTPUT_DIR", "/u01/file_exchange/bovasig/XmlOutput/LOANS/", null, null);
        addParam("ADHOC_STATEMENTS_PATH", "/u01/file_exchange/bovasig/XmlOutput/ADHOC/", null, null);
        addParam("XML_SOF", "/u01/file_exchange/bovasig/XmlOutput/SOF/", null, null);
        addParam("VAT_OUTPUT_DIR", "/u01/file_exchange/bovasig/XmlOutput/VAT/", null, null);
        addParam("OUTPUT_DIR_CORONA", "/u01/file_exchange/bovasig/Corona/", null, null);
        addParam("OUTPUT_DIR_FW", "/u01/file_exchange/bovasig/Forwards/", null, null);
        addParam("OUTPUT_DIR_UTIL", "/u01/file_exchange/bovasig/Utility/", null, null);
        addParam("CHARGES", "/u01/file_exchange/bovasig/Charges/Out/", "/u01/file_exchange/bovasig/Charges/Dest/", null);
        addParam("BANK_BIC", "VALLMTMT", null, null);
        addParam("BANK_ADDRESS", "Bank of Valletta p.l.c., 58 Zachary Street, Valletta VLT 1130, Malta", null, null);
        addParam("DIRECT_MARKETING", "Y", "Marketing footer enabled", null);
        addParam("DEPOSIT_COMPENSATION", "Y", "DCS notice enabled", null);

        // Seed BV_TRN_LIMIT_PARAMS
        addTrnLimit("CUR01", 500, 31, "A", "Current Account Standard", 1);
        addTrnLimit("SAV02", 250, 31, "A", "Savings Account Retail", 1);
        addTrnLimit("CORP1", 2000, 31, "M", "Corporate High-Volume", 1);

        // Seed BV_TEMPLATE_DETAILS
        addTmplDet("SCT", 1L, "SEPA Credit Transfer", "1", "PM%", null, "C", "C");
        addTmplDet("POS", 3L, "Card POS Purchase", "1", "CD%", null, "D", "%");
        addTmplDet("ATM", 4L, "ATM Cash Withdrawal", "1", "CD%", null, "D", "%");
        addTmplDet("UTL", 5L, "Direct Debit Utility", "1", "DD%", null, "D", "C");

        // Seed BV_FEES_ACCOUNT_CLASSES
        addFeeClass("CUR01", "Current Account Personal", 1);
        addFeeClass("CUR02", "Current Account Joint", 1);
        addFeeClass("SAV01", "Savings Account Classic", 1);

        // Seed BV_CHARGE_EXCEPTIONS
        chargeExceptions.put("STF01", new ChargeExceptionDto("STF01", "Staff Exempt Accounts", "CASA", "ADMIN", now));
        chargeExceptions.put("GOV99", new ChargeExceptionDto("GOV99", "Government Entities", "CASA", "ADMIN", now));
        chargeExceptions.put("LNE01", new ChargeExceptionDto("LNE01", "Subsidized SME Loans", "LOAN", "ADMIN", now));
    }

    private void addSeedProcess(long id, int type, int status, String bankDate, long errors,
                                String started, String ended, String reason, String runType,
                                String contAdhoc, String branch, String createdBy) {
        processes.put(id, new DbProcessDto(
                id, type, DbProcessDto.resolveTypeName(type),
                status, DbProcessDto.resolveStatusLabel(status),
                bankDate, errors, started, ended, started != null ? started : LocalDateTime.now().format(TS),
                createdBy, contAdhoc, reason, branch, runType, null, null));
    }

    private void appendLog(Long procId, int lgType, String program, String bankDate, String desc,
                           String user, String runType, String cont) {
        runLogs.add(0, new RunLogDto(
                logSeq.incrementAndGet(), procId, lgType, lgType == 2 ? "ERROR" : "INFO",
                program, bankDate, desc, LocalDateTime.now().format(TS), user, runType, cont));
    }

    private void addSchedulerJob(String name, String type, String action, boolean enabled, String state,
                                 boolean running, String interval, String lastStart, String lastDur,
                                 String nextRun, long runs, long fails, String comments,
                                 Long sid, String elapsed) {
        schedulerJobs.put(name, new SchedulerJobDto(name, type, action, enabled, state, running,
                interval, lastStart, lastDur, nextRun, runs, fails, comments, sid, elapsed));
        List<SchedulerRunDetailDto> hist = new CopyOnWriteArrayList<>();
        hist.add(new SchedulerRunDetailDto(logSeq.incrementAndGet(), name, "SUCCEEDED", lastStart, lastStart, lastDur, 0L, "Completed normally"));
        schedulerHistory.put(name, hist);
    }

    private void addParam(String name, String v1, String v2, String v3) {
        long pk = paramSeq.incrementAndGet();
        String now = LocalDateTime.now().format(TS);
        parameters.put(pk, new ParameterDto(pk, pk, name, v1, v2, v3, v1, v2, v3, "ADMIN", now, "ADMIN", now, LocalDate.now().format(DT)));
    }

    private void addTrnLimit(String ac, int lim, int dom, String freq, String desc, int status) {
        long id = trnLimSeq.incrementAndGet();
        String now = LocalDateTime.now().format(TS);
        trnLimits.put(id, new TrnLimitParamDto(id, ac, lim, dom, freq, desc, status,
                LocalDate.now().minusMonths(6).format(DT), null, "ADMIN", now, null, null));
    }

    private void addTmplDet(String code, long tmplId, String desc, String status, String likeMod,
                            String notLikeMod, String dbCr, String txType) {
        long id = tmplDetSeq.incrementAndGet();
        String now = LocalDateTime.now().format(TS);
        templateDetails.put(id, new TemplateDetailDto(id, code, tmplId, desc, status,
                LocalDate.now().minusMonths(3).format(DT), null, "ADMIN", now, null, null,
                likeMod, notLikeMod, dbCr, txType));
    }

    private void addFeeClass(String ac, String desc, int status) {
        long id = feeClassSeq.incrementAndGet();
        String now = LocalDateTime.now().format(TS);
        feeClasses.put(id, new FeeAccountClassDto(id, ac, desc, status,
                LocalDate.now().minusMonths(12).format(DT), null, "ADMIN", now, null, null));
    }

    @Override
    public String getDataSourceMode() {
        return "MOCK";
    }

    @Override
    public Map<String, String> getBankingDates() {
        return Map.of(
                "today", LocalDate.now().format(DT),
                "prevWorkingDay", LocalDate.now().minusDays(1).format(DT),
                "nextWorkingDay", LocalDate.now().plusDays(1).format(DT)
        );
    }

    @Override
    public List<DbProcessDto> listProcesses(Integer prType, Integer prStatus, String search, int limit) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return processes.values().stream()
                .filter(p -> prType == null || p.prType() == prType)
                .filter(p -> prStatus == null || p.prStatus() == prStatus)
                .filter(p -> q.isEmpty()
                        || String.valueOf(p.prId()).contains(q)
                        || p.prTypeName().toLowerCase().contains(q)
                        || (p.prReason() != null && p.prReason().toLowerCase().contains(q))
                        || (p.prCreatedBy() != null && p.prCreatedBy().toLowerCase().contains(q))
                        || (p.prContAdhoc() != null && p.prContAdhoc().toLowerCase().contains(q)))
                .sorted(Comparator.comparingLong(DbProcessDto::prId).reversed())
                .limit(Math.max(1, Math.min(limit, 500)))
                .toList();
    }

    @Override
    public List<RunLogDto> getProcessLogs(long processId, int limit) {
        return runLogs.stream()
                .filter(l -> Objects.equals(l.lgProces(), processId))
                .limit(Math.max(1, Math.min(limit, 500)))
                .toList();
    }

    @Override
    public List<RunLogDto> getRecentErrorLogs(int limit) {
        return runLogs.stream()
                .filter(l -> l.lgType() == 2)
                .limit(Math.max(1, Math.min(limit, 200)))
                .toList();
    }

    @Override
    public List<RunLogDto> getRecentOnlineLogs(int limit) {
        return onlineLogs.stream().limit(Math.max(1, Math.min(limit, 200))).toList();
    }

    @Override
    public ActionResponseDto createManualProcess(ManualProcessRequest req, String username) {
        boolean alreadyActive = processes.values().stream()
                .anyMatch(p -> p.prType() == req.prType() && p.prStatus() != 10);
        if (alreadyActive) {
            return ActionResponseDto.error("Active process already exists for type " + req.prType() + " (status <> 10)");
        }
        long id = procSeq.incrementAndGet();
        String now = LocalDateTime.now().format(TS);
        String bDate = (req.bankDate() != null && !req.bankDate().isBlank()) ? req.bankDate() : LocalDate.now().format(DT);
        DbProcessDto created = new DbProcessDto(
                id, req.prType(), DbProcessDto.resolveTypeName(req.prType()),
                1, DbProcessDto.resolveStatusLabel(1),
                bDate, 0, null, null, now, username, req.contAdhoc(),
                req.reason() != null && !req.reason().isBlank() ? req.reason() : "MANUAL",
                req.branch() != null && !req.branch().isBlank() ? req.branch() : "301",
                req.runType() != null && !req.runType().isBlank() ? req.runType() : "MANUALY",
                null, null
        );
        processes.put(id, created);
        appendLog(id, 1, "ACTUALIZARI.add_manual_process", bDate, "Manual process created by " + username, username, "manual", req.contAdhoc());
        return ActionResponseDto.ok("Created manual process #" + id, Map.of("prId", id));
    }

    @Override
    public ActionResponseDto stopDbProcess(long processId, String username) {
        DbProcessDto existing = processes.get(processId);
        if (existing == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        String now = LocalDateTime.now().format(TS);
        processes.put(processId, new DbProcessDto(
                existing.prId(), existing.prType(), existing.prTypeName(),
                10, DbProcessDto.resolveStatusLabel(10),
                existing.prBankDate(), existing.prErrors(), existing.prStarted(), now,
                existing.prDateCreated(), existing.prCreatedBy(), existing.prContAdhoc(),
                existing.prReason(), existing.prBranch(), existing.prRunType(),
                existing.prEoyStartDt(), existing.prEoyEndDt()
        ));
        appendLog(processId, 1, "ACTUALIZARI.add_manual_process", existing.prBankDate(),
                "Process stopped (status set to 10) by " + username, username, "manual", existing.prContAdhoc());
        return ActionResponseDto.ok("Process #" + processId + " marked Finished (status 10)");
    }

    @Override
    public ActionResponseDto rerunDbProcess(long processId, String username) {
        DbProcessDto existing = processes.get(processId);
        if (existing == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        processes.put(processId, new DbProcessDto(
                existing.prId(), existing.prType(), existing.prTypeName(),
                1, DbProcessDto.resolveStatusLabel(1),
                existing.prBankDate(), 0, null, null,
                existing.prDateCreated(), existing.prCreatedBy(), existing.prContAdhoc(),
                existing.prReason(), existing.prBranch(), existing.prRunType(),
                existing.prEoyStartDt(), existing.prEoyEndDt()
        ));
        appendLog(processId, 1, "ACTUALIZARI.add_manual_process", existing.prBankDate(),
                "Process reset to Initiated (status 1) for rerun by " + username, username, "manual", existing.prContAdhoc());
        return ActionResponseDto.ok("Process #" + processId + " queued for rerun (status 1)");
    }

    @Override
    public ActionResponseDto restartDbProcess(long processId, String username) {
        DbProcessDto existing = processes.get(processId);
        if (existing == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        if (existing.prStatus() != 10) {
            stopDbProcess(processId, username);
        }
        rerunDbProcess(processId, username);
        return ActionResponseDto.ok("Restarted DB process #" + processId + " (stopped & reset to status 1)");
    }

    @Override
    public List<SchedulerJobDto> listSchedulerJobs() {
        return schedulerJobs.values().stream()
                .sorted(Comparator.comparing((SchedulerJobDto j) -> !j.running()).thenComparing(SchedulerJobDto::jobName))
                .toList();
    }

    @Override
    public List<SchedulerRunDetailDto> getSchedulerJobHistory(String jobName, int limit) {
        return schedulerHistory.getOrDefault(jobName, List.of()).stream().limit(limit).toList();
    }

    @Override
    public ActionResponseDto runSchedulerJob(String jobName, String username) {
        SchedulerJobDto j = schedulerJobs.get(jobName);
        if (j == null) return ActionResponseDto.error("Scheduler job not found: " + jobName);
        String now = LocalDateTime.now().format(TS);
        schedulerJobs.put(jobName, new SchedulerJobDto(
                j.jobName(), j.jobType(), j.jobAction(), true, "RUNNING", true,
                j.repeatInterval(), now, j.lastRunDuration(), j.nextRunDate(),
                j.runCount() + 1, j.failureCount(), j.comments(), 500L + j.runCount(), "+000 00:00:01"
        ));
        schedulerHistory.computeIfAbsent(jobName, k -> new CopyOnWriteArrayList<>())
                .add(0, new SchedulerRunDetailDto(logSeq.incrementAndGet(), jobName, "RUNNING", now, now, "+000 00:00:01", 0L,
                        "Triggered manually by " + username));
        return ActionResponseDto.ok("Started scheduler job " + jobName + " (mock mode)");
    }

    @Override
    public ActionResponseDto stopSchedulerJob(String jobName, boolean force, String username) {
        SchedulerJobDto j = schedulerJobs.get(jobName);
        if (j == null) return ActionResponseDto.error("Scheduler job not found: " + jobName);
        String now = LocalDateTime.now().format(TS);
        schedulerJobs.put(jobName, new SchedulerJobDto(
                j.jobName(), j.jobType(), j.jobAction(), j.enabled(), j.enabled() ? "SCHEDULED" : "DISABLED", false,
                j.repeatInterval(), j.lastStartDate(), j.lastRunDuration(), j.nextRunDate(),
                j.runCount(), j.failureCount(), j.comments(), null, null
        ));
        schedulerHistory.computeIfAbsent(jobName, k -> new CopyOnWriteArrayList<>())
                .add(0, new SchedulerRunDetailDto(logSeq.incrementAndGet(), jobName, "STOPPED", now, j.lastStartDate(), "+000 00:00:12", 0L,
                        "Stopped by " + username + (force ? " (FORCE)" : "")));
        return ActionResponseDto.ok("Stopped scheduler job " + jobName + (force ? " (FORCE)" : ""));
    }

    @Override
    public ActionResponseDto restartSchedulerJob(String jobName, boolean force, String username) {
        SchedulerJobDto j = schedulerJobs.get(jobName);
        if (j == null) return ActionResponseDto.error("Scheduler job not found: " + jobName);
        if (j.running()) {
            stopSchedulerJob(jobName, force, username);
        }
        runSchedulerJob(jobName, username);
        return ActionResponseDto.ok("Restarted scheduler job " + jobName + " (mock mode)");
    }

    @Override
    public ActionResponseDto setSchedulerJobEnabled(String jobName, boolean enabled, String username) {
        SchedulerJobDto j = schedulerJobs.get(jobName);
        if (j == null) return ActionResponseDto.error("Scheduler job not found: " + jobName);
        schedulerJobs.put(jobName, new SchedulerJobDto(
                j.jobName(), j.jobType(), j.jobAction(), enabled,
                j.running() ? "RUNNING" : (enabled ? "SCHEDULED" : "DISABLED"), j.running(),
                j.repeatInterval(), j.lastStartDate(), j.lastRunDuration(), j.nextRunDate(),
                j.runCount(), j.failureCount(), j.comments(), j.runningSessionId(), j.runningElapsedTime()
        ));
        return ActionResponseDto.ok((enabled ? "Enabled " : "Disabled ") + jobName);
    }

    @Override
    public List<ParameterDto> listParameters(String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return parameters.values().stream()
                .filter(p -> q.isEmpty()
                        || (p.prNume() != null && p.prNume().toLowerCase().contains(q))
                        || (p.prValoare1En() != null && p.prValoare1En().toLowerCase().contains(q))
                        || (p.prValoare2En() != null && p.prValoare2En().toLowerCase().contains(q))
                        || (p.prValoare3En() != null && p.prValoare3En().toLowerCase().contains(q)))
                .sorted(Comparator.comparing(ParameterDto::prNume, Comparator.nullsLast(String::compareToIgnoreCase)))
                .toList();
    }

    @Override
    public ActionResponseDto saveParameter(ParameterDto dto, String cmd, String username) {
        String now = LocalDateTime.now().format(TS);
        if ("stergere".equals(cmd)) {
            if (dto.prParPk() == null || parameters.remove(dto.prParPk()) == null) {
                return ActionResponseDto.error("Parameter not found");
            }
            return ActionResponseDto.ok("Deleted parameter " + dto.prNume());
        }
        long pk = "nou".equals(cmd) || dto.prParPk() == null ? paramSeq.incrementAndGet() : dto.prParPk();
        long id = dto.prId() != null ? dto.prId() : pk;
        ParameterDto saved = new ParameterDto(pk, id, dto.prNume(),
                dto.prValoare1Ro(), dto.prValoare2Ro(), dto.prValoare3Ro(),
                dto.prValoare1En(), dto.prValoare2En(), dto.prValoare3En(),
                username, now, username, now, LocalDate.now().format(DT));
        parameters.put(pk, saved);
        return ActionResponseDto.ok("Saved parameter " + dto.prNume(), saved);
    }

    @Override
    public List<TrnLimitParamDto> listTrnLimitParams(String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return trnLimits.values().stream()
                .filter(t -> q.isEmpty()
                        || (t.accountClass() != null && t.accountClass().toLowerCase().contains(q))
                        || (t.description() != null && t.description().toLowerCase().contains(q)))
                .sorted(Comparator.comparing(TrnLimitParamDto::status, Comparator.nullsLast(Comparator.reverseOrder()))
                        .thenComparing(TrnLimitParamDto::accountClass, Comparator.nullsLast(String::compareToIgnoreCase)))
                .toList();
    }

    @Override
    public ActionResponseDto saveTrnLimitParam(TrnLimitParamDto dto, String cmd, String username) {
        String now = LocalDateTime.now().format(TS);
        if ("stergere".equals(cmd)) {
            TrnLimitParamDto ex = dto.id() != null ? trnLimits.get(dto.id()) : null;
            if (ex == null) return ActionResponseDto.error("Transaction limit not found");
            trnLimits.put(ex.id(), new TrnLimitParamDto(ex.id(), ex.accountClass(), ex.stmtTrnnoLimit(),
                    ex.dayInMonth(), ex.stmtFreq(), ex.description(), 0, ex.startDate(),
                    LocalDate.now().format(DT), ex.createdBy(), ex.dateCreated(), username, now));
            return ActionResponseDto.ok("Deactivated transaction limit for " + ex.accountClass());
        }
        long id = "nou".equals(cmd) || dto.id() == null ? trnLimSeq.incrementAndGet() : dto.id();
        TrnLimitParamDto saved = new TrnLimitParamDto(id, dto.accountClass(), dto.stmtTrnnoLimit(),
                dto.dayInMonth(), dto.stmtFreq(), dto.description(), 1,
                dto.startDate() != null ? dto.startDate() : LocalDate.now().format(DT),
                null, dto.createdBy() != null ? dto.createdBy() : username,
                dto.dateCreated() != null ? dto.dateCreated() : now, username, now);
        trnLimits.put(id, saved);
        return ActionResponseDto.ok("Saved transaction limit for " + dto.accountClass(), saved);
    }

    @Override
    public List<TemplateDetailDto> listTemplateDetails(String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return templateDetails.values().stream()
                .filter(t -> q.isEmpty()
                        || (t.tmpldetTrnCode() != null && t.tmpldetTrnCode().toLowerCase().contains(q))
                        || (t.templateDescription() != null && t.templateDescription().toLowerCase().contains(q)))
                .sorted(Comparator.comparing(TemplateDetailDto::tmpldetStatus, Comparator.nullsLast(Comparator.reverseOrder()))
                        .thenComparing(TemplateDetailDto::tmpldetTrnCode, Comparator.nullsLast(String::compareToIgnoreCase)))
                .toList();
    }

    @Override
    public List<String> listTemplateDescriptions() {
        return templateDescriptions;
    }

    @Override
    public ActionResponseDto saveTemplateDetail(TemplateDetailDto dto, String cmd, String username) {
        String now = LocalDateTime.now().format(TS);
        if ("stergere".equals(cmd)) {
            TemplateDetailDto ex = dto.tmpldetId() != null ? templateDetails.get(dto.tmpldetId()) : null;
            if (ex == null) return ActionResponseDto.error("Template detail not found");
            templateDetails.put(ex.tmpldetId(), new TemplateDetailDto(ex.tmpldetId(), ex.tmpldetTrnCode(),
                    ex.tmpldetTemplateId(), ex.templateDescription(), "0", ex.tmpldetStartDate(),
                    LocalDate.now().format(DT), ex.tmpldetCreatedBy(), ex.tmpldetDateCreated(),
                    username, now, ex.likeModule(), ex.notLikeModule(), ex.tmplDbCr(), ex.transferType()));
            return ActionResponseDto.ok("Deactivated template mapping " + ex.tmpldetTrnCode());
        }
        long id = "nou".equals(cmd) || dto.tmpldetId() == null ? tmplDetSeq.incrementAndGet() : dto.tmpldetId();
        TemplateDetailDto saved = new TemplateDetailDto(id, dto.tmpldetTrnCode(),
                dto.tmpldetTemplateId() != null ? dto.tmpldetTemplateId() : 1L,
                dto.templateDescription(), "1",
                dto.tmpldetStartDate() != null ? dto.tmpldetStartDate() : LocalDate.now().format(DT),
                null, dto.tmpldetCreatedBy() != null ? dto.tmpldetCreatedBy() : username,
                dto.tmpldetDateCreated() != null ? dto.tmpldetDateCreated() : now,
                username, now, dto.likeModule(), dto.notLikeModule(), dto.tmplDbCr(), dto.transferType());
        templateDetails.put(id, saved);
        return ActionResponseDto.ok("Saved template mapping " + dto.tmpldetTrnCode(), saved);
    }

    @Override
    public List<FeeAccountClassDto> listFeeAccountClasses(String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return feeClasses.values().stream()
                .filter(f -> q.isEmpty()
                        || (f.accountClass() != null && f.accountClass().toLowerCase().contains(q))
                        || (f.description() != null && f.description().toLowerCase().contains(q)))
                .sorted(Comparator.comparing(FeeAccountClassDto::status, Comparator.nullsLast(Comparator.reverseOrder()))
                        .thenComparing(FeeAccountClassDto::accountClass, Comparator.nullsLast(String::compareToIgnoreCase)))
                .toList();
    }

    @Override
    public ActionResponseDto saveFeeAccountClass(FeeAccountClassDto dto, String cmd, String username) {
        String now = LocalDateTime.now().format(TS);
        if ("stergere".equals(cmd)) {
            FeeAccountClassDto ex = dto.id() != null ? feeClasses.get(dto.id()) : null;
            if (ex == null) return ActionResponseDto.error("Fee account class not found");
            feeClasses.put(ex.id(), new FeeAccountClassDto(ex.id(), ex.accountClass(), ex.description(), 0,
                    ex.startDate(), LocalDate.now().format(DT), ex.createdBy(), ex.dateCreated(), username, now));
            return ActionResponseDto.ok("Deactivated fee account class " + ex.accountClass());
        }
        long id = "nou".equals(cmd) || dto.id() == null ? feeClassSeq.incrementAndGet() : dto.id();
        FeeAccountClassDto saved = new FeeAccountClassDto(id, dto.accountClass(), dto.description(), 1,
                dto.startDate() != null ? dto.startDate() : LocalDate.now().format(DT),
                null, dto.createdBy() != null ? dto.createdBy() : username,
                dto.dateCreated() != null ? dto.dateCreated() : now, username, now);
        feeClasses.put(id, saved);
        return ActionResponseDto.ok("Saved fee account class " + dto.accountClass(), saved);
    }

    @Override
    public List<ChargeExceptionDto> listChargeExceptions(String search) {
        String q = search != null ? search.trim().toLowerCase() : "";
        return chargeExceptions.values().stream()
                .filter(c -> q.isEmpty()
                        || c.accountClass().toLowerCase().contains(q)
                        || (c.description() != null && c.description().toLowerCase().contains(q)))
                .sorted(Comparator.comparing(ChargeExceptionDto::accountClass))
                .toList();
    }

    @Override
    public ActionResponseDto saveChargeException(ChargeExceptionDto dto, String cmd, String username) {
        if ("stergere".equals(cmd)) {
            if (chargeExceptions.remove(dto.accountClass()) == null) {
                return ActionResponseDto.error("Charge exception not found: " + dto.accountClass());
            }
            return ActionResponseDto.ok("Deleted charge exception " + dto.accountClass());
        }
        if ("nou".equals(cmd) && chargeExceptions.containsKey(dto.accountClass())) {
            return ActionResponseDto.error("Account class " + dto.accountClass() + " is already attached.");
        }
        ChargeExceptionDto saved = new ChargeExceptionDto(dto.accountClass(), dto.description(),
                dto.acClassType(), username, LocalDateTime.now().format(TS));
        chargeExceptions.put(dto.accountClass(), saved);
        return ActionResponseDto.ok("Saved charge exception " + dto.accountClass(), saved);
    }
}
