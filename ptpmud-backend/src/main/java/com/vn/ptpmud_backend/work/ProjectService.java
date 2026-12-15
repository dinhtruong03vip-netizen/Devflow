package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;

import jakarta.persistence.EntityManager;

import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
@Transactional
class ProjectService {
    final ProjectRepository projects;
    final WorkspaceService workspaces;
    final AccessControl access;
    final NotificationService notices;
    final EntityManager entityManager;

    ProjectService(
            ProjectRepository projects,
            WorkspaceService workspaces,
            AccessControl access,
            NotificationService notices,
            EntityManager entityManager) {
        this.projects = projects;
        this.workspaces = workspaces;
        this.access = access;
        this.notices = notices;
        this.entityManager = entityManager;
    }

    ProjectView create(UUID workspaceId, UUID actor, ProjectRequest request) {
        workspaces.lock(workspaceId);
        access.manager(workspaceId, actor);
        if (projects.existsByWorkspaceIdAndProjectKey(workspaceId, request.key()))
            throw error(HttpStatus.CONFLICT, "Project key already exists in this workspace.");
        Project p = new Project();
        p.workspaceId = workspaceId;
        p.projectKey = request.key();
        p.name = request.name().strip();
        p.description = request.description();
        projects.saveAndFlush(p);
        notices.change(workspaceId, p.id, null, "project.created");
        return ProjectView.of(p);
    }

    @Transactional(readOnly = true)
    PageResult<ProjectView> list(UUID workspaceId, UUID actor, int page, int size) {
        access.member(workspaceId, actor);
        return PageResult.of(
                projects.findByWorkspaceId(
                                workspaceId,
                                ApiModels.page(page, size, Sort.by("createdAt").and(Sort.by("id"))))
                        .map(ProjectView::of));
    }

    @Transactional(readOnly = true)
    ProjectView get(UUID id, UUID actor) {
        return ProjectView.of(access.project(id, actor));
    }

    ProjectView update(UUID id, UUID actor, ProjectUpdate request) {
        Project p = lock(id);
        access.manager(p.workspaceId, actor);
        ApiModels.version(p, request.version());
        p.name = request.name().strip();
        p.description = request.description();
        p.archived = request.archived();
        projects.flush();
        notices.change(p.workspaceId, id, null, "project.updated");
        return ProjectView.of(p);
    }

    void delete(UUID id, UUID actor) {
        Project p = lock(id);
        access.manager(p.workspaceId, actor);
        projects.delete(p);
        projects.flush();
        notices.change(p.workspaceId, id, null, "project.deleted");
    }

    Project lock(UUID id) {
        Project project =
                projects.lockById(id)
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Project not found."));
        // A lock query can return an entity already cached before the lock was acquired.
        entityManager.refresh(project);
        return project;
    }
}
