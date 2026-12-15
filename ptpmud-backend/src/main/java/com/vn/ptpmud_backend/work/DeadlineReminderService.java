package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import com.vn.ptpmud_backend.user.UserRepository;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.*;
import java.util.List;

@Service
class DeadlineReminderService {
    final IssueRepository issues;
    final ProjectRepository projects;
    final WorkspaceMemberRepository members;
    final NotificationRepository notifications;
    final NotificationService notices;
    final UserRepository users;

    @Value("${app.time-zone:Asia/Bangkok}")
    String timeZone;

    DeadlineReminderService(
            IssueRepository issues,
            ProjectRepository projects,
            WorkspaceMemberRepository members,
            NotificationRepository notifications,
            NotificationService notices,
            UserRepository users) {
        this.issues = issues;
        this.projects = projects;
        this.members = members;
        this.notifications = notifications;
        this.notices = notices;
        this.users = users;
    }

    @Scheduled(cron = "0 0 8 * * *", zone = "${app.time-zone:Asia/Bangkok}")
    @Transactional
    public void remind() {
        ZoneId zone = ZoneId.of(timeZone);
        LocalDate today = LocalDate.now(zone);
        Instant since = today.atStartOfDay(zone).toInstant();
        for (Issue issue :
                issues.findByDueDateLessThanEqualAndStatusNotInAndAssigneeIdIsNotNull(
                        today, List.of(IssueStatus.DONE, IssueStatus.CANCELED))) {
            Project project = projects.findById(issue.projectId).orElseThrow();
            if (project.archived
                    || !users.existsByIdAndActiveTrue(issue.assigneeId)
                    || members.findByWorkspaceIdAndUserId(project.workspaceId, issue.assigneeId)
                            .isEmpty()) continue;
            String type = issue.dueDate.isBefore(today) ? "ISSUE_OVERDUE" : "ISSUE_DUE_TODAY";
            if (!notifications.existsByUserIdAndIssueIdAndTypeAndCreatedAtAfter(
                    issue.assigneeId, issue.id, type, since))
                notices.notify(
                        issue.assigneeId,
                        null,
                        project.workspaceId,
                        issue.id,
                        type,
                        project.projectKey
                                + "-"
                                + issue.issueNumber
                                + (issue.dueDate.isBefore(today)
                                        ? " is overdue."
                                        : " is due today."));
        }
    }
}
