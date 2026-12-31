package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderReadingGoal;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * 个人阅读目标仓储。
 */
public interface ReaderReadingGoalRepository extends JpaRepository<ReaderReadingGoal, UUID> {

    Optional<ReaderReadingGoal> findByOwnerUserId(UUID ownerUserId);
}
