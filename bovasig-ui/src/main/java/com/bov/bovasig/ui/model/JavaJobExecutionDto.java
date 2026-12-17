package com.bov.bovasig.ui.model;

import java.util.List;

public record JavaJobExecutionDto(
        String executionId,
        String jobKey,
        String displayName,
        String mainClass,
        String environment,
        String mode,
        Long processId,
        List<String> command,
        Long pid,
        String status,
        Integer exitCode,
        String startedAt,
        String endedAt,
        String triggeredBy,
        boolean highMemory,
        boolean externalProcess,
        int logLineCount,
        JobProgressDto progress
) {}
