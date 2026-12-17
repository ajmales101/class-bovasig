package com.bov.bovasig.ui.model;

public record FileProgressItemDto(
        long sequence,
        String phase,
        String fileName,
        String directory,
        String category,
        String accountNumber,
        String targetBatch,
        String status,
        Integer records,
        Long bytes,
        String startedAt,
        String completedAt,
        Long durationMs,
        String error
) {}
