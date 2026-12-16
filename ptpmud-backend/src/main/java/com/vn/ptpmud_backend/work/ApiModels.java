package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.validation.constraints.*;

import org.springframework.data.domain.*;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.time.*;
import java.util.*;

public final class ApiModels {
    private ApiModels() {}

    static UUID actor(org.springframework.security.oauth2.jwt.Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }

    public record PageResult<T>(
            List<T> content, int page, int size, long totalElements, int totalPages) {
        static <T> PageResult<T> of(Page<T> page) {
            return new PageResult<>(
                    page.getContent(),
                    page.getNumber(),
                    page.getSize(),
                    page.getTotalElements(),
                    page.getTotalPages());
        }
    }

    static Pageable page(int page, int size, Sort sort) {
        if (page < 0 || size < 1 || size > 100)
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST, "page must be >= 0 and size between 1 and 100.");
        return PageRequest.of(page, size, sort);
    }

    static void version(BaseEntity entity, long expected) {
        if (entity.version != expected)
            throw new ResponseStatusException(
                    HttpStatus.CONFLICT,
                    "Data has changed. Reload and retry with the current version.");
    }

    public record WorkspaceRequest(
            @NotBlank @Size(max = 150) String name, @Size(max = 5000) String description) {}

    public record WorkspaceUpdate(
            @NotBlank @Size(max = 150) String name,
            @Size(max = 5000) String description,
            @NotNull @PositiveOrZero Long version) {}

    public record WorkspaceView(
            UUID id,
            UUID ownerId,
            String name,
            String description,
            Role role,
            long version,
            Instant createdAt) {}

    public record MemberRequest(
            @NotBlank @Email @Size(max = 254) String email, @NotNull Role role) {}

    public record RoleRequest(@NotNull Role role) {}

    public record OwnerRequest(@NotNull UUID userId) {}

    public record MemberView(
            UUID userId, String email, String displayName, Role role, Instant joinedAt) {}

    public record ProjectRequest(
            @NotBlank @Pattern(regexp = "[A-Z][A-Z0-9]{1,9}") String key,
            @NotBlank @Size(max = 150) String name,
            @Size(max = 10000) String description) {}

    public record ProjectUpdate(
            @NotBlank @Size(max = 150) String name,
            @Size(max = 10000) String description,
            boolean archived,
            @NotNull @PositiveOrZero Long version) {}

    public record ProjectView(
            UUID id,
            UUID workspaceId,
            String key,
            String name,
            String description,
            boolean archived,
            long version,
            Instant createdAt) {
        static ProjectView of(Project p) {
            return new ProjectView(
                    p.id,
                    p.workspaceId,
                    p.projectKey,
                    p.name,
                    p.description,
                    p.archived,
                    p.version,
                    p.createdAt);
        }
    }

    public record SprintRequest(
            @NotBlank @Size(max = 150) String name,
            @Size(max = 5000) String goal,
            @NotNull LocalDate startDate,
            @NotNull LocalDate endDate) {}

    public record SprintUpdate(
            @NotBlank @Size(max = 150) String name,
            @Size(max = 5000) String goal,
            @NotNull LocalDate startDate,
            @NotNull LocalDate endDate,
            @NotNull @PositiveOrZero Long version) {}

    public record VersionRequest(@NotNull @PositiveOrZero Long version) {}

    public record SprintView(
            UUID id,
            UUID projectId,
            String name,
            String goal,
            LocalDate startDate,
            LocalDate endDate,
            SprintStatus status,
            Instant startedAt,
            Instant completedAt,
            long version) {
        static SprintView of(Sprint s) {
            return new SprintView(
                    s.id,
                    s.projectId,
                    s.name,
                    s.goal,
                    s.startDate,
                    s.endDate,
                    s.status,
                    s.startedAt,
                    s.completedAt,
                    s.version);
        }
    }

    public record IssueRequest(
            @NotBlank @Size(max = 200) String title,
            @Size(max = 20000) String description,
            @NotNull IssueType type,
            @NotNull Priority priority,
            UUID assigneeId,
            UUID sprintId,
            UUID parentId,
            LocalDate dueDate) {}

    public record IssueUpdate(
            @NotBlank @Size(max = 200) String title,
            @Size(max = 20000) String description,
            @NotNull IssueType type,
            @NotNull Priority priority,
            UUID assigneeId,
            UUID sprintId,
            LocalDate dueDate,
            @NotNull @PositiveOrZero Long version) {}

    public record MoveRequest(
            @NotNull IssueStatus status,
            UUID beforeIssueId,
            @NotNull @PositiveOrZero Long version) {}

    public record SubmissionRequest(
            @NotBlank @Size(max = 2048) String url,
            @Size(max = 5000) String note,
            @NotNull @PositiveOrZero Long version) {}

    public record ReviewRequest(
            @NotNull ReviewDecision decision, @Size(max = 5000) String comment) {}

    public record SubmissionView(
            UUID id,
            UUID issueId,
            UUID submittedBy,
            String url,
            String note,
            SubmissionStatus status,
            UUID reviewedBy,
            String reviewComment,
            Instant reviewedAt,
            Instant createdAt) {
        static SubmissionView of(IssueSubmission s) {
            return new SubmissionView(
                    s.id, s.issueId, s.submittedBy, s.url, s.note, s.status,
                    s.reviewedBy, s.reviewComment, s.reviewedAt, s.createdAt);
        }
    }

    public record IssueView(
            UUID id,
            UUID projectId,
            String key,
            UUID createdBy,
            UUID assigneeId,
            UUID sprintId,
            UUID parentId,
            String title,
            String description,
            IssueType type,
            Priority priority,
            IssueStatus status,
            LocalDate dueDate,
            long position,
            long version,
            Instant createdAt,
            Instant updatedAt) {
        static IssueView of(Issue i, Project p) {
            return new IssueView(
                    i.id,
                    i.projectId,
                    p.projectKey + "-" + i.issueNumber,
                    i.createdBy,
                    i.assigneeId,
                    i.sprintId,
                    i.parentId,
                    i.title,
                    i.description,
                    i.type,
                    i.priority,
                    i.status,
                    i.dueDate,
                    i.position,
                    i.version,
                    i.createdAt,
                    i.updatedAt);
        }
    }

    public record CommentRequest(@NotBlank @Size(max = 10000) String body) {}

    public record CommentUpdate(
            @NotBlank @Size(max = 10000) String body, @NotNull @PositiveOrZero Long version) {}

    public record CommentView(
            UUID id,
            UUID issueId,
            UUID authorId,
            String body,
            long version,
            Instant createdAt,
            Instant updatedAt) {
        static CommentView of(IssueComment c) {
            return new CommentView(
                    c.id, c.issueId, c.authorId, c.body, c.version, c.createdAt, c.updatedAt);
        }
    }

    public record NotificationView(
            UUID id,
            UUID workspaceId,
            UUID issueId,
            String type,
            String message,
            boolean read,
            Instant createdAt) {
        static NotificationView of(Notification n) {
            return new NotificationView(
                    n.id, n.workspaceId, n.issueId, n.type, n.message, n.read, n.createdAt);
        }
    }

    public record Statistics(
            long total,
            long completed,
            long canceled,
            long overdue,
            double completionPercent,
            Map<IssueStatus, Long> byStatus,
            Map<Priority, Long> byPriority,
            Map<UUID, Long> byAssignee) {}
}
