package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import com.vn.ptpmud_backend.user.*;

import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.*;
import java.util.stream.Collectors;

@Service
@Transactional
class WorkspaceService {
    final WorkspaceRepository workspaces;
    final WorkspaceMemberRepository members;
    final UserRepository users;
    final AccessControl access;
    final IssueRepository issues;
    final NotificationService notices;

    WorkspaceService(
            WorkspaceRepository workspaces,
            WorkspaceMemberRepository members,
            UserRepository users,
            AccessControl access,
            IssueRepository issues,
            NotificationService notices) {
        this.workspaces = workspaces;
        this.members = members;
        this.users = users;
        this.access = access;
        this.issues = issues;
        this.notices = notices;
    }

    WorkspaceView create(UUID actor, WorkspaceRequest request) {
        Workspace w = new Workspace();
        w.ownerId = actor;
        w.name = request.name().strip();
        w.description = request.description();
        workspaces.saveAndFlush(w);
        WorkspaceMember member = new WorkspaceMember();
        member.workspaceId = w.id;
        member.userId = actor;
        member.role = Role.OWNER;
        members.saveAndFlush(member);
        return view(w, actor);
    }

    @Transactional(readOnly = true)
    PageResult<WorkspaceView> list(UUID actor, int page, int size) {
        return PageResult.of(
                workspaces
                        .findForUser(
                                actor,
                                ApiModels.page(page, size, Sort.by("createdAt").and(Sort.by("id"))))
                        .map(w -> view(w, actor)));
    }

    @Transactional(readOnly = true)
    WorkspaceView get(UUID id, UUID actor) {
        access.member(id, actor);
        return view(
                workspaces
                        .findById(id)
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Workspace not found.")),
                actor);
    }

    WorkspaceView update(UUID id, UUID actor, WorkspaceUpdate request) {
        Workspace w = lock(id);
        access.manager(id, actor);
        ApiModels.version(w, request.version());
        w.name = request.name().strip();
        w.description = request.description();
        workspaces.flush();
        notices.change(id, null, null, "workspace.updated");
        return view(w, actor);
    }

    void delete(UUID id, UUID actor) {
        Workspace w = lock(id);
        owner(w, actor);
        List<UUID> recipients = members.userIds(id);
        workspaces.delete(w);
        workspaces.flush();
        notices.workspaceDeleted(id, recipients);
    }

    @Transactional(readOnly = true)
    List<MemberView> members(UUID id, UUID actor) {
        access.member(id, actor);
        List<WorkspaceMember> rows = members.findByWorkspaceIdOrderByCreatedAtAsc(id);
        Map<UUID, User> profiles =
                users.findAllById(rows.stream().map(m -> m.userId).toList()).stream()
                        .collect(Collectors.toMap(User::getId, u -> u));
        return rows.stream().map(m -> memberView(m, profiles.get(m.userId))).toList();
    }

    MemberView add(UUID id, UUID actor, MemberRequest request) {
        lock(id);
        access.manager(id, actor);
        Role actorRole = access.member(id, actor).role;
        validateRole(actorRole, request.role());
        User user =
                users.findByEmail(request.email().strip().toLowerCase(Locale.ROOT))
                        .filter(User::isActive)
                        .orElseThrow(
                                () ->
                                        error(
                                                HttpStatus.NOT_FOUND,
                                                "An active registered user with this email is"
                                                    + " required."));
        if (members.findByWorkspaceIdAndUserId(id, user.getId()).isPresent())
            throw error(HttpStatus.CONFLICT, "User is already a member.");
        WorkspaceMember m = new WorkspaceMember();
        m.workspaceId = id;
        m.userId = user.getId();
        m.role = request.role();
        members.saveAndFlush(m);
        notices.notify(m.userId, actor, id, null, "MEMBER_ADDED", "You were added to a workspace.");
        notices.change(id, null, null, "workspace.members.changed");
        return memberView(m, user);
    }

    MemberView role(UUID id, UUID actor, UUID userId, RoleRequest request) {
        lock(id);
        access.manager(id, actor);
        WorkspaceMember target = access.member(id, userId);
        Role actorRole = access.member(id, actor).role;
        if (target.role == Role.OWNER || (actorRole == Role.ADMIN && target.role == Role.ADMIN))
            throw error(
                    HttpStatus.FORBIDDEN,
                    "Only the owner can manage administrators; use ownership transfer for the"
                        + " owner.");
        validateRole(actorRole, request.role());
        if (request.role() == Role.VIEWER) issues.unassignFromWorkspace(id, userId, Instant.now());
        target.role = request.role();
        members.flush();
        notices.notify(
                userId,
                actor,
                id,
                null,
                "ROLE_CHANGED",
                "Your workspace role changed to " + request.role() + ".");
        notices.change(id, null, null, "workspace.members.changed");
        return memberView(target, users.findById(userId).orElseThrow());
    }

    void remove(UUID id, UUID actor, UUID userId) {
        lock(id);
        WorkspaceMember target = access.member(id, userId);
        Role actorRole = access.member(id, actor).role;
        if (target.role == Role.OWNER)
            throw error(
                    HttpStatus.CONFLICT,
                    "Transfer ownership before leaving or removing the owner.");
        if (!actor.equals(userId)) {
            access.manager(id, actor);
            if (actorRole == Role.ADMIN && target.role == Role.ADMIN)
                throw error(HttpStatus.FORBIDDEN, "Only the owner can remove administrators.");
        }
        issues.unassignFromWorkspace(id, userId, Instant.now());
        members.delete(target);
        members.flush();
        notices.notify(
                userId,
                actor,
                id,
                null,
                "MEMBER_REMOVED",
                "Your workspace membership was removed.");
        notices.change(id, null, null, "workspace.members.changed");
    }

    WorkspaceView transfer(UUID id, UUID actor, OwnerRequest request) {
        Workspace w = lock(id);
        owner(w, actor);
        if (actor.equals(request.userId()))
            throw error(HttpStatus.BAD_REQUEST, "Choose another workspace member.");
        WorkspaceMember next = access.member(id, request.userId());
        if (!users.existsByIdAndActiveTrue(next.userId))
            throw error(HttpStatus.CONFLICT, "The new owner must be active.");
        access.member(id, actor).role = Role.ADMIN;
        next.role = Role.OWNER;
        w.ownerId = next.userId;
        workspaces.flush();
        notices.notify(
                next.userId,
                actor,
                id,
                null,
                "OWNERSHIP_TRANSFERRED",
                "You are now the workspace owner.");
        notices.change(id, null, null, "workspace.members.changed");
        return view(w, actor);
    }

    Workspace lock(UUID id) {
        return workspaces
                .lockById(id)
                .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Workspace not found."));
    }

    void owner(Workspace w, UUID actor) {
        if (!w.ownerId.equals(actor))
            throw error(HttpStatus.FORBIDDEN, "Workspace owner permission is required.");
    }

    private void validateRole(Role actorRole, Role targetRole) {
        if (targetRole == Role.OWNER)
            throw error(HttpStatus.BAD_REQUEST, "Use the ownership transfer endpoint.");
        if (actorRole == Role.ADMIN && targetRole == Role.ADMIN)
            throw error(HttpStatus.FORBIDDEN, "Only the owner can appoint administrators.");
    }

    private WorkspaceView view(Workspace w, UUID actor) {
        return new WorkspaceView(
                w.id,
                w.ownerId,
                w.name,
                w.description,
                access.member(w.id, actor).role,
                w.version,
                w.createdAt);
    }

    private MemberView memberView(WorkspaceMember m, User u) {
        return new MemberView(m.userId, u.getEmail(), u.getDisplayName(), m.role, m.createdAt);
    }
}
