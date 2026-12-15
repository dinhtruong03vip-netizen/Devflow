package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.LockModeType;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.util.*;

interface WorkspaceRepository extends JpaRepository<Workspace, UUID> {
    @Query(
            "select w from Workspace w where w.id in (select m.workspaceId from WorkspaceMember m"
                + " where m.userId=:userId)")
    Page<Workspace> findForUser(@Param("userId") UUID userId, Pageable pageable);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select w from Workspace w where w.id=:id")
    Optional<Workspace> lockById(@Param("id") UUID id);
}
