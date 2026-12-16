package com.vn.ptpmud_backend.work;

public final class Types {
    private Types() {}

    public enum Role {
        OWNER,
        ADMIN,
        MEMBER,
        VIEWER
    }

    public enum IssueStatus {
        BACKLOG,
        TODO,
        IN_PROGRESS,
        IN_REVIEW,
        DONE,
        CANCELED
    }

    public enum Priority {
        LOW,
        MEDIUM,
        HIGH,
        URGENT
    }

    public enum IssueType {
        TASK,
        BUG,
        STORY
    }

    public enum SubmissionStatus {
        PENDING,
        APPROVED,
        CHANGES_REQUESTED
    }

    public enum ReviewDecision {
        APPROVE,
        REQUEST_CHANGES
    }

    public enum SprintStatus {
        PLANNED,
        ACTIVE,
        COMPLETED
    }
}
