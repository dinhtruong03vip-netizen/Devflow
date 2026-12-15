package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import static org.assertj.core.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.jayway.jsonpath.JsonPath;
import com.vn.ptpmud_backend.auth.*;
import com.vn.ptpmud_backend.user.*;

import jakarta.persistence.EntityManager;

import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.*;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

import tools.jackson.databind.json.JsonMapper;

import java.time.*;
import java.util.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class ProjectManagementTests {
    static final String HASH = new BCryptPasswordEncoder(4).encode("Testing123!");
    @Autowired MockMvc mvc;
    @Autowired JsonMapper json;
    @Autowired UserRepository users;
    @Autowired AuthService auth;
    @Autowired WorkspaceService workspaces;
    @Autowired ProjectService projects;
    @Autowired IssueService issues;
    @Autowired SprintService sprints;
    @Autowired WorkspaceMemberRepository members;
    @Autowired IssueRepository issueRepository;
    @Autowired NotificationRepository notifications;
    @Autowired DeadlineReminderService deadlines;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManager em;
    User owner, member, viewer, outsider;
    String ownerToken, memberToken, viewerToken, outsiderToken;
    UUID workspaceId, projectId;

    @BeforeEach
    void setup() {
        owner = user("Owner");
        member = user("Member");
        viewer = user("Viewer");
        outsider = user("Outsider");
        ownerToken = token(owner);
        memberToken = token(member);
        viewerToken = token(viewer);
        outsiderToken = token(outsider);
        workspaceId =
                workspaces.create(owner.getId(), new WorkspaceRequest("Test Workspace", null)).id();
        workspaces.add(
                workspaceId, owner.getId(), new MemberRequest(member.getEmail(), Role.MEMBER));
        workspaces.add(
                workspaceId, owner.getId(), new MemberRequest(viewer.getEmail(), Role.VIEWER));
        projectId =
                projects.create(
                                workspaceId,
                                owner.getId(),
                                new ProjectRequest("TEST", "Test Project", null))
                        .id();
    }

    User user(String name) {
        return users.saveAndFlush(new User(UUID.randomUUID() + "@project.test", name, HASH));
    }

    String token(User user) {
        return auth.login(new LoginRequest(user.getEmail(), "Testing123!")).accessToken();
    }

    ResultActions send(MockHttpServletRequestBuilder builder, String token, Object body)
            throws Exception {
        builder.header(HttpHeaders.AUTHORIZATION, "Bearer " + token);
        if (body != null)
            builder.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        return mvc.perform(builder);
    }

    IssueRequest request(String title, UUID assignee, UUID sprint, UUID parent, LocalDate due) {
        return new IssueRequest(
                title, null, IssueType.TASK, Priority.HIGH, assignee, sprint, parent, due);
    }

    IssueView issue(String title) {
        return issues.create(projectId, owner.getId(), request(title, null, null, null, null));
    }

    IssueUpdate update(IssueView i, UUID assignee, UUID sprint) {
        return new IssueUpdate(
                i.title(),
                i.description(),
                i.type(),
                i.priority(),
                assignee,
                sprint,
                i.dueDate(),
                i.version());
    }

    SprintView sprint(UUID project, String name) {
        return sprints.create(
                project,
                owner.getId(),
                new SprintRequest(name, null, LocalDate.now(), LocalDate.now().plusDays(14)));
    }

    @Test
    void workspaceCreationSetsOwnerAndListsOnlyMemberships() throws Exception {
        send(post("/api/v1/workspaces"), outsiderToken, new WorkspaceRequest("Own Workspace", null))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.role").value("OWNER"));
        send(get("/api/v1/workspaces"), ownerToken, null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1));
        send(get("/api/v1/workspaces/" + workspaceId + "/members"), memberToken, null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3));
    }

    @Test
    void rolesAndTenantBoundariesAreEnforced() throws Exception {
        send(get("/api/v1/projects/" + projectId), viewerToken, null).andExpect(status().isOk());
        send(get("/api/v1/projects/" + projectId), outsiderToken, null)
                .andExpect(status().isForbidden());
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        viewerToken,
                        request("Forbidden", null, null, null, null))
                .andExpect(status().isForbidden());
        send(
                        post("/api/v1/workspaces/" + workspaceId + "/projects"),
                        memberToken,
                        new ProjectRequest("BAD", "Forbidden", null))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/projects/" + projectId)).andExpect(status().isUnauthorized());
    }

    @Test
    void administratorCannotEscalatePrivilegesOrModifyOwner() throws Exception {
        workspaces.role(workspaceId, owner.getId(), member.getId(), new RoleRequest(Role.ADMIN));
        send(
                        post("/api/v1/workspaces/" + workspaceId + "/members"),
                        memberToken,
                        new MemberRequest(outsider.getEmail(), Role.ADMIN))
                .andExpect(status().isForbidden());
        send(
                        put("/api/v1/workspaces/" + workspaceId + "/members/" + owner.getId()),
                        memberToken,
                        new RoleRequest(Role.MEMBER))
                .andExpect(status().isForbidden());
        send(
                        put("/api/v1/workspaces/" + workspaceId + "/members/" + member.getId()),
                        memberToken,
                        new RoleRequest(Role.OWNER))
                .andExpect(status().isForbidden());
    }

    @Test
    void transfersOwnershipAndProtectsLastOwner() throws Exception {
        send(
                        put("/api/v1/workspaces/" + workspaceId + "/owner"),
                        ownerToken,
                        new OwnerRequest(member.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.ownerId").value(member.getId().toString()));
        send(delete("/api/v1/workspaces/" + workspaceId), ownerToken, null)
                .andExpect(status().isForbidden());
        send(
                        delete("/api/v1/workspaces/" + workspaceId + "/members/" + member.getId()),
                        memberToken,
                        null)
                .andExpect(status().isConflict());
        assertThat(
                        members.findByWorkspaceIdOrderByCreatedAtAsc(workspaceId).stream()
                                .filter(m -> m.role == Role.OWNER)
                                .count())
                .isEqualTo(1);
    }

    @Test
    void removingMemberUnassignsWorkAndRevokesWorkspaceAccess() throws Exception {
        IssueView i =
                issues.create(
                        projectId,
                        owner.getId(),
                        request("Assigned", member.getId(), null, null, null));
        send(
                        delete("/api/v1/workspaces/" + workspaceId + "/members/" + member.getId()),
                        ownerToken,
                        null)
                .andExpect(status().isNoContent());
        assertThat(
                        jdbc.queryForObject(
                                "select assignee_id from issues where id=?", UUID.class, i.id()))
                .isNull();
        send(get("/api/v1/issues/" + i.id()), memberToken, null).andExpect(status().isForbidden());
    }

    @Test
    void projectKeysAreUniqueWithinWorkspaceAndArchiveBlocksWrites() throws Exception {
        send(
                        post("/api/v1/workspaces/" + workspaceId + "/projects"),
                        ownerToken,
                        new ProjectRequest("TEST", "Duplicate", null))
                .andExpect(status().isConflict());
        ProjectView p = projects.get(projectId, owner.getId());
        send(
                        put("/api/v1/projects/" + projectId),
                        ownerToken,
                        new ProjectUpdate(p.name(), null, true, p.version()))
                .andExpect(status().isOk());
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        memberToken,
                        request("Archived", null, null, null, null))
                .andExpect(status().isConflict());
        send(get("/api/v1/projects/" + projectId + "/board"), viewerToken, null)
                .andExpect(status().isOk());
    }

    @Test
    void createsFiltersAndPagesIssues() throws Exception {
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        memberToken,
                        request(
                                "Implement login",
                                member.getId(),
                                null,
                                null,
                                LocalDate.now().plusDays(1)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.key").value("TEST-1"));
        issue("Other work");
        send(
                        get("/api/v1/projects/" + projectId + "/issues")
                                .param("search", "login")
                                .param("assigneeId", member.getId().toString())
                                .param("priority", "HIGH"),
                        viewerToken,
                        null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1));
        send(get("/api/v1/projects/" + projectId + "/issues").param("size", "1"), memberToken, null)
                .andExpect(jsonPath("$.totalPages").value(2));
    }

    @Test
    void rejectsCrossProjectSprintParentAndInvalidAssignee() throws Exception {
        UUID other =
                projects.create(
                                workspaceId,
                                owner.getId(),
                                new ProjectRequest("OTHER", "Other", null))
                        .id();
        SprintView foreign = sprint(other, "Other Sprint");
        IssueView parent =
                issues.create(
                        other, owner.getId(), request("Other Parent", null, null, null, null));
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        ownerToken,
                        request("Wrong sprint", null, foreign.id(), null, null))
                .andExpect(status().isBadRequest());
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        ownerToken,
                        request("Wrong parent", null, null, parent.id(), null))
                .andExpect(status().isBadRequest());
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        ownerToken,
                        request("Wrong assignee", viewer.getId(), null, null, null))
                .andExpect(status().isBadRequest());
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        ownerToken,
                        request("Outsider", outsider.getId(), null, null, null))
                .andExpect(status().isForbidden());
    }

    @Test
    void kanbanMoveReordersAndRejectsStaleVersions() throws Exception {
        IssueView first = issue("First"), second = issue("Second");
        send(
                        post("/api/v1/issues/" + second.id() + "/move"),
                        memberToken,
                        new MoveRequest(IssueStatus.TODO, first.id(), second.version()))
                .andExpect(status().isOk());
        send(get("/api/v1/projects/" + projectId + "/board"), viewerToken, null)
                .andExpect(jsonPath("$.TODO[0].id").value(second.id().toString()));
        send(put("/api/v1/issues/" + first.id()), memberToken, update(first, null, null))
                .andExpect(status().isConflict());
        send(
                        post("/api/v1/issues/" + second.id() + "/move"),
                        memberToken,
                        new MoveRequest(
                                IssueStatus.DONE,
                                first.id(),
                                issues.get(second.id(), owner.getId()).version()))
                .andExpect(status().isBadRequest());
    }

    @Test
    void subtaskRulesAndParentSprintInheritanceAreEnforced() throws Exception {
        IssueView parent = issue("Parent");
        IssueView child =
                issues.create(
                        projectId, owner.getId(), request("Child", null, null, parent.id(), null));
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        memberToken,
                        request("Nested", null, null, child.id(), null))
                .andExpect(status().isBadRequest());
        send(
                        post("/api/v1/issues/" + parent.id() + "/move"),
                        memberToken,
                        new MoveRequest(IssueStatus.DONE, null, parent.version()))
                .andExpect(status().isConflict());
        SprintView sprint = sprint(projectId, "Sprint");
        issues.update(parent.id(), owner.getId(), update(parent, null, sprint.id()));
        assertThat(issues.get(child.id(), member.getId()).sprintId()).isEqualTo(sprint.id());
        child = issues.get(child.id(), member.getId());
        issues.move(
                child.id(),
                member.getId(),
                new MoveRequest(IssueStatus.DONE, null, child.version()));
        parent = issues.get(parent.id(), owner.getId());
        issues.move(
                parent.id(),
                owner.getId(),
                new MoveRequest(IssueStatus.DONE, null, parent.version()));
        child = issues.get(child.id(), member.getId());
        send(
                        post("/api/v1/issues/" + child.id() + "/move"),
                        memberToken,
                        new MoveRequest(IssueStatus.TODO, null, child.version()))
                .andExpect(status().isConflict());
    }

    @Test
    void sprintLifecycleAllowsOnlyOneActiveSprint() throws Exception {
        SprintView first = sprint(projectId, "First"), second = sprint(projectId, "Second");
        send(
                        post("/api/v1/projects/" + projectId + "/sprints"),
                        ownerToken,
                        new SprintRequest(
                                "Bad dates", null, LocalDate.now(), LocalDate.now().minusDays(1)))
                .andExpect(status().isBadRequest());
        send(
                        post("/api/v1/sprints/" + first.id() + "/start"),
                        memberToken,
                        new VersionRequest(first.version()))
                .andExpect(status().isForbidden());
        first = sprints.start(first.id(), owner.getId(), new VersionRequest(first.version()));
        send(
                        post("/api/v1/sprints/" + second.id() + "/start"),
                        ownerToken,
                        new VersionRequest(second.version()))
                .andExpect(status().isConflict());
        first = sprints.complete(first.id(), owner.getId(), new VersionRequest(first.version()));
        send(
                        post("/api/v1/projects/" + projectId + "/issues"),
                        memberToken,
                        request("Closed sprint", null, first.id(), null, null))
                .andExpect(status().isConflict());
        send(delete("/api/v1/sprints/" + first.id()), ownerToken, null)
                .andExpect(status().isConflict());
    }

    @Test
    void commentsEnforceAuthorAndManagerPermissions() throws Exception {
        IssueView issue = issue("Discussion");
        String response =
                send(
                                post("/api/v1/issues/" + issue.id() + "/comments"),
                                memberToken,
                                new CommentRequest("First comment"))
                        .andExpect(status().isCreated())
                        .andReturn()
                        .getResponse()
                        .getContentAsString();
        UUID commentId = UUID.fromString(JsonPath.read(response, "$.id"));
        workspaces.add(
                workspaceId, owner.getId(), new MemberRequest(outsider.getEmail(), Role.MEMBER));
        send(put("/api/v1/comments/" + commentId), outsiderToken, new CommentUpdate("Not mine", 0L))
                .andExpect(status().isForbidden());
        send(
                        post("/api/v1/issues/" + issue.id() + "/comments"),
                        viewerToken,
                        new CommentRequest("No write access"))
                .andExpect(status().isForbidden());
        send(put("/api/v1/comments/" + commentId), ownerToken, new CommentUpdate("Moderated", 0L))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(1));
        send(get("/api/v1/issues/" + issue.id() + "/comments"), viewerToken, null)
                .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void notificationsBelongToRecipientAndCanBeRead() throws Exception {
        issues.create(
                projectId, owner.getId(), request("Assigned", member.getId(), null, null, null));
        var memberNotifications =
                notifications
                        .findByUserIdAndReadFalse(
                                member.getId(), org.springframework.data.domain.Pageable.unpaged())
                        .getContent();
        UUID notificationId = memberNotifications.getFirst().id;
        send(patch("/api/v1/notifications/" + notificationId + "/read"), viewerToken, null)
                .andExpect(status().isNotFound());
        send(get("/api/v1/notifications/unread-count"), memberToken, null)
                .andExpect(jsonPath("$.count").value(2));
        send(patch("/api/v1/notifications/read-all"), memberToken, null).andExpect(status().isOk());
        send(get("/api/v1/notifications/unread-count"), memberToken, null)
                .andExpect(jsonPath("$.count").value(0));
    }

    @Test
    void statisticsAndDeadlineRemindersMatchActualWork() throws Exception {
        IssueView done = issue("Done");
        issues.move(
                done.id(), owner.getId(), new MoveRequest(IssueStatus.DONE, null, done.version()));
        issues.create(
                projectId,
                owner.getId(),
                request(
                        "Overdue",
                        member.getId(),
                        null,
                        null,
                        LocalDate.now(ZoneId.of("Asia/Bangkok")).minusDays(1)));
        send(get("/api/v1/projects/" + projectId + "/statistics"), viewerToken, null)
                .andExpect(jsonPath("$.total").value(2))
                .andExpect(jsonPath("$.completed").value(1))
                .andExpect(jsonPath("$.overdue").value(1))
                .andExpect(jsonPath("$.completionPercent").value(50.0));
        deadlines.remind();
        deadlines.remind();
        assertThat(
                        notifications.findAll().stream()
                                .filter(
                                        n ->
                                                n.userId.equals(member.getId())
                                                        && n.type.equals("ISSUE_OVERDUE"))
                                .count())
                .isEqualTo(1);
    }

    @Test
    void workspaceDeletionCascadesItsProjectData() throws Exception {
        IssueView parent =
                issues.create(
                        projectId,
                        owner.getId(),
                        request("Parent", member.getId(), null, null, null));
        issues.create(projectId, owner.getId(), request("Child", null, null, parent.id(), null));
        send(
                        post("/api/v1/issues/" + parent.id() + "/comments"),
                        memberToken,
                        new CommentRequest("Comment"))
                .andExpect(status().isCreated());
        send(delete("/api/v1/workspaces/" + workspaceId), ownerToken, null)
                .andExpect(status().isNoContent());
        assertThat(
                        jdbc.queryForObject(
                                "select count(*) from issues where project_id=?",
                                Long.class,
                                projectId))
                .isZero();
        assertThat(
                        jdbc.queryForObject(
                                "select count(*) from notifications where workspace_id=?",
                                Long.class,
                                workspaceId))
                .isZero();
    }

    @Test
    void deletingPlannedSprintDetachesIssuesAndChangesTheirVersion() throws Exception {
        SprintView planned = sprint(projectId, "Temporary sprint");
        IssueView issue =
                issues.create(
                        projectId,
                        owner.getId(),
                        request("Planned work", null, planned.id(), null, null));
        send(delete("/api/v1/sprints/" + planned.id()), ownerToken, null)
                .andExpect(status().isNoContent());
        send(get("/api/v1/issues/" + issue.id()), memberToken, null)
                .andExpect(jsonPath("$.sprintId").doesNotExist())
                .andExpect(jsonPath("$.version").value(1));
        send(put("/api/v1/issues/" + issue.id()), memberToken, update(issue, null, null))
                .andExpect(status().isConflict());
    }

    @Test
    void downgradingToViewerUnassignsWorkAndStopsWrites() throws Exception {
        IssueView issue =
                issues.create(
                        projectId,
                        owner.getId(),
                        request("Assigned work", member.getId(), null, null, null));
        send(
                        put("/api/v1/workspaces/" + workspaceId + "/members/" + member.getId()),
                        ownerToken,
                        new RoleRequest(Role.VIEWER))
                .andExpect(status().isOk());
        em.clear();
        send(get("/api/v1/issues/" + issue.id()), memberToken, null)
                .andExpect(jsonPath("$.assigneeId").doesNotExist())
                .andExpect(jsonPath("$.version").value(1));
        send(
                        post("/api/v1/issues/" + issue.id() + "/move"),
                        memberToken,
                        new MoveRequest(IssueStatus.DONE, null, 1L))
                .andExpect(status().isForbidden());
    }

    @Test
    void invalidParametersReturnBadRequest() throws Exception {
        send(get("/api/v1/projects/not-a-uuid"), ownerToken, null)
                .andExpect(status().isBadRequest());
        send(
                        get("/api/v1/projects/" + projectId + "/issues").param("status", "UNKNOWN"),
                        ownerToken,
                        null)
                .andExpect(status().isBadRequest());
        send(
                        get("/api/v1/projects/" + projectId + "/issues").param("size", "101"),
                        ownerToken,
                        null)
                .andExpect(status().isBadRequest());
    }

    @Test
    void projectArchiveStateIsRecheckedAfterAcquiringWriteLock() throws Exception {
        IssueView issue = issue("Must not move after archive");
        // Simulate another transaction archiving a project already cached by this request.
        jdbc.update("update projects set archived=true, version=version+1 where id=?", projectId);
        send(
                        post("/api/v1/issues/" + issue.id() + "/move"),
                        memberToken,
                        new MoveRequest(IssueStatus.DONE, null, issue.version()))
                .andExpect(status().isConflict());
    }
}
