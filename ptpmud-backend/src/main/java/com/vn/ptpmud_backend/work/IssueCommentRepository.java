package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;

import java.util.*;

interface IssueCommentRepository extends JpaRepository<IssueComment, UUID> {
    Page<IssueComment> findByIssueId(UUID issueId, Pageable pageable);
}
