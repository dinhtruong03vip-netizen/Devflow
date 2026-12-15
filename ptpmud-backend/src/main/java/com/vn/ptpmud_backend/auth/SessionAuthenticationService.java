package com.vn.ptpmud_backend.auth;

import com.vn.ptpmud_backend.user.UserRepository;

import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class SessionAuthenticationService {
    final AuthSessionRepository sessions;
    final UserRepository users;

    SessionAuthenticationService(AuthSessionRepository sessions, UserRepository users) {
        this.sessions = sessions;
        this.users = users;
    }

    @Transactional(readOnly = true)
    public boolean active(Jwt jwt) {
        try {
            UUID userId = UUID.fromString(jwt.getSubject()),
                    sessionId = UUID.fromString(jwt.getClaimAsString("sid"));
            return jwt.getExpiresAt() != null
                    && jwt.getExpiresAt().isAfter(Instant.now())
                    && users.existsByIdAndActiveTrue(userId)
                    && sessions.existsByIdAndUserIdAndRevokedAtIsNullAndExpiresAtAfter(
                            sessionId, userId, Instant.now());
        } catch (IllegalArgumentException | NullPointerException exception) {
            return false;
        }
    }
}
