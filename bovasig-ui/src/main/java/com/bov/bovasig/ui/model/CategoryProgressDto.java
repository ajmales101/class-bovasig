package com.bov.bovasig.ui.model;

public record CategoryProgressDto(
        String category,
        String status,
        int completedFiles,
        int totalFiles,
        double percent,
        int batchesCompleted,
        int totalBatches
) {}
