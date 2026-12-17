package com.bov.bovasig.ui.model;

public record ChargeExceptionDto(
        String accountClass,
        String description,
        String acClassType,
        String createdBy,
        String dateCreated
) {}
