package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "issue_submissions")
public class IssueSubmission extends BaseEntity {
    @Column(name = "issue_id", nullable = false)
    UUID issueId;

    @Column(name = "submitted_by", nullable = false)
    UUID submittedBy;

    @Column(name = "url", nullable = false, length = 2048)
    String url;

    @Column(name = "note", columnDefinition = "text")
    String note;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 30)
    SubmissionStatus status;

    @Column(name = "reviewed_by")
    UUID reviewedBy;

    @Column(name = "review_comment", columnDefinition = "text")
    String reviewComment;

    @Column(name = "reviewed_at")
    Instant reviewedAt;

    protected IssueSubmission() {}
}
