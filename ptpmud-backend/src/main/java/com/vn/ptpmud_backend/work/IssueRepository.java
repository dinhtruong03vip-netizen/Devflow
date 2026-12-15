package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.*;

interface IssueRepository extends JpaRepository<Issue, UUID>, JpaSpecificationExecutor<Issue> {
    List<Issue> findByDueDateLessThanEqualAndStatusNotInAndAssigneeIdIsNotNull(
            java.time.LocalDate date, java.util.Collection<IssueStatus> statuses);

    @Modifying
    @Query(
            "update Issue i set i.assigneeId=null, i.version=i.version+1, i.updatedAt=:now where"
                + " i.assigneeId=:userId and i.projectId in (select p.id from Project p where"
                + " p.workspaceId=:workspaceId)")
    int unassignFromWorkspace(
            @Param("workspaceId") UUID workspaceId,
            @Param("userId") UUID userId,
            @Param("now") Instant now);

    List<Issue> findByProjectIdOrderByPositionAscCreatedAtAsc(UUID projectId);

    List<Issue> findByProjectIdAndStatusOrderByPositionAscCreatedAtAsc(
            UUID projectId, IssueStatus status);

    List<Issue> findByParentId(UUID parentId);

    List<Issue> findBySprintId(UUID sprintId);

    boolean existsByParentIdAndStatusNot(UUID parentId, IssueStatus status);

    long countByProjectIdAndStatus(UUID projectId, IssueStatus status);
}
