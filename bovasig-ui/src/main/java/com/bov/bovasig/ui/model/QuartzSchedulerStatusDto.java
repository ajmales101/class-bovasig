package com.bov.bovasig.ui.model;

import java.util.List;

public record QuartzSchedulerStatusDto(
        String schedulerName,
        boolean started,
        boolean inStandbyMode,
        boolean autoStartOnBoot,
        boolean eodMutexActive,
        String activeEodExecutionId,
        int runningQuartzJobs,
        int totalQuartzJobs,
        List<QuartzJobDto> jobs
) {}
