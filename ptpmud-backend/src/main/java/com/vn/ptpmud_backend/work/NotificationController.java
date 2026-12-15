package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/v1/notifications")
public class NotificationController {
    final NotificationService service;

    NotificationController(NotificationService service) {
        this.service = service;
    }

    @GetMapping
    public PageResult<NotificationView> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "false") boolean unreadOnly,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return service.list(actor(jwt), unreadOnly, page, size);
    }

    @GetMapping("/unread-count")
    public Map<String, Long> unread(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("count", service.unread(actor(jwt)));
    }

    @PatchMapping("/{id}/read")
    public NotificationView read(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.read(id, actor(jwt));
    }

    @PatchMapping("/read-all")
    public Map<String, Integer> readAll(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("updated", service.readAll(actor(jwt)));
    }
}
