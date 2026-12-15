package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "projects")
public class Project extends BaseEntity {
    @Column(name = "workspace_id", nullable = false)
    UUID workspaceId;

    @Column(name = "project_key", nullable = false, length = 10)
    String projectKey;

    @Column(name = "name", nullable = false, length = 150)
    String name;

    @Column(name = "description", nullable = true, columnDefinition = "text")
    String description;

    @Column(name = "archived", nullable = false)
    boolean archived;

    @Column(name = "issue_counter", nullable = false)
    long issueCounter;

    protected Project() {}
}
