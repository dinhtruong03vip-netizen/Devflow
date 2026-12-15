package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.*;
import java.util.*;

@Service
@Transactional
class SprintService {
    final SprintRepository sprints;
    final ProjectService projects;
    final AccessControl access;
    final NotificationService notices;
    final IssueRepository issues;

    SprintService(
            SprintRepository sprints,
            ProjectService projects,
            AccessControl access,
            NotificationService notices,
            IssueRepository issues) {
        this.sprints = sprints;
        this.projects = projects;
        this.access = access;
        this.notices = notices;
        this.issues = issues;
    }

    SprintView create(UUID projectId, UUID actor, SprintRequest request) {
        Project p = projects.lock(projectId);
        manage(p, actor);
        dates(request.startDate(), request.endDate());
        Sprint s = new Sprint();
        s.projectId = projectId;
        s.name = request.name().strip();
        s.goal = request.goal();
        s.startDate = request.startDate();
        s.endDate = request.endDate();
        s.status = SprintStatus.PLANNED;
        sprints.saveAndFlush(s);
        notices.change(p.workspaceId, p.id, null, "sprint.created");
        return SprintView.of(s);
    }

    @Transactional(readOnly = true)
    List<SprintView> list(UUID projectId, UUID actor) {
        access.project(projectId, actor);
        return sprints.findByProjectIdOrderByStartDateDesc(projectId).stream()
                .map(SprintView::of)
                .toList();
    }

    @Transactional(readOnly = true)
    SprintView get(UUID id, UUID actor) {
        Sprint s = find(id);
        access.project(s.projectId, actor);
        return SprintView.of(s);
    }

    SprintView update(UUID id, UUID actor, SprintUpdate request) {
        Sprint s = find(id);
        Project p = projects.lock(s.projectId);
        manage(p, actor);
        ApiModels.version(s, request.version());
        if (s.status == SprintStatus.COMPLETED)
            throw error(HttpStatus.CONFLICT, "Completed sprints cannot be edited.");
        dates(request.startDate(), request.endDate());
        s.name = request.name().strip();
        s.goal = request.goal();
        s.startDate = request.startDate();
        s.endDate = request.endDate();
        sprints.flush();
        notices.change(p.workspaceId, p.id, null, "sprint.updated");
        return SprintView.of(s);
    }

    SprintView start(UUID id, UUID actor, VersionRequest request) {
        Sprint s = find(id);
        Project p = projects.lock(s.projectId);
        manage(p, actor);
        ApiModels.version(s, request.version());
        if (s.status != SprintStatus.PLANNED
                || sprints.existsByProjectIdAndStatus(p.id, SprintStatus.ACTIVE))
            throw error(
                    HttpStatus.CONFLICT,
                    "Only one sprint can be active per project; start a planned sprint.");
        s.status = SprintStatus.ACTIVE;
        s.startedAt = Instant.now();
        sprints.flush();
        notices.change(p.workspaceId, p.id, null, "sprint.started");
        return SprintView.of(s);
    }

    SprintView complete(UUID id, UUID actor, VersionRequest request) {
        Sprint s = find(id);
        Project p = projects.lock(s.projectId);
        manage(p, actor);
        ApiModels.version(s, request.version());
        if (s.status != SprintStatus.ACTIVE)
            throw error(HttpStatus.CONFLICT, "Only an active sprint can be completed.");
        s.status = SprintStatus.COMPLETED;
        s.completedAt = Instant.now();
        sprints.flush();
        notices.change(p.workspaceId, p.id, null, "sprint.completed");
        return SprintView.of(s);
    }

    void delete(UUID id, UUID actor) {
        Sprint s = find(id);
        Project p = projects.lock(s.projectId);
        manage(p, actor);
        if (s.status != SprintStatus.PLANNED)
            throw error(HttpStatus.CONFLICT, "Only planned sprints can be deleted.");
        for (Issue issue : issues.findBySprintId(id)) issue.sprintId = null;
        issues.flush();
        sprints.delete(s);
        sprints.flush();
        notices.change(p.workspaceId, p.id, null, "sprint.deleted");
    }

    Sprint find(UUID id) {
        return sprints.findById(id)
                .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Sprint not found."));
    }

    private void dates(LocalDate start, LocalDate end) {
        if (end.isBefore(start))
            throw error(HttpStatus.BAD_REQUEST, "Sprint end date must not precede start date.");
    }

    private void manage(Project p, UUID actor) {
        access.writableProject(p.id, actor);
        access.manager(p.workspaceId, actor);
    }
}
