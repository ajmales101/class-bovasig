package com.bov.bovasig.ui.repository;

import com.bov.bovasig.ui.model.*;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.ConnectionCallback;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.sql.CallableStatement;
import java.sql.Date;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Live Oracle implementation backed by BOVASIG schema tables, ACTUALIZARI PL/SQL package,
 * and Oracle DBMS_SCHEDULER data dictionary views.
 */
@Repository
@Profile("oracle")
public class OracleBovasigDbRepository implements BovasigDbRepository {

    private static final Pattern ORACLE_IDENTIFIER = Pattern.compile("^[A-Za-z0-9_$#]+$");

    private final JdbcTemplate jdbc;
    private final NamedParameterJdbcTemplate namedJdbc;

    public OracleBovasigDbRepository(JdbcTemplate jdbc, NamedParameterJdbcTemplate namedJdbc) {
        this.jdbc = jdbc;
        this.namedJdbc = namedJdbc;
    }

    @Override
    public String getDataSourceMode() {
        return "ORACLE";
    }

    @Override
    public Map<String, String> getBankingDates() {
        String sql = """
                SELECT TO_CHAR(TODAY, 'YYYY-MM-DD') AS today_str,
                       TO_CHAR(PREV_WORKING_DAY, 'YYYY-MM-DD') AS prev_str,
                       TO_CHAR(NEXT_WORKING_DAY, 'YYYY-MM-DD') AS next_str
                FROM BV_STTM_DATES
                WHERE BRANCH_CODE = '301' AND ROWNUM = 1
                """;
        List<Map<String, String>> rows = jdbc.query(sql, (rs, i) -> {
            Map<String, String> m = new LinkedHashMap<>();
            m.put("today", rs.getString("today_str"));
            m.put("prevWorkingDay", rs.getString("prev_str"));
            m.put("nextWorkingDay", rs.getString("next_str"));
            return m;
        });
        if (!rows.isEmpty()) {
            return rows.get(0);
        }
        return Map.of("today", "-", "prevWorkingDay", "-", "nextWorkingDay", "-");
    }

    @Override
    public List<DbProcessDto> listProcesses(Integer prType, Integer prStatus, String search, int limit) {
        int safeLimit = Math.max(1, Math.min(limit, 500));
        StringBuilder sb = new StringBuilder("""
                SELECT * FROM (
                  SELECT PR_ID, PR_TYPE, PR_STATUS,
                         TO_CHAR(PR_BANK_DATE, 'YYYY-MM-DD') AS PR_BANK_DATE,
                         NVL(PR_ERRORS, 0) AS PR_ERRORS,
                         TO_CHAR(PR_STARTED, 'YYYY-MM-DD HH24:MI:SS') AS PR_STARTED,
                         TO_CHAR(PR_ENDED, 'YYYY-MM-DD HH24:MI:SS') AS PR_ENDED,
                         TO_CHAR(PR_DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS PR_DATE_CREATED,
                         PR_CREATED_BY, PR_CONT_ADHOC, PR_REASON, PR_BRANCH, PR_RUN_TYPE,
                         TO_CHAR(PR_EOY_START_DT, 'YYYY-MM-DD') AS PR_EOY_START_DT,
                         TO_CHAR(PR_EOY_END_DT, 'YYYY-MM-DD') AS PR_EOY_END_DT
                  FROM BV_PROCESSES
                  WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (prType != null) {
            sb.append(" AND PR_TYPE = :prType");
            params.addValue("prType", prType);
        }
        if (prStatus != null) {
            sb.append(" AND PR_STATUS = :prStatus");
            params.addValue("prStatus", prStatus);
        }
        if (search != null && !search.isBlank()) {
            sb.append("""
                     AND (TO_CHAR(PR_ID) LIKE :q
                          OR UPPER(NVL(PR_CREATED_BY, '')) LIKE :q
                          OR UPPER(NVL(PR_REASON, '')) LIKE :q
                          OR UPPER(NVL(PR_CONT_ADHOC, '')) LIKE :q
                          OR UPPER(NVL(PR_BRANCH, '')) LIKE :q)
                    """);
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY PR_ID DESC ) WHERE ROWNUM <= :lim");
        params.addValue("lim", safeLimit);

        return namedJdbc.query(sb.toString(), params, (rs, i) -> {
            int type = rs.getInt("PR_TYPE");
            int status = rs.getInt("PR_STATUS");
            return new DbProcessDto(
                    rs.getLong("PR_ID"),
                    type,
                    DbProcessDto.resolveTypeName(type),
                    status,
                    DbProcessDto.resolveStatusLabel(status),
                    rs.getString("PR_BANK_DATE"),
                    rs.getLong("PR_ERRORS"),
                    rs.getString("PR_STARTED"),
                    rs.getString("PR_ENDED"),
                    rs.getString("PR_DATE_CREATED"),
                    rs.getString("PR_CREATED_BY"),
                    rs.getString("PR_CONT_ADHOC"),
                    rs.getString("PR_REASON"),
                    rs.getString("PR_BRANCH"),
                    rs.getString("PR_RUN_TYPE"),
                    rs.getString("PR_EOY_START_DT"),
                    rs.getString("PR_EOY_END_DT")
            );
        });
    }

    @Override
    public List<RunLogDto> getProcessLogs(long processId, int limit) {
        int safeLimit = Math.max(1, Math.min(limit, 500));
        String sql = """
                SELECT * FROM (
                  SELECT LG_ID, LG_PROCES, LG_TYPE, LG_PROGRAM,
                         TO_CHAR(LG_BANK_DATE, 'YYYY-MM-DD') AS LG_BANK_DATE,
                         LG_DESC,
                         TO_CHAR(LG_DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS LG_DATE_CREATED,
                         LG_CREATED_BY, LG_RUN_TYPE, LG_CONT
                  FROM BV_RUN_LOG
                  WHERE LG_PROCES = :pid
                  ORDER BY LG_ID DESC
                ) WHERE ROWNUM <= :lim
                """;
        return namedJdbc.query(sql,
                new MapSqlParameterSource().addValue("pid", processId).addValue("lim", safeLimit),
                OracleBovasigDbRepository::mapRunLog);
    }

    @Override
    public List<RunLogDto> getRecentErrorLogs(int limit) {
        int safeLimit = Math.max(1, Math.min(limit, 200));
        String sql = """
                SELECT * FROM (
                  SELECT LG_ID, LG_PROCES, LG_TYPE, LG_PROGRAM,
                         TO_CHAR(LG_BANK_DATE, 'YYYY-MM-DD') AS LG_BANK_DATE,
                         LG_DESC,
                         TO_CHAR(LG_DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS LG_DATE_CREATED,
                         LG_CREATED_BY, LG_RUN_TYPE, LG_CONT
                  FROM BV_RUN_LOG
                  WHERE LG_TYPE = 2
                  ORDER BY LG_ID DESC
                ) WHERE ROWNUM <= :lim
                """;
        return namedJdbc.query(sql, new MapSqlParameterSource("lim", safeLimit), OracleBovasigDbRepository::mapRunLog);
    }

    @Override
    public List<RunLogDto> getRecentOnlineLogs(int limit) {
        int safeLimit = Math.max(1, Math.min(limit, 200));
        String sql = """
                SELECT * FROM (
                  SELECT LG_ID, LG_PROCES, LG_TYPE, LG_PROGRAM,
                         TO_CHAR(LG_BANK_DATE, 'YYYY-MM-DD') AS LG_BANK_DATE,
                         LG_DESC,
                         TO_CHAR(LG_DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS LG_DATE_CREATED,
                         LG_CREATED_BY, LG_RUN_TYPE, LG_CONT
                  FROM BV_RUN_ONLINE_LOG
                  ORDER BY LG_ID DESC
                ) WHERE ROWNUM <= :lim
                """;
        return namedJdbc.query(sql, new MapSqlParameterSource("lim", safeLimit), OracleBovasigDbRepository::mapRunLog);
    }

    @Override
    @Transactional
    public ActionResponseDto createManualProcess(ManualProcessRequest req, String username) {
        return invokeAddManualProcess(null, req.prType(), req.bankDate(), username,
                req.reason() != null ? req.reason() : "MANUAL",
                req.branch(),
                req.runType() != null ? req.runType() : "MANUALY",
                req.contAdhoc(),
                "new");
    }

    @Override
    @Transactional
    public ActionResponseDto stopDbProcess(long processId, String username) {
        DbProcessDto proc = findProcess(processId);
        if (proc == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        return invokeAddManualProcess(processId, proc.prType(), formatDdMmYyyy(proc.prBankDate()), username,
                proc.prReason(), proc.prBranch(), proc.prRunType(), proc.prContAdhoc(), "stop");
    }

    @Override
    @Transactional
    public ActionResponseDto rerunDbProcess(long processId, String username) {
        DbProcessDto proc = findProcess(processId);
        if (proc == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        return invokeAddManualProcess(processId, proc.prType(), formatDdMmYyyy(proc.prBankDate()), username,
                proc.prReason(), proc.prBranch(), proc.prRunType(), proc.prContAdhoc(), "rerun");
    }

    @Override
    @Transactional
    public ActionResponseDto restartDbProcess(long processId, String username) {
        DbProcessDto proc = findProcess(processId);
        if (proc == null) {
            return ActionResponseDto.error("Process #" + processId + " not found");
        }
        if (proc.prStatus() != 10) {
            ActionResponseDto stopped = stopDbProcess(processId, username);
            if (!stopped.success()) {
                return stopped;
            }
        }
        ActionResponseDto rerun = rerunDbProcess(processId, username);
        return rerun.success()
                ? ActionResponseDto.ok("Restarted DB process #" + processId + " (reset to status 1)", rerun.data())
                : rerun;
    }

    private ActionResponseDto invokeAddManualProcess(Long pid, int prType, String bankDate, String user,
                                                     String reason, String branch, String runType,
                                                     String contAdhoc, String cmd) {
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.add_manual_process(?, ?, ?, ?, ?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                if (pid != null) {
                    cs.setLong(2, pid);
                } else {
                    cs.setNull(2, Types.NUMERIC);
                }
                cs.registerOutParameter(2, Types.NUMERIC);
                cs.setInt(3, prType);
                cs.setString(4, bankDate);
                cs.setString(5, user);
                cs.setString(6, reason);
                cs.setString(7, "EN");
                cs.setString(8, branch);
                cs.setString(9, runType);
                cs.setString(10, contAdhoc);
                cs.setString(11, cmd);
                cs.execute();

                String result = cs.getString(1);
                long returnedPid = cs.getLong(2);
                if ("OK".equalsIgnoreCase(result)) {
                    return ActionResponseDto.ok("ACTUALIZARI.add_manual_process (" + cmd + ") succeeded",
                            Map.of("prId", returnedPid));
                }
                return ActionResponseDto.error(result != null ? result : "Unknown PL/SQL error");
            }
        });
    }

    private DbProcessDto findProcess(long processId) {
        List<DbProcessDto> list = listProcesses(null, null, String.valueOf(processId), 10);
        return list.stream().filter(p -> p.prId() == processId).findFirst().orElse(null);
    }

    @Override
    public List<SchedulerJobDto> listSchedulerJobs() {
        String sql = """
                SELECT j.JOB_NAME, j.JOB_TYPE, j.JOB_ACTION, j.ENABLED, j.STATE,
                       j.REPEAT_INTERVAL,
                       TO_CHAR(j.LAST_START_DATE, 'YYYY-MM-DD HH24:MI:SS') AS LAST_START,
                       TO_CHAR(j.LAST_RUN_DURATION) AS LAST_DUR,
                       TO_CHAR(j.NEXT_RUN_DATE, 'YYYY-MM-DD HH24:MI:SS') AS NEXT_RUN,
                       NVL(j.RUN_COUNT, 0) AS RUN_COUNT,
                       NVL(j.FAILURE_COUNT, 0) AS FAILURE_COUNT,
                       j.COMMENTS,
                       r.SESSION_ID,
                       TO_CHAR(r.ELAPSED_TIME) AS ELAPSED_TIME
                FROM USER_SCHEDULER_JOBS j
                LEFT JOIN USER_SCHEDULER_RUNNING_JOBS r ON r.JOB_NAME = j.JOB_NAME
                ORDER BY CASE WHEN r.SESSION_ID IS NOT NULL THEN 0 ELSE 1 END, j.JOB_NAME
                """;
        return jdbc.query(sql, (rs, i) -> {
            long sid = rs.getLong("SESSION_ID");
            boolean isRunning = !rs.wasNull() || "RUNNING".equalsIgnoreCase(rs.getString("STATE"));
            return new SchedulerJobDto(
                    rs.getString("JOB_NAME"),
                    rs.getString("JOB_TYPE"),
                    rs.getString("JOB_ACTION"),
                    "TRUE".equalsIgnoreCase(rs.getString("ENABLED")),
                    rs.getString("STATE"),
                    isRunning,
                    rs.getString("REPEAT_INTERVAL"),
                    rs.getString("LAST_START"),
                    rs.getString("LAST_DUR"),
                    rs.getString("NEXT_RUN"),
                    rs.getLong("RUN_COUNT"),
                    rs.getLong("FAILURE_COUNT"),
                    rs.getString("COMMENTS"),
                    isRunning && sid > 0 ? sid : null,
                    rs.getString("ELAPSED_TIME")
            );
        });
    }

    @Override
    public List<SchedulerRunDetailDto> getSchedulerJobHistory(String jobName, int limit) {
        validateOracleIdentifier(jobName);
        int safeLimit = Math.max(1, Math.min(limit, 200));
        String sql = """
                SELECT * FROM (
                  SELECT LOG_ID, JOB_NAME, STATUS,
                         TO_CHAR(LOG_DATE, 'YYYY-MM-DD HH24:MI:SS') AS LOG_DATE,
                         TO_CHAR(ACTUAL_START_DATE, 'YYYY-MM-DD HH24:MI:SS') AS ACTUAL_START,
                         TO_CHAR(RUN_DURATION) AS RUN_DUR,
                         ERROR#, ADDITIONAL_INFO
                  FROM USER_SCHEDULER_JOB_RUN_DETAILS
                  WHERE JOB_NAME = :jobName
                  ORDER BY LOG_ID DESC
                ) WHERE ROWNUM <= :lim
                """;
        return namedJdbc.query(sql,
                new MapSqlParameterSource().addValue("jobName", jobName).addValue("lim", safeLimit),
                (rs, i) -> {
                    long err = rs.getLong("ERROR#");
                    Long errNum = rs.wasNull() ? null : err;
                    return new SchedulerRunDetailDto(
                            rs.getLong("LOG_ID"),
                            rs.getString("JOB_NAME"),
                            rs.getString("STATUS"),
                            rs.getString("LOG_DATE"),
                            rs.getString("ACTUAL_START"),
                            rs.getString("RUN_DUR"),
                            errNum,
                            rs.getString("ADDITIONAL_INFO")
                    );
                });
    }

    @Override
    public ActionResponseDto runSchedulerJob(String jobName, String username) {
        validateOracleIdentifier(jobName);
        jdbc.execute((ConnectionCallback<Void>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "BEGIN DBMS_SCHEDULER.RUN_JOB(job_name => ?, use_current_session => FALSE); END;")) {
                cs.setString(1, jobName);
                cs.execute();
            }
            return null;
        });
        return ActionResponseDto.ok("Triggered DBMS_SCHEDULER job " + jobName + " (async)");
    }

    @Override
    public ActionResponseDto stopSchedulerJob(String jobName, boolean force, String username) {
        validateOracleIdentifier(jobName);
        jdbc.execute((ConnectionCallback<Void>) conn -> {
            String plsql = force
                    ? "BEGIN DBMS_SCHEDULER.STOP_JOB(job_name => ?, force => TRUE); END;"
                    : "BEGIN DBMS_SCHEDULER.STOP_JOB(job_name => ?, force => FALSE); END;";
            try (CallableStatement cs = conn.prepareCall(plsql)) {
                cs.setString(1, jobName);
                cs.execute();
            }
            return null;
        });
        return ActionResponseDto.ok("Stop signal sent to DBMS_SCHEDULER job " + jobName + (force ? " (FORCE)" : ""));
    }

    @Override
    public ActionResponseDto restartSchedulerJob(String jobName, boolean force, String username) {
        validateOracleIdentifier(jobName);
        boolean isRunning = listSchedulerJobs().stream()
                .anyMatch(j -> j.jobName().equalsIgnoreCase(jobName) && j.running());
        if (isRunning) {
            stopSchedulerJob(jobName, force, username);
        }
        runSchedulerJob(jobName, username);
        return ActionResponseDto.ok("Restarted DBMS_SCHEDULER job " + jobName);
    }

    @Override
    public ActionResponseDto setSchedulerJobEnabled(String jobName, boolean enabled, String username) {
        validateOracleIdentifier(jobName);
        jdbc.execute((ConnectionCallback<Void>) conn -> {
            String plsql = enabled
                    ? "BEGIN DBMS_SCHEDULER.ENABLE(name => ?); END;"
                    : "BEGIN DBMS_SCHEDULER.DISABLE(name => ?); END;";
            try (CallableStatement cs = conn.prepareCall(plsql)) {
                cs.setString(1, jobName);
                cs.execute();
            }
            return null;
        });
        return ActionResponseDto.ok((enabled ? "Enabled " : "Disabled ") + "DBMS_SCHEDULER job " + jobName);
    }

    @Override
    public List<ParameterDto> listParameters(String search) {
        StringBuilder sb = new StringBuilder("""
                SELECT PR_PAR_PK, PR_ID, PR_NUME,
                       PR_VALOARE1_RO, PR_VALOARE2_RO, PR_VALOARE3_RO,
                       PR_VALOARE1_EN, PR_VALOARE2_EN, PR_VALOARE3_EN,
                       PR_CREAT_DE, TO_CHAR(PR_CREAT_LA, 'YYYY-MM-DD HH24:MI:SS') AS PR_CREAT_LA,
                       PR_VERIFICAT_DE, TO_CHAR(PR_VERIFICAT_LA, 'YYYY-MM-DD HH24:MI:SS') AS PR_VERIFICAT_LA,
                       TO_CHAR(PR_DATA_I, 'YYYY-MM-DD') AS PR_DATA_I
                FROM BV_PARAMETRII
                WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (search != null && !search.isBlank()) {
            sb.append("""
                     AND (UPPER(PR_NUME) LIKE :q
                          OR UPPER(NVL(PR_VALOARE1_EN, '')) LIKE :q
                          OR UPPER(NVL(PR_VALOARE2_EN, '')) LIKE :q
                          OR UPPER(NVL(PR_VALOARE3_EN, '')) LIKE :q
                          OR UPPER(NVL(PR_VALOARE1_RO, '')) LIKE :q)
                    """);
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY PR_NUME, PR_ID");
        return namedJdbc.query(sb.toString(), params, (rs, i) -> new ParameterDto(
                rs.getLong("PR_PAR_PK"),
                rs.getObject("PR_ID") != null ? rs.getLong("PR_ID") : null,
                rs.getString("PR_NUME"),
                rs.getString("PR_VALOARE1_RO"),
                rs.getString("PR_VALOARE2_RO"),
                rs.getString("PR_VALOARE3_RO"),
                rs.getString("PR_VALOARE1_EN"),
                rs.getString("PR_VALOARE2_EN"),
                rs.getString("PR_VALOARE3_EN"),
                rs.getString("PR_CREAT_DE"),
                rs.getString("PR_CREAT_LA"),
                rs.getString("PR_VERIFICAT_DE"),
                rs.getString("PR_VERIFICAT_LA"),
                rs.getString("PR_DATA_I")
        ));
    }

    @Override
    @Transactional
    public ActionResponseDto saveParameter(ParameterDto dto, String cmd, String username) {
        String shortUser = truncateUser(username, 10);
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.update_parametru_g(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                cs.setString(2, dto.prParPk() != null ? String.valueOf(dto.prParPk()) : null);
                cs.setString(3, dto.prNume());
                cs.setString(4, dto.prId() != null ? String.valueOf(dto.prId()) : null);
                cs.registerOutParameter(4, Types.VARCHAR);
                cs.setString(5, dto.prValoare1Ro());
                cs.setString(6, dto.prValoare1En());
                cs.setString(7, dto.prValoare2Ro());
                cs.setString(8, dto.prValoare2En());
                cs.setString(9, dto.prValoare3Ro());
                cs.setString(10, dto.prValoare3En());
                cs.setString(11, cmd);
                cs.setString(12, shortUser);
                cs.setDate(13, new Date(System.currentTimeMillis()));
                cs.setString(14, shortUser);
                cs.setString(15, "EN");
                cs.execute();

                String result = cs.getString(1);
                return "OK".equalsIgnoreCase(result)
                        ? ActionResponseDto.ok("Parameter saved (" + cmd + ")")
                        : ActionResponseDto.error(result);
            }
        });
    }

    @Override
    public List<TrnLimitParamDto> listTrnLimitParams(String search) {
        StringBuilder sb = new StringBuilder("""
                SELECT ID, ACCOUNT_CLASS, STMT_TRNNO_LIMIT, DAY_IN_MONTH, STMT_FREQ, DESCRIPTION, STATUS,
                       TO_CHAR(START_DATE, 'YYYY-MM-DD') AS START_DATE,
                       TO_CHAR(END_DATE, 'YYYY-MM-DD') AS END_DATE,
                       CREATED_BY, TO_CHAR(DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_CREATED,
                       MODIFIED_BY, TO_CHAR(DATE_MODIFIED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_MODIFIED
                FROM BV_TRN_LIMIT_PARAMS
                WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (search != null && !search.isBlank()) {
            sb.append(" AND (UPPER(ACCOUNT_CLASS) LIKE :q OR UPPER(NVL(DESCRIPTION, '')) LIKE :q)");
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY STATUS DESC, ACCOUNT_CLASS, ID DESC");
        return namedJdbc.query(sb.toString(), params, (rs, i) -> new TrnLimitParamDto(
                rs.getLong("ID"),
                rs.getString("ACCOUNT_CLASS"),
                rs.getObject("STMT_TRNNO_LIMIT") != null ? rs.getInt("STMT_TRNNO_LIMIT") : null,
                rs.getObject("DAY_IN_MONTH") != null ? rs.getInt("DAY_IN_MONTH") : null,
                rs.getString("STMT_FREQ"),
                rs.getString("DESCRIPTION"),
                rs.getObject("STATUS") != null ? rs.getInt("STATUS") : null,
                rs.getString("START_DATE"),
                rs.getString("END_DATE"),
                rs.getString("CREATED_BY"),
                rs.getString("DATE_CREATED"),
                rs.getString("MODIFIED_BY"),
                rs.getString("DATE_MODIFIED")
        ));
    }

    @Override
    @Transactional
    public ActionResponseDto saveTrnLimitParam(TrnLimitParamDto dto, String cmd, String username) {
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.update_account_class_trn_lim(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                cs.setString(2, dto.id() != null ? String.valueOf(dto.id()) : null);
                cs.registerOutParameter(2, Types.VARCHAR);
                cs.setString(3, dto.status() != null ? String.valueOf(dto.status()) : null);
                cs.registerOutParameter(3, Types.VARCHAR);
                cs.setString(4, dto.endDate());
                cs.registerOutParameter(4, Types.VARCHAR);
                cs.setString(5, dto.accountClass());
                cs.setString(6, dto.stmtTrnnoLimit() != null ? String.valueOf(dto.stmtTrnnoLimit()) : null);
                cs.setString(7, dto.stmtFreq());
                cs.setString(8, dto.dayInMonth() != null ? String.valueOf(dto.dayInMonth()) : null);
                cs.setString(9, dto.description());
                cs.setString(10, dto.startDate());
                cs.setString(11, dto.createdBy());
                cs.setString(12, dto.dateCreated());
                cs.setString(13, cmd);
                cs.setString(14, "BOVASIG_UI");
                cs.setString(15, username);
                cs.setString(16, "EN");
                cs.execute();

                String result = cs.getString(1);
                return "OK".equalsIgnoreCase(result)
                        ? ActionResponseDto.ok("Transaction limit saved (" + cmd + ")")
                        : ActionResponseDto.error(result);
            }
        });
    }

    @Override
    public List<TemplateDetailDto> listTemplateDetails(String search) {
        StringBuilder sb = new StringBuilder("""
                SELECT d.TMPLDET_ID, d.TMPLDET_TRN_CODE, d.TMPLDET_TEMPLATE_ID,
                       t.TMPL_DESCRIPTION, d.TMPLDET_STATUS,
                       TO_CHAR(d.TMPLDET_START_DATE, 'YYYY-MM-DD') AS START_DATE,
                       TO_CHAR(d.TMPLDET_END_DATE, 'YYYY-MM-DD') AS END_DATE,
                       d.TMPLDET_CREATED_BY, TO_CHAR(d.TMPLDET_DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_CREATED,
                       d.TMPLDET_UPDATED_BY, TO_CHAR(d.TMPLDET_DATE_UPDATED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_UPDATED,
                       d.LIKE_MODULE, d.NOT_LIKE_MODULE, d.TMPL_DB_CR, d.TRANSFER_TYPE
                FROM BV_TEMPLATE_DETAILS d
                LEFT JOIN BV_TEMPLATES t ON t.TMPL_ID = d.TMPLDET_TEMPLATE_ID
                WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (search != null && !search.isBlank()) {
            sb.append(" AND (UPPER(d.TMPLDET_TRN_CODE) LIKE :q OR UPPER(NVL(t.TMPL_DESCRIPTION, '')) LIKE :q)");
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY d.TMPLDET_STATUS DESC, d.TMPLDET_TRN_CODE, d.TMPLDET_ID DESC");
        return namedJdbc.query(sb.toString(), params, (rs, i) -> new TemplateDetailDto(
                rs.getLong("TMPLDET_ID"),
                rs.getString("TMPLDET_TRN_CODE"),
                rs.getObject("TMPLDET_TEMPLATE_ID") != null ? rs.getLong("TMPLDET_TEMPLATE_ID") : null,
                rs.getString("TMPL_DESCRIPTION"),
                rs.getString("TMPLDET_STATUS"),
                rs.getString("START_DATE"),
                rs.getString("END_DATE"),
                rs.getString("TMPLDET_CREATED_BY"),
                rs.getString("DATE_CREATED"),
                rs.getString("TMPLDET_UPDATED_BY"),
                rs.getString("DATE_UPDATED"),
                rs.getString("LIKE_MODULE"),
                rs.getString("NOT_LIKE_MODULE"),
                rs.getString("TMPL_DB_CR"),
                rs.getString("TRANSFER_TYPE")
        ));
    }

    @Override
    public List<String> listTemplateDescriptions() {
        return jdbc.queryForList("SELECT DISTINCT TMPL_DESCRIPTION FROM BV_TEMPLATES ORDER BY TMPL_DESCRIPTION", String.class);
    }

    @Override
    @Transactional
    public ActionResponseDto saveTemplateDetail(TemplateDetailDto dto, String cmd, String username) {
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.update_tmpl_det(?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                cs.setString(2, dto.tmpldetId() != null ? String.valueOf(dto.tmpldetId()) : null);
                cs.registerOutParameter(2, Types.VARCHAR);
                cs.setString(3, dto.tmpldetTrnCode());
                cs.setString(4, dto.templateDescription());
                cs.setString(5, cmd);
                cs.setString(6, username);
                cs.setString(7, "EN");
                cs.execute();

                String result = cs.getString(1);
                return "OK".equalsIgnoreCase(result)
                        ? ActionResponseDto.ok("Template mapping saved (" + cmd + ")")
                        : ActionResponseDto.error(result);
            }
        });
    }

    @Override
    public List<FeeAccountClassDto> listFeeAccountClasses(String search) {
        StringBuilder sb = new StringBuilder("""
                SELECT ID, ACCOUNT_CLASS, DESCRIPTION, STATUS,
                       TO_CHAR(START_DATE, 'YYYY-MM-DD') AS START_DATE,
                       TO_CHAR(END_DATE, 'YYYY-MM-DD') AS END_DATE,
                       CREATED_BY, TO_CHAR(DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_CREATED,
                       MODIFIED_BY, TO_CHAR(DATE_MODIFIED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_MODIFIED
                FROM BV_FEES_ACCOUNT_CLASSES
                WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (search != null && !search.isBlank()) {
            sb.append(" AND (UPPER(ACCOUNT_CLASS) LIKE :q OR UPPER(NVL(DESCRIPTION, '')) LIKE :q)");
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY STATUS DESC, ACCOUNT_CLASS, ID DESC");
        return namedJdbc.query(sb.toString(), params, (rs, i) -> new FeeAccountClassDto(
                rs.getLong("ID"),
                rs.getString("ACCOUNT_CLASS"),
                rs.getString("DESCRIPTION"),
                rs.getObject("STATUS") != null ? rs.getInt("STATUS") : null,
                rs.getString("START_DATE"),
                rs.getString("END_DATE"),
                rs.getString("CREATED_BY"),
                rs.getString("DATE_CREATED"),
                rs.getString("MODIFIED_BY"),
                rs.getString("DATE_MODIFIED")
        ));
    }

    @Override
    @Transactional
    public ActionResponseDto saveFeeAccountClass(FeeAccountClassDto dto, String cmd, String username) {
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.update_account_class(?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                cs.setString(2, dto.id() != null ? String.valueOf(dto.id()) : null);
                cs.registerOutParameter(2, Types.VARCHAR);
                cs.setString(3, dto.accountClass());
                cs.setString(4, dto.description());
                cs.setString(5, cmd);
                cs.setString(6, username);
                cs.setString(7, "EN");
                cs.execute();

                String result = cs.getString(1);
                return "OK".equalsIgnoreCase(result)
                        ? ActionResponseDto.ok("Fee account class saved (" + cmd + ")")
                        : ActionResponseDto.error(result);
            }
        });
    }

    @Override
    public List<ChargeExceptionDto> listChargeExceptions(String search) {
        StringBuilder sb = new StringBuilder("""
                SELECT ACCOUNT_CLASS, DESCRIPTION, AC_CLASS_TYPE,
                       CREATED_BY, TO_CHAR(DATE_CREATED, 'YYYY-MM-DD HH24:MI:SS') AS DATE_CREATED
                FROM BV_CHARGE_EXCEPTIONS
                WHERE 1 = 1
                """);
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (search != null && !search.isBlank()) {
            sb.append(" AND (UPPER(ACCOUNT_CLASS) LIKE :q OR UPPER(NVL(DESCRIPTION, '')) LIKE :q)");
            params.addValue("q", "%" + search.trim().toUpperCase() + "%");
        }
        sb.append(" ORDER BY ACCOUNT_CLASS");
        return namedJdbc.query(sb.toString(), params, (rs, i) -> new ChargeExceptionDto(
                rs.getString("ACCOUNT_CLASS"),
                rs.getString("DESCRIPTION"),
                rs.getString("AC_CLASS_TYPE"),
                rs.getString("CREATED_BY"),
                rs.getString("DATE_CREATED")
        ));
    }

    @Override
    @Transactional
    public ActionResponseDto saveChargeException(ChargeExceptionDto dto, String cmd, String username) {
        return jdbc.execute((ConnectionCallback<ActionResponseDto>) conn -> {
            try (CallableStatement cs = conn.prepareCall(
                    "{ ? = call ACTUALIZARI.update_account_class_exception(?, ?, ?, ?, ?, ?) }")) {
                cs.registerOutParameter(1, Types.VARCHAR);
                cs.setString(2, dto.accountClass());
                cs.setString(3, dto.description());
                cs.setString(4, dto.acClassType());
                cs.setString(5, cmd);
                cs.setString(6, username);
                cs.setString(7, "EN");
                cs.execute();

                String result = cs.getString(1);
                return "OK".equalsIgnoreCase(result)
                        ? ActionResponseDto.ok("Charge exception saved (" + cmd + ")")
                        : ActionResponseDto.error(result);
            }
        });
    }

    private static RunLogDto mapRunLog(ResultSet rs, int rowNum) throws SQLException {
        int lgType = rs.getInt("LG_TYPE");
        long proc = rs.getLong("LG_PROCES");
        Long procId = rs.wasNull() ? null : proc;
        return new RunLogDto(
                rs.getLong("LG_ID"),
                procId,
                lgType,
                lgType == 2 ? "ERROR" : "INFO",
                rs.getString("LG_PROGRAM"),
                rs.getString("LG_BANK_DATE"),
                rs.getString("LG_DESC"),
                rs.getString("LG_DATE_CREATED"),
                rs.getString("LG_CREATED_BY"),
                rs.getString("LG_RUN_TYPE"),
                rs.getString("LG_CONT")
        );
    }

    private static void validateOracleIdentifier(String name) {
        if (name == null || !ORACLE_IDENTIFIER.matcher(name).matches()) {
            throw new IllegalArgumentException("Invalid Oracle identifier: " + name);
        }
    }

    private static String truncateUser(String user, int maxLen) {
        if (user == null) return "UI";
        return user.length() <= maxLen ? user : user.substring(0, maxLen);
    }

    private static String formatDdMmYyyy(String isoDate) {
        if (isoDate == null || isoDate.length() != 10) return isoDate;
        String[] p = isoDate.split("-");
        return p.length == 3 ? p[2] + "/" + p[1] + "/" + p[0] : isoDate;
    }
}
