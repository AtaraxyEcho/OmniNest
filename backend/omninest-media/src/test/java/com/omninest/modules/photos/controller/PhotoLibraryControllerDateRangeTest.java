package com.omninest.modules.photos.controller;

import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.ClientIpResolver;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.FreshAdminActorVerifier;
import com.omninest.modules.photos.dto.GroupBy;
import com.omninest.modules.photos.service.GeoDatasetService;
import com.omninest.modules.photos.service.PhotoAdminService;
import com.omninest.modules.photos.service.PhotoAiTaskService;
import com.omninest.modules.photos.service.PhotoAlbumService;
import com.omninest.modules.photos.service.PhotoBatchService;
import com.omninest.modules.photos.service.PhotoDisplayOrderService;
import com.omninest.modules.photos.service.PhotoEditService;
import com.omninest.modules.photos.service.PhotoLibraryService;
import com.omninest.modules.photos.service.PhotoMotionRescanService;
import com.omninest.modules.photos.service.PhotoRelationService;
import com.omninest.modules.photos.service.PhotosRuntimeConfigService;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Page;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

class PhotoLibraryControllerDateRangeTest {

    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");

    @Test
    void bindsIsoDateRangeToGroupAndLocationQueries() throws Exception {
        PhotoLibraryService libraryService = mock(PhotoLibraryService.class);
        CurrentUserContext currentUserContext = mock(CurrentUserContext.class);
        when(currentUserContext.requireCurrentUserId()).thenReturn(OWNER_ID);
        LocalDate start = LocalDate.of(2026, 11, 1);
        LocalDate end = LocalDate.of(2026, 11, 2);
        when(libraryService.groupByPage(OWNER_ID, GroupBy.LOCATION, 0, 50, start, end))
                .thenReturn(Page.empty());
        when(libraryService.listLocationPage(OWNER_ID, "Bern", 0, 50, start, end))
                .thenReturn(Page.empty());

        PhotoLibraryController controller = new PhotoLibraryController(
                libraryService,
                mock(PhotoAlbumService.class),
                mock(PhotoDisplayOrderService.class),
                mock(PhotoAdminService.class),
                mock(PhotoBatchService.class),
                mock(PhotoEditService.class),
                mock(GeoDatasetService.class),
                mock(PhotoAiTaskService.class),
                mock(PhotosRuntimeConfigService.class),
                mock(PhotoRelationService.class),
                mock(PhotoMotionRescanService.class),
                currentUserContext,
                mock(ClientIpResolver.class),
                mock(RateLimitService.class),
                mock(FreshAdminActorVerifier.class),
                mock(AdminAuditRecorder.class)
        );
        MockMvc mvc = MockMvcBuilders.standaloneSetup(controller).build();

        mvc.perform(get("/api/v1/photos/groups/page")
                        .param("by", "LOCATION")
                        .param("startDate", "2026-11-01")
                        .param("endDate", "2026-11-02"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/photos/locations/page")
                        .param("location", "Bern")
                        .param("startDate", "2026-11-01")
                        .param("endDate", "2026-11-02"))
                .andExpect(status().isOk());

        verify(libraryService).groupByPage(OWNER_ID, GroupBy.LOCATION, 0, 50, start, end);
        verify(libraryService).listLocationPage(OWNER_ID, "Bern", 0, 50, start, end);
    }
}
