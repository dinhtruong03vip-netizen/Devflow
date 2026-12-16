package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.EntityManager;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.util.*;

@Service
@Transactional
class IssueSubmissionService {
    final IssueSubmissionRepository submissions;
    final IssueRepository issues;
    final AccessControl access;
    final ProjectService projects;
    final NotificationService notices;
    final EntityManager entityManager;

    IssueSubmissionService(
            IssueSubmissionRepository submissions,
            IssueRepository issues,
            AccessControl access,
            ProjectService projects,
            NotificationService notices,
            EntityManager entityManager) {
        this.submissions = submissions;
        this.issues = issues;
        this.access = access;
        this.projects = projects;
        this.notices = notices;
        this.entityManager = entityManager;
    }

    @Transactional(readOnly = true)
    List<SubmissionView> list(UUID issueId, UUID actor) {
        access.issue(issueId, actor);
        return submissions.findByIssueIdOrderByCreatedAtDescIdDesc(issueId).stream()
                .map(SubmissionView::of)
                .toList();
    }

    SubmissionView submit(UUID issueId, UUID actor, SubmissionRequest request) {
        Issue issue = access.issue(issueId, actor);
        Project project = projects.lock(issue.projectId);
        entityManager.refresh(issue);
        access.writableProject(project.id, actor);
        version(issue, request.version());
        if (!Objects.equals(issue.assigneeId, actor))
            throw error(HttpStatus.FORBIDDEN, "Only the assigned member can submit a deliverable.");
        if (issue.status != IssueStatus.IN_PROGRESS)
            throw error(HttpStatus.CONFLICT, "Move the issue to In Progress before submitting a link.");
        if (issue.parentId != null
                && issues.findById(issue.parentId).orElseThrow().status == IssueStatus.DONE)
            throw error(HttpStatus.CONFLICT, "Reopen the parent issue before submitting.");

        String url = request.url().strip();
        validateUrl(url);
        IssueSubmission submission = new IssueSubmission();
        submission.issueId = issue.id;
        submission.submittedBy = actor;
        submission.url = url;
        submission.note = request.note() == null || request.note().isBlank()
                ? null
                : request.note().strip();
        submission.status = SubmissionStatus.PENDING;
        submissions.saveAndFlush(submission);
        move(issue, project, IssueStatus.IN_REVIEW);
        for (WorkspaceMember member :
                access.members.findByWorkspaceIdOrderByCreatedAtAsc(project.workspaceId))
            if (member.role == Role.OWNER || member.role == Role.ADMIN)
                notices.notify(
                        member.userId,
                        actor,
                        project.workspaceId,
                        issue.id,
                        "ISSUE_SUBMISSION_CREATED",
                        "A deliverable link is ready to review for "
                                + project.projectKey + "-" + issue.issueNumber + ".");
        notices.change(project.workspaceId, project.id, issue.id, "issue.submitted");
        return SubmissionView.of(submission);
    }

    SubmissionView review(
            UUID issueId, UUID submissionId, UUID actor, ReviewRequest request) {
        Issue issue = access.issue(issueId, actor);
        Project project = projects.lock(issue.projectId);
        entityManager.refresh(issue);
        access.writableProject(project.id, actor);
        access.manager(project.workspaceId, actor);

        IssueSubmission submission =
                submissions
                        .findById(submissionId)
                        .filter(s -> s.issueId.equals(issue.id))
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Submission not found."));
        IssueSubmission latest =
                submissions.findFirstByIssueIdOrderByCreatedAtDescIdDesc(issue.id)
                        .orElseThrow();
        if (!latest.id.equals(submission.id) || submission.status != SubmissionStatus.PENDING)
            throw error(HttpStatus.CONFLICT, "Only the latest pending submission can be reviewed.");
        if (issue.status != IssueStatus.IN_REVIEW)
            throw error(HttpStatus.CONFLICT, "This issue is no longer waiting for review.");
        if (request.decision() == ReviewDecision.REQUEST_CHANGES
                && (request.comment() == null || request.comment().isBlank()))
            throw error(HttpStatus.BAD_REQUEST, "Add a comment describing the requested changes.");

        IssueStatus next;
        if (request.decision() == ReviewDecision.APPROVE) {
            if (issues.existsByParentIdAndStatusNot(issue.id, IssueStatus.DONE))
                throw error(HttpStatus.CONFLICT, "Complete every subtask before approving this issue.");
            submission.status = SubmissionStatus.APPROVED;
            next = IssueStatus.DONE;
        } else {
            submission.status = SubmissionStatus.CHANGES_REQUESTED;
            next = IssueStatus.IN_PROGRESS;
        }
        submission.reviewedBy = actor;
        submission.reviewComment = request.comment() == null || request.comment().isBlank()
                ? null
                : request.comment().strip();
        submission.reviewedAt = java.time.Instant.now();
        move(issue, project, next);
        submissions.flush();
        notices.notify(
                submission.submittedBy,
                actor,
                project.workspaceId,
                issue.id,
                "ISSUE_SUBMISSION_REVIEWED",
                "Your deliverable for " + project.projectKey + "-" + issue.issueNumber
                        + (next == IssueStatus.DONE ? " was approved." : " needs changes."));
        notices.change(project.workspaceId, project.id, issue.id, "issue.reviewed");
        return SubmissionView.of(submission);
    }

    private void move(Issue issue, Project project, IssueStatus status) {
        List<Issue> column = new ArrayList<>(
                issues.findByProjectIdAndStatusOrderByPositionAscCreatedAtAsc(project.id, status));
        column.removeIf(it -> it.id.equals(issue.id));
        issue.status = status;
        column.add(issue);
        for (int index = 0; index < column.size(); index++)
            column.get(index).position = (index + 1L) * 1024;
        issues.flush();
    }

    private void validateUrl(String value) {
        try {
            URI uri = URI.create(value);
            String scheme = uri.getScheme();
            if (uri.getHost() == null || uri.getUserInfo() != null
                    || !("https".equalsIgnoreCase(scheme) || "http".equalsIgnoreCase(scheme)))
                throw new IllegalArgumentException();
        } catch (IllegalArgumentException ex) {
            throw error(HttpStatus.BAD_REQUEST, "Enter a valid http or https link.");
        }
    }
}
