package com.bov.bovasig.ui.model;

public record CreateQuartzJobRequest(
        String jobName,
        String jobKey,
        String cronExpression,
        String environment,
        String mode,
        boolean highMemory,
        boolean blockDuringEod,
        boolean startPaused
) {}
