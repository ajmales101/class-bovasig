package com.bov.bovasig.ui.model;

public record FeeAccountClassDto(
        Long id,
        String accountClass,
        String description,
        Integer status,
        String startDate,
        String endDate,
        String createdBy,
        String dateCreated,
        String modifiedBy,
        String dateModified
) {}
