package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import java.util.UUID;

@Service
class AccessControl {
    final WorkspaceMemberRepository members;
    final ProjectRepository projects;
    final IssueRepository issues;

    AccessControl(
            WorkspaceMemberRepository members, ProjectRepository projects, IssueRepository issues) {
        this.members = members;
        this.projects = projects;
        this.issues = issues;
    }

    WorkspaceMember member(UUID workspaceId, UUID userId) {
        return members.findByWorkspaceIdAndUserId(workspaceId, userId)
                .orElseThrow(
                        () -> error(HttpStatus.FORBIDDEN, "Workspace membership is required."));
    }

    void manager(UUID workspaceId, UUID userId) {
        Role role = member(workspaceId, userId).role;
        if (role != Role.OWNER && role != Role.ADMIN)
            throw error(HttpStatus.FORBIDDEN, "Workspace manager permission is required.");
    }

    void writer(UUID workspaceId, UUID userId) {
        if (member(workspaceId, userId).role == Role.VIEWER)
            throw error(HttpStatus.FORBIDDEN, "Read-only workspace membership.");
    }

    Project project(UUID projectId, UUID userId) {
        Project p =
                projects.findById(projectId)
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Project not found."));
        member(p.workspaceId, userId);
        return p;
    }

    Project writableProject(UUID projectId, UUID userId) {
        Project p = project(projectId, userId);
        writer(p.workspaceId, userId);
        if (p.archived) throw error(HttpStatus.CONFLICT, "Project is archived.");
        return p;
    }

    Issue issue(UUID issueId, UUID userId) {
        Issue i =
                issues.findById(issueId)
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Issue not found."));
        project(i.projectId, userId);
        return i;
    }

    static ResponseStatusException error(HttpStatus status, String message) {
        return new ResponseStatusException(status, message);
    }
}
