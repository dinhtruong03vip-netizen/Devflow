package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.*;

interface NotificationRepository extends JpaRepository<Notification, UUID> {
    boolean existsByUserIdAndIssueIdAndTypeAndCreatedAtAfter(
            UUID userId, UUID issueId, String type, Instant since);

    Page<Notification> findByUserId(UUID userId, Pageable pageable);

    Page<Notification> findByUserIdAndReadFalse(UUID userId, Pageable pageable);

    long countByUserIdAndReadFalse(UUID userId);

    @Modifying
    @Query(
            "update Notification n set n.read=true, n.updatedAt=:now, n.version=n.version+1 where"
                + " n.userId=:userId and n.read=false")
    int markAllRead(@Param("userId") UUID userId, @Param("now") Instant now);
}
