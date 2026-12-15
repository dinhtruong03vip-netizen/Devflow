package com.vn.ptpmud_backend.auth;

import jakarta.validation.constraints.NotBlank;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

import java.time.Duration;

@Validated
@ConfigurationProperties(prefix = "security.jwt")
public record JwtProperties(
        @NotBlank String secret,
        @NotBlank String issuer,
        @NotBlank String audience,
        Duration accessTokenTtl) {
    public JwtProperties {
        if (accessTokenTtl == null || accessTokenTtl.toSeconds() < 1) {
            throw new IllegalArgumentException("JWT access token TTL must be at least one second.");
        }
    }

    @Override
    public String toString() {
        return "JwtProperties[signing key redacted]";
    }
}
