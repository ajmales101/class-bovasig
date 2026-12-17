package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.config.BovasigProperties;
import com.bov.bovasig.ui.model.ActionResponseDto;
import com.bov.bovasig.ui.model.AuthUserDto;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.env.Environment;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.context.SecurityContextRepository;
import org.springframework.web.bind.annotation.*;

import java.util.Arrays;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthenticationManager authManager;
    private final SecurityContextRepository contextRepository;
    private final BovasigProperties props;
    private final Environment springEnv;

    public AuthController(AuthenticationManager authManager,
                          SecurityContextRepository contextRepository,
                          BovasigProperties props,
                          Environment springEnv) {
        this.authManager = authManager;
        this.contextRepository = contextRepository;
        this.props = props;
        this.springEnv = springEnv;
    }

    @GetMapping("/me")
    public AuthUserDto me(Authentication auth) {
        String profile = springEnv.getActiveProfiles().length > 0
                ? String.join(",", springEnv.getActiveProfiles())
                : "mock";
        if (auth == null || !auth.isAuthenticated() || "anonymousUser".equals(auth.getPrincipal())) {
            return new AuthUserDto(false, null, null, List.of(), profile, props.getEnvironment());
        }
        List<String> roles = auth.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .map(r -> r.startsWith("ROLE_") ? r.substring(5) : r)
                .toList();
        String displayName = props.getUsers().stream()
                .filter(u -> u.getUsername().equals(auth.getName()))
                .map(BovasigProperties.UserAccount::getDisplayName)
                .findFirst()
                .orElse(auth.getName());
        return new AuthUserDto(true, auth.getName(), displayName, roles, profile, props.getEnvironment());
    }

    @PostMapping("/login")
    public ResponseEntity<AuthUserDto> login(@RequestBody Map<String, String> body,
                                             HttpServletRequest request,
                                             HttpServletResponse response) {
        String username = body.getOrDefault("username", "").trim();
        String password = body.getOrDefault("password", "");
        Authentication auth = authManager.authenticate(
                new UsernamePasswordAuthenticationToken(username, password));
        SecurityContext context = SecurityContextHolder.createEmptyContext();
        context.setAuthentication(auth);
        SecurityContextHolder.setContext(context);
        contextRepository.saveContext(context, request, response);
        return ResponseEntity.ok(me(auth));
    }

    @PostMapping("/logout")
    public ActionResponseDto logout(HttpServletRequest request) {
        if (request.getSession(false) != null) {
            request.getSession(false).invalidate();
        }
        SecurityContextHolder.clearContext();
        return ActionResponseDto.ok("Signed out");
    }
}
