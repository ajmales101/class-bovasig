package com.bov.bovasig.ui.model;

public record PhaseProgressDto(
        String status,
        int completedFiles,
        int totalFiles,
        int failedFiles,
        double percent,
        String currentFile,
        String currentDirectory,
        String startedAt,
        String endedAt,
        long durationMs,
        long bytesWritten,
        long recordsProcessed
) {}
