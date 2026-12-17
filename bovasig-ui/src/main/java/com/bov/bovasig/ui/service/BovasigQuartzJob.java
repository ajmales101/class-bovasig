package com.bov.bovasig.ui.service;

import com.bov.bovasig.ui.model.ActionResponseDto;
import com.bov.bovasig.ui.model.JavaJobExecutionDto;
import com.bov.bovasig.ui.model.StartJavaJobRequest;
import org.quartz.DisallowConcurrentExecution;
import org.quartz.InterruptableJob;
import org.quartz.JobDataMap;
import org.quartz.JobExecutionContext;
import org.quartz.JobExecutionException;
import org.springframework.beans.factory.annotation.Autowired;

/**
 * Quartz job replacing Linux crontab scripts (EOD_Cron.sh & XmlBov_Adhoc_Cron.sh).
 * Disallows concurrent overlapping runs of the same job and enforces EOD/Adhoc mutual exclusion.
 */
@DisallowConcurrentExecution
public class BovasigQuartzJob implements InterruptableJob {

    @Autowired
    private JavaJobManagerService jobManager;

    @Autowired
    private QuartzRuntimeRegistry runtimeRegistry;

    private volatile String activeExecutionId;
    private volatile boolean interrupted = false;

    @Override
    public void execute(JobExecutionContext context) throws JobExecutionException {
        String jobName = context.getJobDetail().getKey().getName();
        JobDataMap map = context.getMergedJobDataMap();
        String jobKey = map.getString("jobKey");
        String environment = map.getString("environment");
        String mode = map.getString("mode");
        boolean highMemory = map.getBooleanValue("highMemory");
        boolean blockDuringEod = map.getBooleanValue("blockDuringEod");
        String triggeredBy = map.containsKey("triggeredBy")
                ? map.getString("triggeredBy")
                : "quartz-cron";

        if (blockDuringEod && jobManager.isEodRunning()) {
            runtimeRegistry.markSkipped(jobName,
                    "Skipped automatically: EOD_PROCESS_HANDLER is currently running (EOD/Adhoc mutex)");
            return;
        }

        StartJavaJobRequest req = new StartJavaJobRequest(
                jobKey, environment, mode, null, highMemory, false,
                null, null, null, null
        );
        ActionResponseDto startRes = jobManager.startJob(req, triggeredBy);
        if (!startRes.success() || !(startRes.data() instanceof JavaJobExecutionDto started)) {
            runtimeRegistry.markFinished(jobName, "FAILED", startRes.message());
            return;
        }

        this.activeExecutionId = started.executionId();
        runtimeRegistry.markStarted(jobName, started.executionId(),
                "Spawned " + started.mainClass() + " (exec " + started.executionId() + ")");

        try {
            JavaJobExecutionDto finished = jobManager.awaitCompletion(started.executionId());
            if (finished != null) {
                runtimeRegistry.markFinished(jobName, finished.status(),
                        "Exited with status " + finished.status()
                                + (finished.exitCode() != null ? " (code " + finished.exitCode() + ")" : ""));
            } else {
                runtimeRegistry.markFinished(jobName, "COMPLETED", "Completed");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            if (!interrupted && activeExecutionId != null) {
                jobManager.stopManagedJob(activeExecutionId, false, false, "quartz-interrupt");
            }
            runtimeRegistry.markFinished(jobName, "STOPPED", "Interrupted by operator");
        } finally {
            this.activeExecutionId = null;
        }
    }

    @Override
    public void interrupt() {
        interrupted = true;
        String execId = this.activeExecutionId;
        if (execId != null && jobManager != null) {
            jobManager.stopManagedJob(execId, false, false, "quartz-interrupt");
        }
    }
}
