package com.vn.ptpmud_backend.auth;

import com.vn.ptpmud_backend.user.User;
import com.vn.ptpmud_backend.user.UserRepository;

import org.hibernate.exception.ConstraintViolationException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.UUID;

@Service
public class AuthService {
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final TokenService tokenService;
    private final String dummyPasswordHash;
    private final AuthSessionRepository sessions;

    public AuthService(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            TokenService tokenService,
            AuthSessionRepository sessions) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.tokenService = tokenService;
        this.dummyPasswordHash = passwordEncoder.encode(UUID.randomUUID().toString());
        this.sessions = sessions;
    }

    @Transactional
    public UserResponse register(RegisterRequest request) {
        // BCrypt limits bytes, while @Size checks Java string length.
        if (request.password().getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST, "Password must not exceed 72 UTF-8 bytes.");
        }
        if (userRepository.existsByEmail(request.email())) {
            throw emailAlreadyRegistered();
        }

        User user =
                new User(
                        request.email(),
                        request.displayName(),
                        passwordEncoder.encode(request.password()));
        try {
            userRepository.saveAndFlush(user);
        } catch (DataIntegrityViolationException exception) {
            // The unique constraint also protects against simultaneous registrations.
            for (Throwable cause = exception; cause != null; cause = cause.getCause()) {
                if (cause instanceof ConstraintViolationException constraint
                        && constraint.getConstraintName() != null
                        && constraint
                                .getConstraintName()
                                .toUpperCase(Locale.ROOT)
                                .contains("UK_USERS_EMAIL")) {
                    throw emailAlreadyRegistered();
                }
            }
            throw exception;
        }
        return UserResponse.from(user);
    }

    @Transactional
    public LoginResponse login(LoginRequest request) {
        if (request.password().getBytes(StandardCharsets.UTF_8).length > 72) {
            throw invalidCredentials();
        }
        User user = userRepository.findByEmail(request.email()).orElse(null);
        // Perform BCrypt verification even when the email is unknown.
        String hash = user == null ? dummyPasswordHash : user.getPasswordHash();
        boolean matches = passwordEncoder.matches(request.password(), hash);
        if (!matches || user == null || !user.isActive()) {
            throw invalidCredentials();
        }
        return tokenService.issue(user);
    }

    @Transactional
    public UserResponse updateProfile(UUID userId, AccountRequests.Profile request) {
        User user =
                userRepository
                        .findById(userId)
                        .filter(User::isActive)
                        .orElseThrow(this::invalidCredentials);
        user.changeDisplayName(request.displayName());
        userRepository.flush();
        return UserResponse.from(user);
    }

    @Transactional
    public void changePassword(UUID userId, AccountRequests.Password request) {
        User user =
                userRepository
                        .findById(userId)
                        .filter(User::isActive)
                        .orElseThrow(this::invalidCredentials);
        if (request.currentPassword().getBytes(StandardCharsets.UTF_8).length > 72
                || !passwordEncoder.matches(request.currentPassword(), user.getPasswordHash()))
            throw invalidCredentials();
        if (request.newPassword().getBytes(StandardCharsets.UTF_8).length > 72)
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST, "Password must not exceed 72 UTF-8 bytes.");
        user.changePasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.flush();
        sessions.revokeAll(userId, java.time.Instant.now());
    }

    @Transactional(readOnly = true)
    public UserResponse currentUser(UUID userId) {
        User user =
                userRepository
                        .findById(userId)
                        .filter(User::isActive)
                        .orElseThrow(this::invalidCredentials);
        return UserResponse.from(user);
    }

    private ResponseStatusException invalidCredentials() {
        return new ResponseStatusException(
                HttpStatus.UNAUTHORIZED, "Invalid credentials or inactive account.");
    }

    private ResponseStatusException emailAlreadyRegistered() {
        return new ResponseStatusException(HttpStatus.CONFLICT, "Email is already registered.");
    }
}
