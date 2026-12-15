package com.vn.ptpmud_backend.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.nimbusds.jose.jwk.source.ImmutableSecret;
import com.vn.ptpmud_backend.user.User;
import com.vn.ptpmud_backend.user.UserRepository;

import jakarta.persistence.EntityManager;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import javax.crypto.spec.SecretKeySpec;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class LoginTests {
    @Autowired private MockMvc mockMvc;
    @Autowired private UserRepository userRepository;
    @Autowired private PasswordEncoder passwordEncoder;
    @Autowired private JwtDecoder jwtDecoder;
    @Autowired private JwtEncoder jwtEncoder;
    @Autowired private JwtProperties properties;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private EntityManager entityManager;

    private UUID userId;

    @BeforeEach
    void createUser() {
        User user =
                new User("login@example.com", "Login User", passwordEncoder.encode("Learning123!"));
        userRepository.saveAndFlush(user);
        userId = user.getId();
        entityManager.clear();
    }

    @Test
    void logsInAndUsesIssuedTokenToReadCurrentUser() throws Exception {
        String token = login();
        Jwt jwt = jwtDecoder.decode(token);
        assertThat(jwt.getSubject()).isEqualTo(userId.toString());
        assertThat(jwt.getIssuer().toString()).isEqualTo(properties.issuer());
        assertThat(jwt.getAudience()).contains(properties.audience());
        assertThat(Duration.between(jwt.getIssuedAt(), jwt.getExpiresAt()))
                .isEqualTo(properties.accessTokenTtl());

        mockMvc.perform(get("/api/v1/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(userId.toString()))
                .andExpect(jsonPath("$.email").value("login@example.com"))
                .andExpect(jsonPath("$.passwordHash").doesNotExist());
    }

    @Test
    void wrongPasswordAndUnknownEmailReturnSameError() throws Exception {
        String wrongPassword =
                mockMvc.perform(
                                post("/api/v1/auth/login")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(
                                                "{\"email\":\"login@example.com\",\"password\":\"WrongPassword!\"}"))
                        .andExpect(status().isUnauthorized())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        String unknownEmail =
                mockMvc.perform(
                                post("/api/v1/auth/login")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(
                                                "{\"email\":\"unknown@example.com\",\"password\":\"WrongPassword!\"}"))
                        .andExpect(status().isUnauthorized())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        assertThat(unknownEmail).isEqualTo(wrongPassword);
        assertThat(wrongPassword).doesNotContain("WrongPassword!");
    }

    @Test
    void rejectsLoginForInactiveUser() throws Exception {
        jdbcTemplate.update("UPDATE users SET active = FALSE WHERE id = ?", userId);
        entityManager.clear();
        mockMvc.perform(
                        post("/api/v1/auth/login")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        "{\"email\":\"login@example.com\",\"password\":\"Learning123!\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsCurrentUserWhenAccountWasDisabledAfterLogin() throws Exception {
        String token = login();
        jdbcTemplate.update("UPDATE users SET active = FALSE WHERE id = ?", userId);
        entityManager.clear();
        mockMvc.perform(get("/api/v1/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsCurrentUserWhenAccountWasDeletedAfterLogin() throws Exception {
        String token = login();
        jdbcTemplate.update("DELETE FROM users WHERE id = ?", userId);
        entityManager.clear();
        mockMvc.perform(get("/api/v1/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void requiresBearerTokenAndDoesNotAcceptBasicAuthentication() throws Exception {
        mockMvc.perform(get("/api/v1/auth/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, containsString("Bearer")));
        String basic =
                java.util.Base64.getEncoder()
                        .encodeToString(
                                "login@example.com:Learning123!"
                                        .getBytes(java.nio.charset.StandardCharsets.UTF_8));
        mockMvc.perform(get("/api/v1/auth/me").header(HttpHeaders.AUTHORIZATION, "Basic " + basic))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void validatesLoginRequest() throws Exception {
        mockMvc.perform(
                        post("/api/v1/auth/login")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors.email").exists())
                .andExpect(jsonPath("$.errors.password").exists());
    }

    @Test
    void rejectsUnicodePasswordBeyondBcryptByteLimit() throws Exception {
        String password = "\u00e9".repeat(37);
        mockMvc.perform(
                        post("/api/v1/auth/login")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        "{\"email\":\"login@example.com\",\"password\":\""
                                                + password
                                                + "\"}"))
                .andExpect(status().isUnauthorized());
    }

    @ParameterizedTest
    @ValueSource(
            strings = {
                "expired",
                "issuer",
                "audience",
                "subject",
                "missing_expiry",
                "signature",
                "not_yet_valid"
            })
    void rejectsInvalidTokens(String reason) throws Exception {
        Instant now = Instant.now();
        JwtClaimsSet.Builder claims =
                JwtClaimsSet.builder()
                        .claim("sid", jwtDecoder.decode(login()).getClaimAsString("sid"))
                        .issuer(
                                reason.equals("issuer")
                                        ? "https://other.local"
                                        : properties.issuer())
                        .audience(
                                List.of(
                                        reason.equals("audience")
                                                ? "wrong-audience"
                                                : properties.audience()))
                        .subject(reason.equals("subject") ? "not-a-uuid" : userId.toString())
                        .issuedAt(now.minusSeconds(600));
        if (!reason.equals("missing_expiry")) {
            claims.expiresAt(
                    reason.equals("expired") ? now.minusSeconds(120) : now.plusSeconds(900));
        }
        if (reason.equals("not_yet_valid")) {
            claims.notBefore(now.plusSeconds(120));
        }
        JwtEncoder encoder =
                reason.equals("signature")
                        ? new NimbusJwtEncoder(
                                new ImmutableSecret<>(
                                        new SecretKeySpec(new byte[32], "HmacSHA256")))
                        : jwtEncoder;
        String token =
                encoder.encode(
                                JwtEncoderParameters.from(
                                        JwsHeader.with(MacAlgorithm.HS256).build(), claims.build()))
                        .getTokenValue();

        mockMvc.perform(get("/api/v1/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isUnauthorized());
    }

    private String login() throws Exception {
        String response =
                mockMvc.perform(
                                post("/api/v1/auth/login")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(
                                                "{\"email\":\"  LOGIN@EXAMPLE.COM "
                                                    + " \",\"password\":\"Learning123!\"}"))
                        .andExpect(status().isOk())
                        .andExpect(
                                header().string(
                                                HttpHeaders.CACHE_CONTROL,
                                                containsString("no-store")))
                        .andExpect(jsonPath("$.tokenType").value("Bearer"))
                        .andExpect(jsonPath("$.expiresIn").value(900))
                        .andExpect(jsonPath("$.user.email").value("login@example.com"))
                        .andExpect(jsonPath("$.user.passwordHash").doesNotExist())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        assertThat(response).doesNotContain("Learning123!", "passwordHash");
        return JsonPath.read(response, "$.accessToken");
    }
}
