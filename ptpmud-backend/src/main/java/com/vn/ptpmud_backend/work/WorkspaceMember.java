package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "workspace_members")
public class WorkspaceMember extends BaseEntity {
    @Column(name = "workspace_id", nullable = false)
    UUID workspaceId;

    @Column(name = "user_id", nullable = false)
    UUID userId;

    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false, length = 20)
    Role role;

    protected WorkspaceMember() {}
}
