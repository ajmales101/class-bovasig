package com.bov.bovasig.ui.service;

import com.bov.bovasig.ui.config.BovasigProperties;
import com.bov.bovasig.ui.model.*;
import jakarta.annotation.PostConstruct;
import org.quartz.*;
import org.quartz.impl.matchers.GroupMatcher;
import org.springframework.stereotype.Service;

import java.text.ParseException;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.regex.Pattern;

@Service
public class QuartzJobService {

    public static final String GROUP = "BOVASIG_CRON";
    private static final Pattern JOB_NAME_PATTERN = Pattern.compile("^[A-Za-z0-9_-]{3,64}$");
    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")
            .withZone(ZoneId.systemDefault());

    private final Scheduler scheduler;
    private final BovasigProperties props;
    private final JobCatalogService catalogService;
    private final JavaJobManagerService jobManager;
    private final QuartzRuntimeRegistry runtimeRegistry;

    public QuartzJobService(Scheduler scheduler,
                            BovasigProperties props,
                            JobCatalogService catalogService,
                            JavaJobManagerService jobManager,
                            QuartzRuntimeRegistry runtimeRegistry) {
        this.scheduler = scheduler;
        this.props = props;
        this.catalogService = catalogService;
        this.jobManager = jobManager;
        this.runtimeRegistry = runtimeRegistry;
    }

    @PostConstruct
    public void registerDefaultCronJobs() throws SchedulerException {
        boolean autoStart = props.getQuartz().isAutoStartSchedules();
        List<BovasigProperties.QuartzJobDefinition> configured = props.getQuartz().getJobs();

        if (configured != null && !configured.isEmpty()) {
            for (BovasigProperties.QuartzJobDefinition def : configured) {
                String env = (def.getEnvironment() != null && !def.getEnvironment().isBlank())
                        ? def.getEnvironment().trim().toUpperCase()
                        : props.getEnvironment();
                boolean startPaused = !(autoStart && def.isEnabled());
                registerIfAbsent(
                        def.getName().trim().toUpperCase(),
                        def.getJobKey(),
                        def.getCron(),
                        env,
                        emptyToNull(def.getMode()),
                        def.isHighMemory(),
                        def.isBlockDuringEod(),
                        def.getReplacesCronScript(),
                        startPaused
                );
            }
            return;
        }

        // Fallback defaults if bovasig.quartz.jobs is omitted
        boolean startPaused = !autoStart;
        String env = props.getEnvironment();
        registerIfAbsent("EOD_PROCESS_HANDLER_JOB", "eod-handler", "0 */2 * * * ?",
                env, null, false, false, "scripts/EOD_Cron.sh", startPaused);
        registerIfAbsent("ADHOC_CASA_XMLBOV_JOB", "xml-bov", "0 * * * * ?",
                env, "adhoc", false, true, "scripts/XmlBov_Adhoc_Cron.sh (XmlBOV)", startPaused);
        registerIfAbsent("ADHOC_FEE_REPORTS_JOB", "fee-reports", "0 * * * * ?",
                env, "adhoc", false, true, "scripts/XmlBov_Adhoc_Cron.sh (FEE_REPORTS)", startPaused);
        registerIfAbsent("ADHOC_LOAN_STATEMENTS_JOB", "loan-statements", "0 * * * * ?",
                env, "adhoc", false, true, "scripts/XmlBov_Adhoc_Cron.sh (LoanStatements)", startPaused);
    }

    private void registerIfAbsent(String jobName, String jobKey, String cron,
                                  String env, String mode, boolean highMemory,
                                  boolean blockDuringEod, String replacesScript,
                                  boolean startPaused) throws SchedulerException {
        JobKey qKey = JobKey.jobKey(jobName, GROUP);
        if (scheduler.checkExists(qKey)) {
            return;
        }
        JobDetail detail = buildJobDetail(qKey, jobKey, env, mode, highMemory, blockDuringEod, replacesScript);
        CronTrigger trigger = buildCronTrigger(jobName, cron);
        scheduler.scheduleJob(detail, trigger);
        if (startPaused) {
            scheduler.pauseJob(qKey);
        }
    }

    private JobDetail buildJobDetail(JobKey qKey, String jobKey, String env, String mode,
                                     boolean highMemory, boolean blockDuringEod, String replacesScript) {
        JobDataMap data = new JobDataMap();
        data.put("jobKey", jobKey);
        data.put("environment", env);
        data.put("mode", mode != null ? mode : "");
        data.put("highMemory", highMemory);
        data.put("blockDuringEod", blockDuringEod);
        data.put("replacesCronScript", replacesScript != null ? replacesScript : "Custom UI schedule");
        return JobBuilder.newJob(BovasigQuartzJob.class)
                .withIdentity(qKey)
                .usingJobData(data)
                .storeDurably()
                .build();
    }

    private CronTrigger buildCronTrigger(String jobName, String cronExpression) {
        return TriggerBuilder.newTrigger()
                .withIdentity(jobName + "_TRIGGER", GROUP)
                .withSchedule(CronScheduleBuilder.cronSchedule(cronExpression)
                        .withMisfireHandlingInstructionDoNothing())
                .build();
    }

    public QuartzSchedulerStatusDto getSchedulerStatus() throws SchedulerException {
        Set<JobKey> keys = scheduler.getJobKeys(GroupMatcher.jobGroupEquals(GROUP));
        Set<String> runningJobNames = new HashSet<>();
        for (JobExecutionContext ctx : scheduler.getCurrentlyExecutingJobs()) {
            runningJobNames.add(ctx.getJobDetail().getKey().getName());
        }

        List<QuartzJobDto> jobs = new ArrayList<>();
        for (JobKey key : keys) {
            JobDetail detail = scheduler.getJobDetail(key);
            if (detail == null) continue;
            JobDataMap data = detail.getJobDataMap();
            String catalogKey = data.getString("jobKey");
            JavaJobCatalogItemDto catalogItem = catalogService.findByKey(catalogKey).orElse(null);

            TriggerKey tKey = TriggerKey.triggerKey(key.getName() + "_TRIGGER", GROUP);
            Trigger trigger = scheduler.getTrigger(tKey);
            Trigger.TriggerState tState = trigger != null
                    ? scheduler.getTriggerState(tKey)
                    : Trigger.TriggerState.NONE;

            String cronExpr = (trigger instanceof CronTrigger ct) ? ct.getCronExpression() : "";
            String prevFire = (trigger != null && trigger.getPreviousFireTime() != null)
                    ? TS.format(trigger.getPreviousFireTime().toInstant()) : null;
            String nextFire = (trigger != null && trigger.getNextFireTime() != null && tState != Trigger.TriggerState.PAUSED)
                    ? TS.format(trigger.getNextFireTime().toInstant()) : null;

            QuartzRuntimeRegistry.JobRuntimeState rt = runtimeRegistry.stateOf(key.getName());
            boolean isRunning = runningJobNames.contains(key.getName()) || rt.activeExecutionId != null;
            Long activePid = null;
            JobProgressDto activeProgress = null;
            if (rt.activeExecutionId != null) {
                activePid = jobManager.getJob(rt.activeExecutionId).map(JavaJobExecutionDto::pid).orElse(null);
                activeProgress = jobManager.getJobProgressSummary(rt.activeExecutionId).orElse(null);
            }

            jobs.add(new QuartzJobDto(
                    key.getName(),
                    key.getGroup(),
                    catalogItem != null ? catalogItem.displayName() : catalogKey,
                    catalogKey,
                    catalogItem != null ? catalogItem.mainClass() : catalogKey,
                    data.getString("environment"),
                    emptyToNull(data.getString("mode")),
                    data.getBooleanValue("highMemory"),
                    data.getBooleanValue("blockDuringEod"),
                    data.getString("replacesCronScript"),
                    cronExpr,
                    tState.name(),
                    isRunning,
                    rt.activeExecutionId,
                    activePid,
                    prevFire,
                    nextFire,
                    rt.lastStatus,
                    rt.lastMessage,
                    rt.lastRunAt,
                    rt.runCount.get(),
                    rt.skipCount.get(),
                    rt.failureCount.get(),
                    activeProgress
            ));
        }

        jobs.sort(Comparator.comparing((QuartzJobDto j) -> !j.jobName().startsWith("EOD_"))
                .thenComparing(QuartzJobDto::jobName));

        int runningCount = (int) jobs.stream().filter(QuartzJobDto::running).count();
        return new QuartzSchedulerStatusDto(
                scheduler.getSchedulerName(),
                scheduler.isStarted(),
                scheduler.isInStandbyMode(),
                props.getQuartz().isAutoStartSchedules(),
                jobManager.isEodRunning(),
                jobManager.getActiveEodExecutionId(),
                runningCount,
                jobs.size(),
                jobs
        );
    }

    public ActionResponseDto triggerJobNow(String jobName, String username) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        if (isCurrentlyRunning(jobName)) {
            return ActionResponseDto.error("Job " + jobName + " is already running (@DisallowConcurrentExecution)");
        }
        JobDataMap override = new JobDataMap();
        override.put("triggeredBy", username + " (manual)");
        scheduler.triggerJob(key, override);
        return ActionResponseDto.ok("Triggered Quartz job " + jobName);
    }

    public ActionResponseDto stopRunningJob(String jobName, boolean force, String username) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        QuartzRuntimeRegistry.JobRuntimeState rt = runtimeRegistry.stateOf(jobName);
        String execId = rt.activeExecutionId;
        if (execId != null) {
            jobManager.stopManagedJob(execId, force, true, username);
        }
        scheduler.interrupt(key);
        return ActionResponseDto.ok("Stop signal sent to Quartz job " + jobName + (force ? " (FORCE)" : ""));
    }

    public ActionResponseDto restartJob(String jobName, boolean force, String username) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        if (isCurrentlyRunning(jobName)) {
            stopRunningJob(jobName, force, username);
            long deadline = System.currentTimeMillis() + 6000;
            while (isCurrentlyRunning(jobName) && System.currentTimeMillis() < deadline) {
                try {
                    Thread.sleep(200);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                    break;
                }
            }
            if (isCurrentlyRunning(jobName) && !force) {
                stopRunningJob(jobName, true, username);
                try {
                    Thread.sleep(500);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                }
            }
        }
        JobDataMap override = new JobDataMap();
        override.put("triggeredBy", username + " (restart)");
        scheduler.triggerJob(key, override);
        return ActionResponseDto.ok("Restarted Quartz job " + jobName);
    }

    public ActionResponseDto pauseJob(String jobName) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        scheduler.pauseJob(key);
        return ActionResponseDto.ok("Paused schedule for " + jobName);
    }

    public ActionResponseDto resumeJob(String jobName) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        scheduler.resumeJob(key);
        return ActionResponseDto.ok("Enabled automatic schedule for " + jobName);
    }

    public ActionResponseDto resumeAllJobs() throws SchedulerException {
        if (scheduler.isInStandbyMode()) {
            scheduler.start();
        }
        scheduler.resumeJobs(GroupMatcher.jobGroupEquals(GROUP));
        return ActionResponseDto.ok("Enabled automatic Quartz execution for all scheduled jobs");
    }

    public ActionResponseDto pauseAllJobs() throws SchedulerException {
        scheduler.pauseJobs(GroupMatcher.jobGroupEquals(GROUP));
        return ActionResponseDto.ok("Paused automatic Quartz execution for all scheduled jobs");
    }

    public ActionResponseDto rescheduleJob(String jobName, QuartzScheduleRequest req) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        JobDetail existing = scheduler.getJobDetail(key);
        if (existing == null) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        if (req.cronExpression() == null || !CronExpression.isValidExpression(req.cronExpression().trim())) {
            return ActionResponseDto.error("Invalid Quartz cron expression: " + req.cronExpression());
        }

        TriggerKey tKey = TriggerKey.triggerKey(jobName + "_TRIGGER", GROUP);
        boolean wasPaused = scheduler.getTriggerState(tKey) == Trigger.TriggerState.PAUSED;

        JobDataMap data = existing.getJobDataMap();
        if (req.environment() != null && !req.environment().isBlank()) {
            data.put("environment", req.environment().trim().toUpperCase());
        }
        if (req.mode() != null) {
            data.put("mode", req.mode());
        }
        if (req.highMemory() != null) {
            data.put("highMemory", req.highMemory());
        }
        if (req.blockDuringEod() != null) {
            data.put("blockDuringEod", req.blockDuringEod());
        }

        JobDetail updated = existing.getJobBuilder().usingJobData(data).build();
        scheduler.addJob(updated, true);

        CronTrigger newTrigger = buildCronTrigger(jobName, req.cronExpression().trim());
        scheduler.rescheduleJob(tKey, newTrigger);
        boolean shouldPause = req.autoRunEnabled() != null ? !req.autoRunEnabled() : wasPaused;
        if (shouldPause) {
            scheduler.pauseTrigger(tKey);
        }
        return ActionResponseDto.ok("Updated schedule for " + jobName + " (" + req.cronExpression().trim()
                + ", auto-run " + (shouldPause ? "PAUSED" : "ON") + ")");
    }

    public ActionResponseDto createCustomJob(CreateQuartzJobRequest req) throws SchedulerException {
        if (req.jobName() == null || !JOB_NAME_PATTERN.matcher(req.jobName().trim()).matches()) {
            return ActionResponseDto.error("Job name must be 3-64 chars (letters, digits, _ or -)");
        }
        if (req.cronExpression() == null || !CronExpression.isValidExpression(req.cronExpression().trim())) {
            return ActionResponseDto.error("Invalid Quartz cron expression: " + req.cronExpression());
        }
        JavaJobCatalogItemDto item = catalogService.findByKey(req.jobKey())
                .orElseThrow(() -> new IllegalArgumentException("Unknown catalog jobKey: " + req.jobKey()));
        String name = req.jobName().trim().toUpperCase();
        JobKey qKey = JobKey.jobKey(name, GROUP);
        if (scheduler.checkExists(qKey)) {
            return ActionResponseDto.error("Quartz job already exists: " + name);
        }

        String env = (req.environment() != null && !req.environment().isBlank())
                ? req.environment().trim().toUpperCase()
                : props.getEnvironment();
        String mode = item.supportsMode()
                ? (req.mode() != null && !req.mode().isBlank() ? req.mode() : item.availableModes().get(0))
                : null;

        registerIfAbsent(name, item.key(), req.cronExpression().trim(), env, mode,
                req.highMemory() || item.highMemoryDefault(), req.blockDuringEod(),
                "Custom UI schedule", req.startPaused());
        return ActionResponseDto.ok("Created Quartz scheduled job " + name);
    }

    public ActionResponseDto deleteJob(String jobName) throws SchedulerException {
        JobKey key = JobKey.jobKey(jobName, GROUP);
        if (!scheduler.checkExists(key)) {
            return ActionResponseDto.error("Quartz job not found: " + jobName);
        }
        if (isCurrentlyRunning(jobName)) {
            return ActionResponseDto.error("Stop job " + jobName + " before deleting it");
        }
        scheduler.deleteJob(key);
        return ActionResponseDto.ok("Deleted Quartz job " + jobName);
    }

    public ActionResponseDto setSchedulerStandby(boolean standby) throws SchedulerException {
        if (standby) {
            scheduler.standby();
            return ActionResponseDto.ok("Quartz scheduler placed in STANDBY mode (all cron triggers suspended)");
        } else {
            scheduler.start();
            return ActionResponseDto.ok("Quartz scheduler STARTED (active cron triggers resumed)");
        }
    }

    public Map<String, Object> validateCron(String expr) {
        if (expr == null || expr.isBlank()) {
            return Map.of("valid", false, "error", "Cron expression is empty", "nextFireTimes", List.of());
        }
        try {
            CronExpression ce = new CronExpression(expr.trim());
            List<String> next = new ArrayList<>();
            Date cursor = new Date();
            for (int i = 0; i < 5; i++) {
                cursor = ce.getNextValidTimeAfter(cursor);
                if (cursor == null) break;
                next.add(TS.format(cursor.toInstant()));
            }
            return Map.of("valid", true, "nextFireTimes", next);
        } catch (ParseException e) {
            return Map.of("valid", false, "error", e.getMessage(), "nextFireTimes", List.of());
        }
    }

    private boolean isCurrentlyRunning(String jobName) throws SchedulerException {
        if (runtimeRegistry.stateOf(jobName).activeExecutionId != null) {
            return true;
        }
        for (JobExecutionContext ctx : scheduler.getCurrentlyExecutingJobs()) {
            if (ctx.getJobDetail().getKey().getName().equals(jobName)) {
                return true;
            }
        }
        return false;
    }

    private static String emptyToNull(String s) {
        return (s == null || s.isBlank()) ? null : s;
    }
}
