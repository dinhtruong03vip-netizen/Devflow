package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import jakarta.persistence.LockModeType;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;

import java.util.*;

interface ProjectRepository extends JpaRepository<Project, UUID> {
    Page<Project> findByWorkspaceId(UUID workspaceId, Pageable pageable);

    boolean existsByWorkspaceIdAndProjectKey(UUID workspaceId, String projectKey);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Project p where p.id=:id")
    Optional<Project> lockById(@Param("id") UUID id);
}
