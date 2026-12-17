package com.bov.bovasig.ui.model;

public record RunLogDto(
        long lgId,
        Long lgProces,
        int lgType,
        String lgTypeLabel,
        String lgProgram,
        String lgBankDate,
        String lgDesc,
        String lgDateCreated,
        String lgCreatedBy,
        String lgRunType,
        String lgCont
) {}
