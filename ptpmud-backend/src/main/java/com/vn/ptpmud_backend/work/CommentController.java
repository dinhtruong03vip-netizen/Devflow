package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import jakarta.validation.Valid;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
public class CommentController {
    final CommentService service;

    CommentController(CommentService service) {
        this.service = service;
    }

    @GetMapping("/issues/{issueId}/comments")
    public PageResult<CommentView> list(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID issueId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return service.list(issueId, actor(jwt), page, size);
    }

    @PostMapping("/issues/{issueId}/comments")
    @ResponseStatus(HttpStatus.CREATED)
    public CommentView create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID issueId,
            @Valid @RequestBody CommentRequest request) {
        return service.create(issueId, actor(jwt), request);
    }

    @PutMapping("/comments/{id}")
    public CommentView update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CommentUpdate request) {
        return service.update(id, actor(jwt), request);
    }

    @DeleteMapping("/comments/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam long version) {
        service.delete(id, actor(jwt), version);
    }
}
