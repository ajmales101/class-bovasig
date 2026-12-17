package com.bov.bovasig.ui.model;

public record ActionResponseDto(
        boolean success,
        String message,
        Object data
) {
    public static ActionResponseDto ok(String message) {
        return new ActionResponseDto(true, message, null);
    }

    public static ActionResponseDto ok(String message, Object data) {
        return new ActionResponseDto(true, message, data);
    }

    public static ActionResponseDto error(String message) {
        return new ActionResponseDto(false, message, null);
    }
}
