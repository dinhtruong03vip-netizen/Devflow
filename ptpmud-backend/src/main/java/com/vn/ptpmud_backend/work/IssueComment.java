package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.*;
import java.util.UUID;

@Entity
@Table(name = "comments")
public class IssueComment extends BaseEntity {
    @Column(name = "issue_id", nullable = false)
    UUID issueId;

    @Column(name = "author_id", nullable = false)
    UUID authorId;

    @Column(name = "body", nullable = false, columnDefinition = "text")
    String body;

    protected IssueComment() {}
}
