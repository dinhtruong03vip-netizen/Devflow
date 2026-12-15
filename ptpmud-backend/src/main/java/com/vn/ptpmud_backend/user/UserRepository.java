package com.vn.ptpmud_backend.user;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {
    boolean existsByEmail(String email);

    boolean existsByIdAndActiveTrue(UUID id);

    Optional<User> findByEmail(String email);
}
