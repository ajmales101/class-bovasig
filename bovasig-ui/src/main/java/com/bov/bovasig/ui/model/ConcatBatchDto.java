package com.bov.bovasig.ui.model;

import java.util.List;

public record ConcatBatchDto(
        String batchFileName,
        String directory,
        String category,
        String prefix,
        String status,
        int processedInBatch,
        int expectedInBatch,
        double percent,
        long bytes,
        String startedAt,
        String completedAt,
        long durationMs,
        List<String> recentSourceFiles
) {}
