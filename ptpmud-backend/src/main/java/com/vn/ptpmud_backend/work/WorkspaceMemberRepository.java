package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.util.*;

interface WorkspaceMemberRepository extends JpaRepository<WorkspaceMember, UUID> {
    Optional<WorkspaceMember> findByWorkspaceIdAndUserId(UUID workspaceId, UUID userId);

    List<WorkspaceMember> findByWorkspaceIdOrderByCreatedAtAsc(UUID workspaceId);

    @Query("select m.userId from WorkspaceMember m where m.workspaceId=:workspaceId")
    List<UUID> userIds(@Param("workspaceId") UUID workspaceId);
}
