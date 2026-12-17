package com.bov.bovasig.ui.model;

public record ManualProcessRequest(
        int prType,
        String bankDate,
        String reason,
        String branch,
        String runType,
        String contAdhoc
) {}
