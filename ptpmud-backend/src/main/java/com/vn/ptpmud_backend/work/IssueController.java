package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;
import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.validation.Valid;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/v1")
public class IssueController {
    final IssueService service;

    IssueController(IssueService service) {
        this.service = service;
    }

    @PostMapping("/projects/{projectId}/issues")
    @ResponseStatus(HttpStatus.CREATED)
    public IssueView create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID projectId,
            @Valid @RequestBody IssueRequest request) {
        return service.create(projectId, actor(jwt), request);
    }

    @GetMapping("/projects/{projectId}/issues")
    public PageResult<IssueView> list(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID projectId,
            @RequestParam(required = false) IssueStatus status,
            @RequestParam(required = false) Priority priority,
            @RequestParam(required = false) UUID assigneeId,
            @RequestParam(required = false) UUID sprintId,
            @RequestParam(required = false) String search,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return service.list(
                projectId, actor(jwt), status, priority, assigneeId, sprintId, search, page, size);
    }

    @GetMapping("/projects/{projectId}/board")
    public Map<IssueStatus, List<IssueView>> board(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID projectId,
            @RequestParam(required = false) UUID sprintId) {
        return service.board(projectId, actor(jwt), sprintId);
    }

    @GetMapping("/projects/{projectId}/statistics")
    public Statistics statistics(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID projectId,
            @RequestParam(required = false) UUID sprintId) {
        return service.statistics(projectId, actor(jwt), sprintId);
    }

    @GetMapping("/issues/{id}")
    public IssueView get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.get(id, actor(jwt));
    }

    @GetMapping("/issues/{id}/subtasks")
    public List<IssueView> subtasks(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.subtasks(id, actor(jwt));
    }

    @PutMapping("/issues/{id}")
    public IssueView update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody IssueUpdate request) {
        return service.update(id, actor(jwt), request);
    }

    @PostMapping("/issues/{id}/move")
    public IssueView move(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody MoveRequest request) {
        return service.move(id, actor(jwt), request);
    }

    @DeleteMapping("/issues/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam long version) {
        service.delete(id, actor(jwt), version);
    }
}
