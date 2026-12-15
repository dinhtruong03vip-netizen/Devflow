package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;

@Service
@Transactional
class CommentService {
    final IssueCommentRepository comments;
    final AccessControl access;
    final NotificationService notices;

    CommentService(
            IssueCommentRepository comments, AccessControl access, NotificationService notices) {
        this.comments = comments;
        this.access = access;
        this.notices = notices;
    }

    @Transactional(readOnly = true)
    PageResult<CommentView> list(UUID issueId, UUID actor, int page, int size) {
        access.issue(issueId, actor);
        return PageResult.of(
                comments.findByIssueId(
                                issueId,
                                ApiModels.page(page, size, Sort.by("createdAt").and(Sort.by("id"))))
                        .map(CommentView::of));
    }

    CommentView create(UUID issueId, UUID actor, CommentRequest request) {
        Issue i = access.issue(issueId, actor);
        Project p = access.writableProject(i.projectId, actor);
        IssueComment c = new IssueComment();
        c.issueId = i.id;
        c.authorId = actor;
        c.body = request.body().strip();
        comments.saveAndFlush(c);
        Set<UUID> recipients = new HashSet<>();
        recipients.add(i.createdBy);
        if (i.assigneeId != null) recipients.add(i.assigneeId);
        for (UUID recipient : recipients)
            if (access.members.findByWorkspaceIdAndUserId(p.workspaceId, recipient).isPresent())
                notices.notify(
                        recipient,
                        actor,
                        p.workspaceId,
                        i.id,
                        "ISSUE_COMMENTED",
                        "New comment on " + p.projectKey + "-" + i.issueNumber + ".");
        notices.change(p.workspaceId, p.id, i.id, "comment.created");
        return CommentView.of(c);
    }

    CommentView update(UUID id, UUID actor, CommentUpdate request) {
        IssueComment c = find(id);
        Issue i = access.issue(c.issueId, actor);
        Project p = access.writableProject(i.projectId, actor);
        editable(c, p, actor);
        ApiModels.version(c, request.version());
        c.body = request.body().strip();
        comments.flush();
        notices.change(p.workspaceId, p.id, i.id, "comment.updated");
        return CommentView.of(c);
    }

    void delete(UUID id, UUID actor, long version) {
        IssueComment c = find(id);
        Issue i = access.issue(c.issueId, actor);
        Project p = access.writableProject(i.projectId, actor);
        editable(c, p, actor);
        ApiModels.version(c, version);
        comments.delete(c);
        comments.flush();
        notices.change(p.workspaceId, p.id, i.id, "comment.deleted");
    }

    private IssueComment find(UUID id) {
        return comments.findById(id)
                .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Comment not found."));
    }

    private void editable(IssueComment c, Project p, UUID actor) {
        Role role = access.member(p.workspaceId, actor).role;
        if (!c.authorId.equals(actor) && role != Role.OWNER && role != Role.ADMIN)
            throw error(
                    HttpStatus.FORBIDDEN,
                    "Only the author or workspace managers can change this comment.");
    }
}
