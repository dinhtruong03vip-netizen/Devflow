package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "sprints")
public class Sprint extends BaseEntity {
    @Column(name = "project_id", nullable = false)
    UUID projectId;

    @Column(name = "name", nullable = false, length = 150)
    String name;

    @Column(name = "goal", nullable = true, columnDefinition = "text")
    String goal;

    @Column(name = "start_date", nullable = false)
    LocalDate startDate;

    @Column(name = "end_date", nullable = false)
    LocalDate endDate;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    SprintStatus status;

    @Column(name = "started_at", nullable = true)
    Instant startedAt;

    @Column(name = "completed_at", nullable = true)
    Instant completedAt;

    protected Sprint() {}
}
