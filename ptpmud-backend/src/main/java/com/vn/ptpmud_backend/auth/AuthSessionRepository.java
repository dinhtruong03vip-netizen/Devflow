package com.vn.ptpmud_backend.auth;

import jakarta.persistence.LockModeType;

import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.*;

interface AuthSessionRepository extends JpaRepository<AuthSession, UUID> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from AuthSession s where s.refreshTokenHash=:hash")
    Optional<AuthSession> lockByHash(@Param("hash") String hash);

    boolean existsByIdAndUserIdAndRevokedAtIsNullAndExpiresAtAfter(
            UUID id, UUID userId, Instant now);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(
            "update AuthSession s set s.revokedAt=:now where s.userId=:userId and s.revokedAt is"
                + " null")
    int revokeAll(@Param("userId") UUID userId, @Param("now") Instant now);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(
            "update AuthSession s set s.revokedAt=:now where s.id=:id and s.userId=:userId and"
                + " s.revokedAt is null")
    int revoke(@Param("id") UUID id, @Param("userId") UUID userId, @Param("now") Instant now);
}
