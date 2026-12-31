package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderOpdsToken;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * OPDS 独立应用令牌仓储。
 *
 * @author OmniNest
 */
public interface ReaderOpdsTokenRepository extends JpaRepository<ReaderOpdsToken, UUID> {

    List<ReaderOpdsToken> findByOwnerUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(UUID ownerUserId);

    List<ReaderOpdsToken> findByOwnerUserIdAndTokenPrefixAndRevokedAtIsNull(UUID ownerUserId, String tokenPrefix);

    Optional<ReaderOpdsToken> findByIdAndOwnerUserId(UUID id, UUID ownerUserId);
}
