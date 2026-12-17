package com.bov.bovasig.ui.model;

import java.util.List;

public record JavaJobCatalogItemDto(
        String key,
        String displayName,
        String mainClass,
        Integer prType,
        String category,
        String description,
        boolean supportsMode,
        List<String> availableModes,
        boolean supportsProcessId,
        boolean highMemoryDefault,
        String notes
) {}
