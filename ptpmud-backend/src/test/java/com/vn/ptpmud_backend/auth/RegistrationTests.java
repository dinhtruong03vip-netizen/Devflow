package com.vn.ptpmud_backend.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class RegistrationTests {
    @Autowired private MockMvc mockMvc;
    @Autowired private JdbcTemplate jdbcTemplate;
    @Autowired private PasswordEncoder passwordEncoder;

    @Test
    void registersUserAndStoresOnlyAPasswordHash() throws Exception {
        mockMvc.perform(
                        post("/api/v1/auth/register")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        """
                                        {"email":"  NewUser@Example.com  ","displayName":"  New User  ","password":"Learning123!"}
                                        """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNotEmpty())
                .andExpect(jsonPath("$.email").value("newuser@example.com"))
                .andExpect(jsonPath("$.displayName").value("New User"))
                .andExpect(jsonPath("$.createdAt").isNotEmpty())
                .andExpect(jsonPath("$.password").doesNotExist())
                .andExpect(jsonPath("$.passwordHash").doesNotExist());

        String hash =
                jdbcTemplate.queryForObject(
                        "SELECT password_hash FROM users WHERE email = ?",
                        String.class,
                        "newuser@example.com");
        assertThat(hash).isNotEqualTo("Learning123!");
        assertThat(passwordEncoder.matches("Learning123!", hash)).isTrue();
    }

    @Test
    void rejectsDuplicateEmailWithDifferentCase() throws Exception {
        String body =
                """
                {"email":"existing@example.com","displayName":"Existing","password":"Learning123!"}
                """;
        mockMvc.perform(
                        post("/api/v1/auth/register")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(body))
                .andExpect(status().isCreated());
        mockMvc.perform(
                        post("/api/v1/auth/register")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        body.replace(
                                                "existing@example.com", "EXISTING@EXAMPLE.COM")))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.detail").value("Email is already registered."));
        assertThat(
                        jdbcTemplate.queryForObject(
                                "SELECT COUNT(*) FROM users WHERE email = ?",
                                Long.class,
                                "existing@example.com"))
                .isEqualTo(1L);
    }

    @Test
    void rejectsInvalidFieldsWithoutEchoingPassword() throws Exception {
        String response =
                mockMvc.perform(
                                post("/api/v1/auth/register")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(
                                                """
                                                {"email":"invalid-email","displayName":" ","password":"short"}
                                                """))
                        .andExpect(status().isBadRequest())
                        .andExpect(jsonPath("$.errors.email").exists())
                        .andExpect(jsonPath("$.errors.displayName").exists())
                        .andExpect(jsonPath("$.errors.password").exists())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        assertThat(response).doesNotContain("short");
    }

    @Test
    void rejectsMissingFields() throws Exception {
        mockMvc.perform(
                        post("/api/v1/auth/register")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors.email").exists())
                .andExpect(jsonPath("$.errors.displayName").exists())
                .andExpect(jsonPath("$.errors.password").exists());
    }

    @Test
    void rejectsMalformedJsonWithoutEchoingInput() throws Exception {
        String response =
                mockMvc.perform(
                                post("/api/v1/auth/register")
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content("{\"password\":\"secret-value\","))
                        .andExpect(status().isBadRequest())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        assertThat(response).doesNotContain("secret-value");
    }

    @Test
    void rejectsPasswordExceedingBcryptByteLimit() throws Exception {
        String password = "\u00e9".repeat(37);
        mockMvc.perform(
                        post("/api/v1/auth/register")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(
                                        "{\"email\":\"unicode@example.com\",\"displayName\":\"Unicode\",\"password\":\""
                                                + password
                                                + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.detail").value("Password must not exceed 72 UTF-8 bytes."));
    }
}
