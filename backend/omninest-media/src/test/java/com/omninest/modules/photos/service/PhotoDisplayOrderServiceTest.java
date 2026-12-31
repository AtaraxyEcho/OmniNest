package com.omninest.modules.photos.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.photos.domain.PhotoDisplayOrder;
import com.omninest.modules.photos.repository.PhotoDisplayOrderRepository;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;

class PhotoDisplayOrderServiceTest {

    private final PhotoDisplayOrderRepository repository = mock(PhotoDisplayOrderRepository.class);
    private final PhotoDisplayOrderService service = new PhotoDisplayOrderService(repository);

    @Test
    void listDisplayOrdersPreservesRecordOrderAndEmptyListSemantics() {
        UUID ownerId = UUID.randomUUID();
        UUID firstPhotoId = UUID.randomUUID();
        UUID secondPhotoId = UUID.randomUUID();
        PhotoDisplayOrder favorites = order("favorites", new ArrayList<>(List.of(firstPhotoId, secondPhotoId)));
        PhotoDisplayOrder timeline = order("timeline", null);
        when(repository.findByOwnerUserIdOrderByUpdatedAtDesc(eq(ownerId), any(Pageable.class)))
                .thenReturn(List.of(favorites, timeline));

        Map<String, List<UUID>> result = service.listDisplayOrders(ownerId);

        assertThat(result.keySet()).containsExactly("favorites", "timeline");
        assertThat(result.get("favorites")).containsExactly(firstPhotoId, secondPhotoId);
        assertThat(result.get("timeline")).isEmpty();
        assertThatThrowsUnsupported(result.get("favorites"));
        assertThatThrowsUnsupported(result.get("timeline"));
    }

    @Test
    void saveDisplayOrderKeepsIndependentTransactionRetrySemantics() {
        UUID ownerId = UUID.randomUUID();
        UUID photoId = UUID.randomUUID();
        List<UUID> photoIds = List.of(photoId);
        PhotoDisplayOrder record = order("favorites", new ArrayList<>());
        when(repository.findByOwnerUserIdAndContextKey(ownerId, "favorites"))
                .thenReturn(Optional.of(record));

        assertThat(service.saveDisplayOrder(ownerId, "favorites", photoIds)).isSameAs(photoIds);
        assertThat(record.getOrderedPhotoIds()).containsExactly(photoId);
        verify(repository).saveAndFlush(record);
    }

    @Test
    void deleteDisplayOrderFlushesInsideItsOwnTransaction() {
        UUID ownerId = UUID.randomUUID();

        service.deleteDisplayOrder(ownerId, "favorites");

        verify(repository).deleteByOwnerUserIdAndContextKey(ownerId, "favorites");
        verify(repository).flush();
    }

    private PhotoDisplayOrder order(String contextKey, List<UUID> photoIds) {
        PhotoDisplayOrder record = new PhotoDisplayOrder();
        record.setContextKey(contextKey);
        record.setOrderedPhotoIds(photoIds);
        return record;
    }

    private void assertThatThrowsUnsupported(List<UUID> values) {
        assertThatThrownBy(() -> values.add(UUID.randomUUID()))
                .isInstanceOf(UnsupportedOperationException.class);
    }
}
