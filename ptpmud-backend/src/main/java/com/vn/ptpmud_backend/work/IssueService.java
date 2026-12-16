package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import com.vn.ptpmud_backend.user.UserRepository;

import jakarta.persistence.EntityManager;

import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.*;
import java.util.*;
import java.util.stream.Collectors;

@Service
@Transactional
class IssueService {
    final IssueRepository issues;
    final IssueSubmissionRepository submissions;
    final ProjectService projects;
    final SprintService sprints;
    final AccessControl access;
    final UserRepository users;
    final NotificationService notices;
    final EntityManager entityManager;

    IssueService(
            IssueRepository issues,
            IssueSubmissionRepository submissions,
            ProjectService projects,
            SprintService sprints,
            AccessControl access,
            UserRepository users,
            NotificationService notices,
            EntityManager entityManager) {
        this.issues = issues;
        this.submissions = submissions;
        this.projects = projects;
        this.sprints = sprints;
        this.access = access;
        this.users = users;
        this.notices = notices;
        this.entityManager = entityManager;
    }

    IssueView create(UUID projectId, UUID actor, IssueRequest request) {
        Project p = projects.lock(projectId);
        access.writableProject(p.id, actor);
        assignee(p, request.assigneeId());
        UUID sprintId = request.sprintId();
        if (request.parentId() != null) {
            Issue parent =
                    issues.findById(request.parentId())
                            .filter(i -> i.projectId.equals(p.id))
                            .orElseThrow(
                                    () ->
                                            error(
                                                    HttpStatus.BAD_REQUEST,
                                                    "Parent must belong to this project."));
            if (parent.parentId != null)
                throw error(HttpStatus.BAD_REQUEST, "Subtasks cannot have nested subtasks.");
            if (parent.status == IssueStatus.DONE)
                throw error(HttpStatus.CONFLICT, "Reopen the parent before adding a subtask.");
            if (sprintId != null && !Objects.equals(sprintId, parent.sprintId))
                throw error(HttpStatus.BAD_REQUEST, "Subtasks must use their parent's sprint.");
            sprintId = parent.sprintId;
        }
        sprint(p, sprintId, null);
        Issue i = new Issue();
        i.projectId = p.id;
        i.issueNumber = ++p.issueCounter;
        i.createdBy = actor;
        i.parentId = request.parentId();
        i.title = request.title().strip();
        i.description = request.description();
        i.type = request.type();
        i.priority = request.priority();
        i.assigneeId = request.assigneeId();
        i.sprintId = sprintId;
        i.dueDate = request.dueDate();
        i.status = IssueStatus.TODO;
        i.position = i.issueNumber * 1024;
        issues.saveAndFlush(i);
        assigned(p, i, actor);
        notices.change(p.workspaceId, p.id, i.id, "issue.created");
        return IssueView.of(i, p);
    }

    @Transactional(readOnly = true)
    IssueView get(UUID id, UUID actor) {
        Issue i = access.issue(id, actor);
        return IssueView.of(i, access.project(i.projectId, actor));
    }

    @Transactional(readOnly = true)
    List<IssueView> subtasks(UUID id, UUID actor) {
        Issue parent = access.issue(id, actor);
        Project p = access.project(parent.projectId, actor);
        return issues.findByParentId(id).stream()
                .sorted(Comparator.comparingLong(i -> i.position))
                .map(i -> IssueView.of(i, p))
                .toList();
    }

    @Transactional(readOnly = true)
    PageResult<IssueView> list(
            UUID projectId,
            UUID actor,
            IssueStatus status,
            Priority priority,
            UUID assigneeId,
            UUID sprintId,
            String search,
            int page,
            int size) {
        Project p = access.project(projectId, actor);
        if (sprintId != null) sameSprint(p, sprintId);
        if (search != null && search.length() > 200)
            throw error(HttpStatus.BAD_REQUEST, "Search is limited to 200 characters.");
        Specification<Issue> spec =
                (root, query, cb) -> {
                    List<jakarta.persistence.criteria.Predicate> predicates = new ArrayList<>();
                    predicates.add(cb.equal(root.get("projectId"), projectId));
                    if (status != null) predicates.add(cb.equal(root.get("status"), status));
                    if (priority != null) predicates.add(cb.equal(root.get("priority"), priority));
                    if (assigneeId != null)
                        predicates.add(cb.equal(root.get("assigneeId"), assigneeId));
                    if (sprintId != null) predicates.add(cb.equal(root.get("sprintId"), sprintId));
                    if (search != null && !search.isBlank())
                        predicates.add(
                                cb.like(
                                        cb.lower(root.get("title")),
                                        "%" + search.strip().toLowerCase(Locale.ROOT) + "%"));
                    return cb.and(
                            predicates.toArray(new jakarta.persistence.criteria.Predicate[0]));
                };
        return PageResult.of(
                issues.findAll(
                                spec,
                                ApiModels.page(
                                        page,
                                        size,
                                        Sort.by("position")
                                                .and(Sort.by("createdAt"))
                                                .and(Sort.by("id"))))
                        .map(i -> IssueView.of(i, p)));
    }

    @Transactional(readOnly = true)
    Map<IssueStatus, List<IssueView>> board(UUID projectId, UUID actor, UUID sprintId) {
        Project p = access.project(projectId, actor);
        if (sprintId != null) sameSprint(p, sprintId);
        Map<IssueStatus, List<IssueView>> board = new EnumMap<>(IssueStatus.class);
        for (IssueStatus status : IssueStatus.values()) board.put(status, new ArrayList<>());
        issues.findByProjectIdOrderByPositionAscCreatedAtAsc(projectId).stream()
                .filter(i -> sprintId == null || sprintId.equals(i.sprintId))
                .forEach(i -> board.get(i.status).add(IssueView.of(i, p)));
        return board;
    }

    IssueView update(UUID id, UUID actor, IssueUpdate request) {
        Issue i = access.issue(id, actor);
        Project p = projects.lock(i.projectId);
        entityManager.refresh(i);
        access.writableProject(p.id, actor);
        ApiModels.version(i, request.version());
        if (submissions.findFirstByIssueIdOrderByCreatedAtDescIdDesc(id)
                .filter(s -> s.status == SubmissionStatus.PENDING)
                .isPresent())
            throw error(
                    HttpStatus.CONFLICT,
                    "Review the pending submission before editing this issue.");
        assignee(p, request.assigneeId());
        sprint(p, request.sprintId(), i.sprintId);
        if (i.parentId != null
                && !Objects.equals(
                        issues.findById(i.parentId).orElseThrow().sprintId, request.sprintId()))
            throw error(HttpStatus.BAD_REQUEST, "Subtasks must use their parent's sprint.");
        UUID oldAssignee = i.assigneeId;
        i.title = request.title().strip();
        i.description = request.description();
        i.type = request.type();
        i.priority = request.priority();
        i.assigneeId = request.assigneeId();
        i.dueDate = request.dueDate();
        if (!Objects.equals(i.sprintId, request.sprintId())) {
            i.sprintId = request.sprintId();
            for (Issue child : issues.findByParentId(i.id)) child.sprintId = i.sprintId;
        }
        issues.flush();
        if (!Objects.equals(oldAssignee, i.assigneeId)) assigned(p, i, actor);
        notices.change(p.workspaceId, p.id, i.id, "issue.updated");
        return IssueView.of(i, p);
    }

    IssueView move(UUID id, UUID actor, MoveRequest request) {
        Issue i = access.issue(id, actor);
        Project p = projects.lock(i.projectId);
        entityManager.refresh(i);
        access.writableProject(p.id, actor);
        ApiModels.version(i, request.version());
        Optional<IssueSubmission> latestSubmission =
                submissions.findFirstByIssueIdOrderByCreatedAtDescIdDesc(id);
        if (latestSubmission.filter(s -> s.status == SubmissionStatus.PENDING).isPresent()
                && request.status() != IssueStatus.IN_REVIEW)
            throw error(
                    HttpStatus.CONFLICT,
                    "Review the pending submission before moving this issue.");
        if (request.status() == IssueStatus.IN_REVIEW
                && latestSubmission.filter(s -> s.status == SubmissionStatus.PENDING).isEmpty())
            throw error(HttpStatus.CONFLICT, "Submit a deliverable link before requesting review.");
        if (request.status() == IssueStatus.DONE
                && i.status != IssueStatus.DONE
                && i.assigneeId != null)
            throw error(
                    HttpStatus.CONFLICT,
                    "Assigned work must be completed by reviewing its submitted link.");
        if (request.status() == IssueStatus.DONE
                && issues.existsByParentIdAndStatusNot(id, IssueStatus.DONE))
            throw error(
                    HttpStatus.CONFLICT, "Complete every subtask before completing its parent.");
        if (i.parentId != null
                && request.status() != IssueStatus.DONE
                && issues.findById(i.parentId).orElseThrow().status == IssueStatus.DONE)
            throw error(HttpStatus.CONFLICT, "Reopen the parent first.");
        if (id.equals(request.beforeIssueId()))
            throw error(HttpStatus.BAD_REQUEST, "An issue cannot be placed before itself.");
        List<Issue> column =
                new ArrayList<>(
                        issues.findByProjectIdAndStatusOrderByPositionAscCreatedAtAsc(
                                p.id, request.status()));
        column.removeIf(it -> it.id.equals(id));
        int index = column.size();
        if (request.beforeIssueId() != null) {
            index = -1;
            for (int n = 0; n < column.size(); n++)
                if (column.get(n).id.equals(request.beforeIssueId())) {
                    index = n;
                    break;
                }
            if (index < 0)
                throw error(
                        HttpStatus.BAD_REQUEST,
                        "beforeIssueId must be in the target project and column.");
        }
        i.status = request.status();
        column.add(index, i);
        for (int n = 0; n < column.size(); n++) column.get(n).position = (n + 1L) * 1024;
        issues.flush();
        notices.change(p.workspaceId, p.id, i.id, "issue.moved");
        return IssueView.of(i, p);
    }

    void delete(UUID id, UUID actor, long version) {
        Issue i = access.issue(id, actor);
        Project p = projects.lock(i.projectId);
        entityManager.refresh(i);
        access.writableProject(p.id, actor);
        ApiModels.version(i, version);
        issues.delete(i);
        issues.flush();
        notices.change(p.workspaceId, p.id, id, "issue.deleted");
    }

    @Transactional(readOnly = true)
    Statistics statistics(UUID projectId, UUID actor, UUID sprintId) {
        access.project(projectId, actor);
        if (sprintId != null) sameSprint(access.project(projectId, actor), sprintId);
        List<Issue> rows =
                issues.findByProjectIdOrderByPositionAscCreatedAtAsc(projectId).stream()
                        .filter(i -> sprintId == null || sprintId.equals(i.sprintId))
                        .toList();
        Map<IssueStatus, Long> status = new EnumMap<>(IssueStatus.class);
        for (IssueStatus value : IssueStatus.values()) status.put(value, 0L);
        Map<Priority, Long> priority = new EnumMap<>(Priority.class);
        for (Priority value : Priority.values()) priority.put(value, 0L);
        for (Issue i : rows) {
            status.merge(i.status, 1L, Long::sum);
            priority.merge(i.priority, 1L, Long::sum);
        }
        long done = status.get(IssueStatus.DONE), canceled = status.get(IssueStatus.CANCELED);
        long overdue =
                rows.stream()
                        .filter(
                                i ->
                                        i.dueDate != null
                                                && i.dueDate.isBefore(
                                                        LocalDate.now(ZoneId.of("Asia/Bangkok")))
                                                && i.status != IssueStatus.DONE
                                                && i.status != IssueStatus.CANCELED)
                        .count();
        Map<UUID, Long> assignees =
                rows.stream()
                        .filter(i -> i.assigneeId != null)
                        .collect(Collectors.groupingBy(i -> i.assigneeId, Collectors.counting()));
        return new Statistics(
                rows.size(),
                done,
                canceled,
                overdue,
                rows.isEmpty() ? 0 : Math.round(done * 10000.0 / rows.size()) / 100.0,
                status,
                priority,
                assignees);
    }

    private void assignee(Project p, UUID id) {
        if (id == null) return;
        if (!users.existsByIdAndActiveTrue(id)
                || access.member(p.workspaceId, id).role == Role.VIEWER)
            throw error(
                    HttpStatus.BAD_REQUEST, "Assignee must be an active workspace contributor.");
    }

    private Sprint sameSprint(Project p, UUID id) {
        Sprint s = sprints.find(id);
        if (!s.projectId.equals(p.id))
            throw error(HttpStatus.BAD_REQUEST, "Sprint must belong to the same project.");
        return s;
    }

    private void sprint(Project p, UUID id, UUID current) {
        if (id == null) return;
        Sprint s = sameSprint(p, id);
        if (s.status == SprintStatus.COMPLETED && !id.equals(current))
            throw error(HttpStatus.CONFLICT, "New work cannot be added to a completed sprint.");
    }

    private void assigned(Project p, Issue i, UUID actor) {
        notices.notify(
                i.assigneeId,
                actor,
                p.workspaceId,
                i.id,
                "ISSUE_ASSIGNED",
                "You were assigned " + p.projectKey + "-" + i.issueNumber + ".");
    }
}
