package com.bov.bovasig.ui.model;

public record StartJavaJobRequest(
        String jobKey,
        String environment,
        String mode,
        Long processId,
        boolean highMemory,
        boolean createManualDbProcess,
        String bankDate,
        String branch,
        String adhocAccount,
        String reason
) {}
