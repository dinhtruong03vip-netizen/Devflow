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
public class ProjectController {
    final ProjectService service;

    ProjectController(ProjectService service) {
        this.service = service;
    }

    @PostMapping("/workspaces/{workspaceId}/projects")
    @ResponseStatus(HttpStatus.CREATED)
    public ProjectView create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID workspaceId,
            @Valid @RequestBody ProjectRequest request) {
        return service.create(workspaceId, actor(jwt), request);
    }

    @GetMapping("/workspaces/{workspaceId}/projects")
    public PageResult<ProjectView> list(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID workspaceId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return service.list(workspaceId, actor(jwt), page, size);
    }

    @GetMapping("/projects/{id}")
    public ProjectView get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.get(id, actor(jwt));
    }

    @PutMapping("/projects/{id}")
    public ProjectView update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ProjectUpdate request) {
        return service.update(id, actor(jwt), request);
    }

    @DeleteMapping("/projects/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.delete(id, actor(jwt));
    }
}
