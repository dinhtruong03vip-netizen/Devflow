package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "issues")
public class Issue extends BaseEntity {
    @Column(name = "project_id", nullable = false)
    UUID projectId;

    @Column(name = "issue_number", nullable = false)
    long issueNumber;

    @Column(name = "created_by", nullable = false)
    UUID createdBy;

    @Column(name = "assignee_id", nullable = true)
    UUID assigneeId;

    @Column(name = "sprint_id", nullable = true)
    UUID sprintId;

    @Column(name = "parent_id", nullable = true)
    UUID parentId;

    @Column(name = "title", nullable = false, length = 200)
    String title;

    @Column(name = "description", nullable = true, columnDefinition = "text")
    String description;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    IssueStatus status;

    @Enumerated(EnumType.STRING)
    @Column(name = "priority", nullable = false, length = 20)
    Priority priority;

    @Enumerated(EnumType.STRING)
    @Column(name = "issue_type", nullable = false, length = 20)
    IssueType type;

    @Column(name = "due_date", nullable = true)
    LocalDate dueDate;

    @Column(name = "position", nullable = false)
    long position;

    protected Issue() {}
}
