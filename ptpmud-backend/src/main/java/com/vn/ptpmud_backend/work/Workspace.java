package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "workspaces")
public class Workspace extends BaseEntity {
    @Column(name = "owner_id", nullable = false)
    UUID ownerId;

    @Column(name = "name", nullable = false, length = 150)
    String name;

    @Column(name = "description", nullable = true, columnDefinition = "text")
    String description;

    protected Workspace() {}
}
