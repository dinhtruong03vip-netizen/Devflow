package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import java.util.UUID;

final class DomainEvents {
    private DomainEvents() {}

    record Change(UUID workspaceId, UUID projectId, UUID issueId, String type) {}

    record Notice(UUID userId, NotificationView notification) {}

    record Removed(UUID workspaceId, java.util.List<UUID> recipients) {}
}
