package com.vn.ptpmud_backend.auth;

import static org.assertj.core.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.jayway.jsonpath.JsonPath;
import com.vn.ptpmud_backend.user.*;

import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.*;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class SessionLifecycleTests {
    @Autowired MockMvc mvc;
    @Autowired UserRepository users;
    @Autowired AuthService auth;
    @Autowired AuthSessionRepository sessions;
    User user;
    LoginResponse login;

    @BeforeEach
    void setup() {
        user =
                users.saveAndFlush(
                        new User(
                                UUID.randomUUID() + "@session.test",
                                "Session",
                                new BCryptPasswordEncoder(4).encode("Testing123!")));
        login = auth.login(new LoginRequest(user.getEmail(), "Testing123!"));
    }

    @Test
    void refreshRotatesAndRejectsOldRefreshToken() throws Exception {
        String response =
                mvc.perform(
                                post("/api/v1/auth/refresh")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(
                                                "{\"refreshToken\":\""
                                                        + login.refreshToken()
                                                        + "\"}"))
                        .andExpect(status().isOk())
                        .andExpect(jsonPath("$.accessToken").isNotEmpty())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        String replacement = JsonPath.read(response, "$.refreshToken");
        assertThat(replacement).isNotEqualTo(login.refreshToken());
        mvc.perform(
                        post("/api/v1/auth/refresh")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{\"refreshToken\":\"" + login.refreshToken() + "\"}"))
                .andExpect(status().isUnauthorized());
        assertThat(sessions.findAll().stream().filter(s -> s.userId.equals(user.getId())).toList())
                .allSatisfy(
                        s ->
                                assertThat(s.refreshTokenHash)
                                        .doesNotContain(replacement, login.refreshToken()));
    }

    @Test
    void logoutRevokesAccessAndRefreshTokens() throws Exception {
        mvc.perform(
                        post("/api/v1/auth/logout")
                                .header(HttpHeaders.AUTHORIZATION, "Bearer " + login.accessToken()))
                .andExpect(status().isNoContent());
        mvc.perform(
                        get("/api/v1/auth/me")
                                .header(HttpHeaders.AUTHORIZATION, "Bearer " + login.accessToken()))
                .andExpect(status().isUnauthorized());
        mvc.perform(
                        post("/api/v1/auth/refresh")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{\"refreshToken\":\"" + login.refreshToken() + "\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void passwordChangeRevokesEverySessionAndUsesNewPassword() throws Exception {
        LoginResponse second = auth.login(new LoginRequest(user.getEmail(), "Testing123!"));
        mvc.perform(
                        post("/api/v1/auth/change-password")
                                .header(HttpHeaders.AUTHORIZATION, "Bearer " + login.accessToken())
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        "{\"currentPassword\":\"Testing123!\",\"newPassword\":\"NewPassword123!\"}"))
                .andExpect(status().isNoContent());
        mvc.perform(
                        get("/api/v1/auth/me")
                                .header(
                                        HttpHeaders.AUTHORIZATION,
                                        "Bearer " + second.accessToken()))
                .andExpect(status().isUnauthorized());
        assertThatThrownBy(() -> auth.login(new LoginRequest(user.getEmail(), "Testing123!")))
                .isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
        assertThat(auth.login(new LoginRequest(user.getEmail(), "NewPassword123!")).accessToken())
                .isNotBlank();
    }

    @Test
    void profileCanBeUpdatedWithoutLeakingHash() throws Exception {
        mvc.perform(
                        put("/api/v1/auth/me")
                                .header(HttpHeaders.AUTHORIZATION, "Bearer " + login.accessToken())
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{\"displayName\":\"Updated Name\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Updated Name"))
                .andExpect(jsonPath("$.passwordHash").doesNotExist());
    }
}
