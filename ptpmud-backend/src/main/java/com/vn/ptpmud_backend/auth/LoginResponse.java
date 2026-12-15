package com.vn.ptpmud_backend.auth;

public record LoginResponse(
        String accessToken,
        String tokenType,
        long expiresIn,
        UserResponse user,
        String refreshToken,
        long refreshExpiresIn) {
    @Override
    public String toString() {
        return "LoginResponse[token redacted]";
    }
}
