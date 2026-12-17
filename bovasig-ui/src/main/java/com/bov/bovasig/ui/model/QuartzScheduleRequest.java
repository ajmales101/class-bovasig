package com.bov.bovasig.ui.model;

public record QuartzScheduleRequest(
        String cronExpression,
        String environment,
        String mode,
        Boolean highMemory,
        Boolean blockDuringEod,
        Boolean autoRunEnabled
) {}
