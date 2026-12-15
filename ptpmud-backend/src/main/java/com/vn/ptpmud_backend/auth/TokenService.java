package com.vn.ptpmud_backend.auth;

import com.vn.ptpmud_backend.user.User;
import com.vn.ptpmud_backend.user.UserRepository;

import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

@Service
public class TokenService {
    private final JwtEncoder jwtEncoder;
    private final JwtProperties properties;
    private final AuthSessionRepository sessions;
    private final UserRepository users;
    private final SecureRandom random = new SecureRandom();

    public TokenService(
            JwtEncoder jwtEncoder,
            JwtProperties properties,
            AuthSessionRepository sessions,
            UserRepository users) {
        this.jwtEncoder = jwtEncoder;
        this.properties = properties;
        this.sessions = sessions;
        this.users = users;
    }

    @Transactional
    public LoginResponse issue(User user) {
        AuthSession session = new AuthSession();
        session.id = UUID.randomUUID();
        session.userId = user.getId();
        session.createdAt = Instant.now();
        session.expiresAt = session.createdAt.plus(java.time.Duration.ofDays(30));
        String refresh = opaqueToken();
        session.refreshTokenHash = hash(refresh);
        sessions.saveAndFlush(session);
        return response(user, session, refresh);
    }

    @Transactional
    public LoginResponse refresh(String refreshToken) {
        AuthSession session =
                sessions.lockByHash(hash(refreshToken)).orElseThrow(this::unauthorized);
        if (session.revokedAt != null || !session.expiresAt.isAfter(Instant.now()))
            throw unauthorized();
        User user =
                users.findById(session.userId)
                        .filter(User::isActive)
                        .orElseThrow(this::unauthorized);
        String replacement = opaqueToken();
        session.refreshTokenHash = hash(replacement);
        sessions.flush();
        return response(user, session, replacement);
    }

    @Transactional
    public void logout(UUID sessionId, UUID userId) {
        sessions.revoke(sessionId, userId, Instant.now());
    }

    private LoginResponse response(User user, AuthSession session, String refresh) {
        Instant now = Instant.now();
        JwtClaimsSet claims =
                JwtClaimsSet.builder()
                        .issuer(properties.issuer())
                        .audience(List.of(properties.audience()))
                        .subject(user.getId().toString())
                        .id(UUID.randomUUID().toString())
                        .claim("sid", session.id.toString())
                        .issuedAt(now)
                        .expiresAt(now.plus(properties.accessTokenTtl()))
                        .build();
        String token =
                jwtEncoder
                        .encode(
                                JwtEncoderParameters.from(
                                        JwsHeader.with(MacAlgorithm.HS256).build(), claims))
                        .getTokenValue();
        return new LoginResponse(
                token,
                "Bearer",
                properties.accessTokenTtl().toSeconds(),
                UserResponse.from(user),
                refresh,
                Math.max(0, java.time.Duration.between(now, session.expiresAt).toSeconds()));
    }

    private String opaqueToken() {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private String hash(String token) {
        try {
            return HexFormat.of()
                    .formatHex(
                            MessageDigest.getInstance("SHA-256")
                                    .digest(token.getBytes(StandardCharsets.UTF_8)));
        } catch (java.security.NoSuchAlgorithmException exception) {
            throw new IllegalStateException(exception);
        }
    }

    private ResponseStatusException unauthorized() {
        return new ResponseStatusException(
                HttpStatus.UNAUTHORIZED, "Refresh token is invalid, expired, or revoked.");
    }
}
