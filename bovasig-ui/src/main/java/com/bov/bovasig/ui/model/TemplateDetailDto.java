package com.bov.bovasig.ui.model;

public record TemplateDetailDto(
        Long tmpldetId,
        String tmpldetTrnCode,
        Long tmpldetTemplateId,
        String templateDescription,
        String tmpldetStatus,
        String tmpldetStartDate,
        String tmpldetEndDate,
        String tmpldetCreatedBy,
        String tmpldetDateCreated,
        String tmpldetUpdatedBy,
        String tmpldetDateUpdated,
        String likeModule,
        String notLikeModule,
        String tmplDbCr,
        String transferType
) {}
