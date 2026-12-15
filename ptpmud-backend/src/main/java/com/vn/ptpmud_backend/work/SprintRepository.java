package com.vn.ptpmud_backend.work;

import static com.vn.ptpmud_backend.work.Types.*;

import org.springframework.data.domain.*;
import org.springframework.data.jpa.repository.*;

import java.util.*;

interface SprintRepository extends JpaRepository<Sprint, UUID> {
    List<Sprint> findByProjectIdOrderByStartDateDesc(UUID projectId);

    boolean existsByProjectIdAndStatus(UUID projectId, SprintStatus status);
}
