package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.ApiModels.*;

import jakarta.validation.Valid;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/issues/{issueId}/submissions")
public class IssueSubmissionController {
    final IssueSubmissionService service;

    IssueSubmissionController(IssueSubmissionService service) {
        this.service = service;
    }

    @GetMapping
    public List<SubmissionView> list(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID issueId) {
        return service.list(issueId, actor(jwt));
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public SubmissionView submit(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID issueId,
            @Valid @RequestBody SubmissionRequest request) {
        return service.submit(issueId, actor(jwt), request);
    }

    @PostMapping("/{submissionId}/review")
    public SubmissionView review(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID issueId,
            @PathVariable UUID submissionId,
            @Valid @RequestBody ReviewRequest request) {
        return service.review(issueId, submissionId, actor(jwt), request);
    }
}
