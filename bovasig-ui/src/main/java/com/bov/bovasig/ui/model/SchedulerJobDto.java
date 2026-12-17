package com.bov.bovasig.ui.model;

public record SchedulerJobDto(
        String jobName,
        String jobType,
        String jobAction,
        boolean enabled,
        String state,
        boolean running,
        String repeatInterval,
        String lastStartDate,
        String lastRunDuration,
        String nextRunDate,
        long runCount,
        long failureCount,
        String comments,
        Long runningSessionId,
        String runningElapsedTime
) {}
