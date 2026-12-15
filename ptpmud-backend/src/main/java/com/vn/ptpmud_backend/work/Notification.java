package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "notifications")
public class Notification extends BaseEntity {
    @Column(name = "user_id", nullable = false)
    UUID userId;

    @Column(name = "workspace_id", nullable = false)
    UUID workspaceId;

    @Column(name = "issue_id", nullable = true)
    UUID issueId;

    @Column(name = "notification_type", nullable = false, length = 40)
    String type;

    @Column(name = "message", nullable = false, length = 500)
    String message;

    @Column(name = "is_read", nullable = false)
    boolean read;

    protected Notification() {}
}
