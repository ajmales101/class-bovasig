package com.bov.bovasig.ui.model;

public record TrnLimitParamDto(
        Long id,
        String accountClass,
        Integer stmtTrnnoLimit,
        Integer dayInMonth,
        String stmtFreq,
        String description,
        Integer status,
        String startDate,
        String endDate,
        String createdBy,
        String dateCreated,
        String modifiedBy,
        String dateModified
) {}
