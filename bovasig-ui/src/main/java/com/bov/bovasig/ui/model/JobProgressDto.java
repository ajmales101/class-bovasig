package com.bov.bovasig.ui.model;

import java.util.List;

public record JobProgressDto(
        String currentPhase,
        String activeSubJob,
        String statusMessage,
        double overallPercent,
        String currentFile,
        String currentDirectory,
        String currentCategory,
        String currentTargetBatch,
        double filesPerSecond,
        Long estimatedRemainingSeconds,
        long elapsedMs,
        long totalBytesWritten,
        int totalBatchesCreated,
        boolean expectsConcatenation,
        PhaseProgressDto generation,
        PhaseProgressDto concatenation,
        List<CategoryProgressDto> categoryBreakdown,
        List<ConcatBatchDto> concatBatches,
        List<FileProgressItemDto> recentFiles,
        long updatedAtEpochMs
) {}
