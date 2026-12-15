package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import jakarta.validation.Valid;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.*;

@RestController
@RequestMapping("/api/v1")
public class SprintController {
    final SprintService service;

    SprintController(SprintService service) {
        this.service = service;
    }

    @PostMapping("/projects/{projectId}/sprints")
    @ResponseStatus(HttpStatus.CREATED)
    public SprintView create(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID projectId,
            @Valid @RequestBody SprintRequest request) {
        return service.create(projectId, actor(jwt), request);
    }

    @GetMapping("/projects/{projectId}/sprints")
    public List<SprintView> list(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID projectId) {
        return service.list(projectId, actor(jwt));
    }

    @GetMapping("/sprints/{id}")
    public SprintView get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.get(id, actor(jwt));
    }

    @PutMapping("/sprints/{id}")
    public SprintView update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody SprintUpdate request) {
        return service.update(id, actor(jwt), request);
    }

    @PostMapping("/sprints/{id}/start")
    public SprintView start(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody VersionRequest request) {
        return service.start(id, actor(jwt), request);
    }

    @PostMapping("/sprints/{id}/complete")
    public SprintView complete(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody VersionRequest request) {
        return service.complete(id, actor(jwt), request);
    }

    @DeleteMapping("/sprints/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.delete(id, actor(jwt));
    }
}
