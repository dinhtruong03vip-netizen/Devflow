package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.AccessControl.error;
import static com.vn.ptpmud_backend.work.ApiModels.*;

import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
@Transactional
class NotificationService {
    final NotificationRepository notifications;
    final ApplicationEventPublisher events;

    NotificationService(NotificationRepository notifications, ApplicationEventPublisher events) {
        this.notifications = notifications;
        this.events = events;
    }

    void notify(
            UUID userId,
            UUID actorId,
            UUID workspaceId,
            UUID issueId,
            String type,
            String message) {
        if (userId == null || userId.equals(actorId)) return;
        Notification n = new Notification();
        n.userId = userId;
        n.workspaceId = workspaceId;
        n.issueId = issueId;
        n.type = type;
        n.message = message;
        notifications.saveAndFlush(n);
        events.publishEvent(new DomainEvents.Notice(userId, NotificationView.of(n)));
    }

    void change(UUID workspaceId, UUID projectId, UUID issueId, String type) {
        events.publishEvent(new DomainEvents.Change(workspaceId, projectId, issueId, type));
    }

    void workspaceDeleted(UUID workspaceId, java.util.List<UUID> recipients) {
        events.publishEvent(new DomainEvents.Removed(workspaceId, recipients));
    }

    @Transactional(readOnly = true)
    PageResult<NotificationView> list(UUID userId, boolean unread, int page, int size) {
        var pageable =
                ApiModels.page(
                        page, size, Sort.by(Sort.Direction.DESC, "createdAt").and(Sort.by("id")));
        return PageResult.of(
                (unread
                                ? notifications.findByUserIdAndReadFalse(userId, pageable)
                                : notifications.findByUserId(userId, pageable))
                        .map(NotificationView::of));
    }

    @Transactional(readOnly = true)
    long unread(UUID userId) {
        return notifications.countByUserIdAndReadFalse(userId);
    }

    NotificationView read(UUID id, UUID userId) {
        Notification n =
                notifications
                        .findById(id)
                        .filter(it -> it.userId.equals(userId))
                        .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Notification not found."));
        n.read = true;
        notifications.flush();
        return NotificationView.of(n);
    }

    int readAll(UUID userId) {
        return notifications.markAllRead(userId, Instant.now());
    }
}
