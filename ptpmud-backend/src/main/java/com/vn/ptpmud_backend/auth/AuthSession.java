package com.vn.ptpmud_backend.auth;

import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "auth_sessions")
public class AuthSession {
    @Id UUID id;

    @Column(name = "user_id", nullable = false)
    UUID userId;

    @Column(name = "refresh_token_hash", nullable = false, length = 64, unique = true)
    String refreshTokenHash;

    @Column(name = "created_at", nullable = false)
    Instant createdAt;

    @Column(name = "expires_at", nullable = false)
    Instant expiresAt;

    @Column(name = "revoked_at")
    Instant revokedAt;

    protected AuthSession() {}
}
