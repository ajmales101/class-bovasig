package com.bov.bovasig.ui.model;

import java.util.List;

public record AuthUserDto(
        boolean authenticated,
        String username,
        String displayName,
        List<String> roles,
        String activeProfile,
        String environment
) {}
