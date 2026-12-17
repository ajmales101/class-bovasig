package com.bov.bovasig.ui.model;

public record SchedulerRunDetailDto(
        long logId,
        String jobName,
        String status,
        String logDate,
        String actualStartDate,
        String runDuration,
        Long errorNum,
        String additionalInfo
) {}
