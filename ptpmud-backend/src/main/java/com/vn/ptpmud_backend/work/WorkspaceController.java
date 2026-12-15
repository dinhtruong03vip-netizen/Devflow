package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import jakarta.validation.Valid;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/v1/workspaces")
public class WorkspaceController {
    final WorkspaceService service;

    WorkspaceController(WorkspaceService service) {
        this.service = service;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public WorkspaceView create(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody WorkspaceRequest request) {
        return service.create(actor(jwt), request);
    }

    @GetMapping
    public PageResult<WorkspaceView> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return service.list(actor(jwt), page, size);
    }

    @GetMapping("/{id}")
    public WorkspaceView get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.get(id, actor(jwt));
    }

    @PutMapping("/{id}")
    public WorkspaceView update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody WorkspaceUpdate request) {
        return service.update(id, actor(jwt), request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.delete(id, actor(jwt));
    }

    @GetMapping("/{id}/members")
    public List<MemberView> members(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.members(id, actor(jwt));
    }

    @PostMapping("/{id}/members")
    @ResponseStatus(HttpStatus.CREATED)
    public MemberView add(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody MemberRequest request) {
        return service.add(id, actor(jwt), request);
    }

    @PutMapping("/{id}/members/{userId}")
    public MemberView role(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @PathVariable UUID userId,
            @Valid @RequestBody RoleRequest request) {
        return service.role(id, actor(jwt), userId, request);
    }

    @DeleteMapping("/{id}/members/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void remove(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID userId) {
        service.remove(id, actor(jwt), userId);
    }

    @PutMapping("/{id}/owner")
    public WorkspaceView owner(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody OwnerRequest request) {
        return service.transfer(id, actor(jwt), request);
    }
}
