CREATE TABLE issue_submissions (
    id UUID PRIMARY KEY,
    issue_id UUID NOT NULL REFERENCES issues(id) ON DELETE CASCADE,
    submitted_by UUID NOT NULL REFERENCES users(id),
    url VARCHAR(2048) NOT NULL,
    note TEXT,
    status VARCHAR(30) NOT NULL CHECK (status IN ('PENDING','APPROVED','CHANGES_REQUESTED')),
    reviewed_by UUID REFERENCES users(id),
    review_comment TEXT,
    reviewed_at TIMESTAMP(6) WITH TIME ZONE,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) WITH TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITH TIME ZONE NOT NULL
);
CREATE INDEX idx_issue_submissions_issue_created
    ON issue_submissions(issue_id, created_at DESC, id DESC);
