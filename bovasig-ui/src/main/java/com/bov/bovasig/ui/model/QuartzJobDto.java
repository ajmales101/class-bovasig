package com.bov.bovasig.ui.model;

public record QuartzJobDto(
        String jobName,
        String jobGroup,
        String displayName,
        String jobKey,
        String mainClass,
        String environment,
        String mode,
        boolean highMemory,
        boolean blockDuringEod,
        String replacesCronScript,
        String cronExpression,
        String triggerState,
        boolean running,
        String activeExecutionId,
        Long activePid,
        String previousFireTime,
        String nextFireTime,
        String lastStatus,
        String lastMessage,
        String lastRunAt,
        long runCount,
        long skipCount,
        long failureCount,
        JobProgressDto activeProgress
) {}
