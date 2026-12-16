package com.vn.ptpmud_backend.work;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

interface IssueSubmissionRepository extends JpaRepository<IssueSubmission, UUID> {
    List<IssueSubmission> findByIssueIdOrderByCreatedAtDescIdDesc(UUID issueId);

    Optional<IssueSubmission> findFirstByIssueIdOrderByCreatedAtDescIdDesc(UUID issueId);
}
