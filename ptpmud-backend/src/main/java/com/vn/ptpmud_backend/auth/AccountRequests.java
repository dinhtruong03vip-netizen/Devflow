package com.vn.ptpmud_backend.auth;

import jakarta.validation.constraints.*;

public final class AccountRequests {
    private AccountRequests() {}

    public record Refresh(@NotBlank @Size(min = 43, max = 128) String refreshToken) {
        @Override
        public String toString() {
            return "Refresh[token redacted]";
        }
    }

    public record Profile(@NotBlank @Size(max = 100) String displayName) {}

    public record Password(
            @NotBlank @Size(max = 72) String currentPassword,
            @NotBlank @Size(min = 8, max = 72) String newPassword) {
        @Override
        public String toString() {
            return "Password[credentials redacted]";
        }
    }
}
