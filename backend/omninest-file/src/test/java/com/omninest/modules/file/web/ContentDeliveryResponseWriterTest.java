package com.omninest.modules.file.web;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.omninest.common.security.ClientIpResolver;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import jakarta.servlet.http.HttpServletRequest;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * {@link ContentDeliveryResponseWriter} 交付协议与安全边界回归测试。
 */
class ContentDeliveryResponseWriterTest {

    @Test
    void isHttpsOnlyTrustsForwardedProtoFromTrustedProxy() {
        ClientIpResolver resolver = mock(ClientIpResolver.class);
        when(resolver.isTrustedProxy("10.0.0.1")).thenReturn(true);
        when(resolver.isTrustedProxy("203.0.113.9")).thenReturn(false);
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter(resolver);

        MockHttpServletRequest spoofed = new MockHttpServletRequest();
        spoofed.setRemoteAddr("203.0.113.9");
        spoofed.addHeader("X-Forwarded-Proto", "https");
        assertFalse(writer.isHttps(spoofed));

        MockHttpServletRequest trusted = new MockHttpServletRequest();
        trusted.setRemoteAddr("10.0.0.1");
        trusted.addHeader("X-Forwarded-Proto", "http, https");
        assertTrue(writer.isHttps(trusted));
    }

    @Test
    void headOnRedirectUrlAndInternalAccelRespondsDirectlyWithoutUpstreamFetch() {
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter();
        MockHttpServletRequest headRequest = new MockHttpServletRequest("HEAD", "/content");

        MediaDeliveryTarget.RedirectUrl redirect = new MediaDeliveryTarget.RedirectUrl(
                URI.create("https://s3.example.com/bucket/video.mp4?X-Amz-Signature=abc"),
                Instant.now().plusSeconds(1800),
                "video.mp4",
                "video/mp4",
                1024L
        );
        ResponseEntity<Object> redirectHead = writer.write(redirect, headRequest, false);
        assertEquals(HttpStatus.OK, redirectHead.getStatusCode());
        assertNull(redirectHead.getHeaders().getLocation());
        assertEquals(1024L, redirectHead.getHeaders().getContentLength());

        MediaDeliveryTarget.InternalAccel accel = new MediaDeliveryTarget.InternalAccel(
                "/_internal/rclone/%5Bomni-1:%5D/movie.mkv",
                "movie.mkv",
                2048L,
                "video/x-matroska",
                "etag-1"
        );
        ResponseEntity<Object> accelHead = writer.write(accel, headRequest, false);
        assertEquals(HttpStatus.OK, accelHead.getStatusCode());
        assertNull(accelHead.getHeaders().getFirst("X-Accel-Redirect"));
        assertEquals(2048L, accelHead.getHeaders().getContentLength());
    }

    @Test
    void zeroByteInternalAccelBypassesNginxSliceAndRejectsRangeWith416() {
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter();
        MediaDeliveryTarget.InternalAccel emptyAccel = new MediaDeliveryTarget.InternalAccel(
                "/_internal/rclone/%5Bomni-1:%5D/empty.txt",
                "empty.txt",
                0L,
                "text/plain",
                "etag-empty"
        );

        MockHttpServletRequest getRequest = new MockHttpServletRequest("GET", "/content");
        ResponseEntity<Object> getEmpty = writer.write(emptyAccel, getRequest, false);
        assertEquals(HttpStatus.OK, getEmpty.getStatusCode());
        assertNull(getEmpty.getHeaders().getFirst("X-Accel-Redirect"));
        assertEquals(0L, getEmpty.getHeaders().getContentLength());

        MockHttpServletRequest rangeRequest = new MockHttpServletRequest("GET", "/content");
        rangeRequest.addHeader(HttpHeaders.RANGE, "bytes=0-0");
        ResponseEntity<Object> rangeEmpty = writer.write(emptyAccel, rangeRequest, false);
        assertEquals(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE, rangeEmpty.getStatusCode());
        assertEquals("bytes */0", rangeEmpty.getHeaders().getFirst(HttpHeaders.CONTENT_RANGE));
    }

    @Test
    void localResourceSupportsHttpRangeSeeking(@TempDir Path tempDir) throws Exception {
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter();
        byte[] payload = "0123456789".getBytes(StandardCharsets.UTF_8);
        MediaDeliveryTarget.LocalResource local = new MediaDeliveryTarget.LocalResource(
                new ByteArrayResource(payload),
                "clip.mp4",
                payload.length,
                "video/mp4"
        );

        MockHttpServletRequest rangeRequest = new MockHttpServletRequest("GET", "/content");
        rangeRequest.addHeader(HttpHeaders.RANGE, "bytes=2-5");
        ResponseEntity<Object> partial = writer.write(local, rangeRequest, false);
        assertEquals(HttpStatus.PARTIAL_CONTENT, partial.getStatusCode());
        assertEquals("bytes 2-5/10", partial.getHeaders().getFirst(HttpHeaders.CONTENT_RANGE));
        assertEquals(4L, partial.getHeaders().getContentLength());
        Resource body = assertInstanceOf(Resource.class, partial.getBody());
        try (InputStream in = body.getInputStream()) {
            assertArrayEquals("2345".getBytes(StandardCharsets.UTF_8), in.readAllBytes());
        }

        // RFC 9110 §14.2：非 bytes= 单位 Range 忽略并返回 200 OK。
        MockHttpServletRequest unknownUnitRequest = new MockHttpServletRequest("GET", "/content");
        unknownUnitRequest.addHeader(HttpHeaders.RANGE, "items=0-5");
        ResponseEntity<Object> fullFallback = writer.write(local, unknownUnitRequest, false);
        assertEquals(HttpStatus.OK, fullFallback.getStatusCode());
        assertEquals(10L, fullFallback.getHeaders().getContentLength());

        // 经完整 Spring MVC 转换器链路回归 ResponseEntity<Object> + FileSystemResource Range 请求，
        // 防止退回 ResourceRegion 导致 Spring MVC 7 抛 HttpMessageNotWritableException (500)。
        Path file = tempDir.resolve("sample.mp4");
        Files.write(file, payload);
        MediaDeliveryTarget.LocalResource diskLocal = new MediaDeliveryTarget.LocalResource(
                new FileSystemResource(file),
                "sample.mp4",
                payload.length,
                "video/mp4"
        );
        MockMvc mockMvc = MockMvcBuilders.standaloneSetup(new LocalRangeProbeController(writer, diskLocal)).build();
        mockMvc.perform(get("/probe/local").header(HttpHeaders.RANGE, "bytes=2-5"))
                .andExpect(status().isPartialContent())
                .andExpect(header().string(HttpHeaders.CONTENT_RANGE, "bytes 2-5/10"))
                .andExpect(header().longValue(HttpHeaders.CONTENT_LENGTH, 4L))
                .andExpect(content().bytes("2345".getBytes(StandardCharsets.UTF_8)));
    }

    @RestController
    private static final class LocalRangeProbeController {
        private final ContentDeliveryResponseWriter writer;
        private final MediaDeliveryTarget.LocalResource target;

        private LocalRangeProbeController(
                ContentDeliveryResponseWriter writer,
                MediaDeliveryTarget.LocalResource target
        ) {
            this.writer = writer;
            this.target = target;
        }

        @GetMapping("/probe/local")
        ResponseEntity<Object> content(HttpServletRequest request) {
            return writer.write(target, request, false);
        }
    }

    @Test
    void streamRangeCapsHugeExplicitRangeAtSixteenMibAndRejectsZeroByteRange() {
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter();
        AtomicLong requestedLength = new AtomicLong(-1L);
        long totalSize = 512L * 1024L * 1024L;
        MediaDeliveryTarget.StreamRange streamTarget = new MediaDeliveryTarget.StreamRange(
                (offset, length) -> {
                    requestedLength.set(length);
                    return Optional.of(new FileContentRange(
                            new ByteArrayInputStream(new byte[16]),
                            totalSize
                    ));
                },
                "big.mp4",
                totalSize,
                "video/mp4",
                "etag-s"
        );

        MockHttpServletRequest hugeRangeRequest = new MockHttpServletRequest("GET", "/content");
        hugeRangeRequest.addHeader(HttpHeaders.RANGE, "bytes=0-536870911");
        ResponseEntity<Object> partial = writer.write(streamTarget, hugeRangeRequest, false);
        assertEquals(HttpStatus.PARTIAL_CONTENT, partial.getStatusCode());
        assertInstanceOf(InputStreamResource.class, partial.getBody());
        assertEquals(ContentDeliveryResponseWriter.MAX_OPEN_ENDED_CHUNK_BYTES, requestedLength.get());
        assertEquals(
                "bytes 0-" + (ContentDeliveryResponseWriter.MAX_OPEN_ENDED_CHUNK_BYTES - 1L) + "/" + totalSize,
                partial.getHeaders().getFirst(HttpHeaders.CONTENT_RANGE)
        );

        MediaDeliveryTarget.StreamRange emptyTarget = new MediaDeliveryTarget.StreamRange(
                (offset, length) -> Optional.of(new FileContentRange(
                        new ByteArrayInputStream(new byte[0]), 0L)),
                "zero.txt",
                0L,
                "text/plain",
                null
        );
        MockHttpServletRequest emptyRangeRequest = new MockHttpServletRequest("GET", "/content");
        emptyRangeRequest.addHeader(HttpHeaders.RANGE, "bytes=0-10");
        ResponseEntity<Object> emptyRange = writer.write(emptyTarget, emptyRangeRequest, false);
        assertEquals(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE, emptyRange.getStatusCode());
    }

    @Test
    void streamRangeReturnsInputStreamResourceWithBoundedRead() throws IOException {
        ContentDeliveryResponseWriter writer = new ContentDeliveryResponseWriter();
        byte[] payload = "0123456789ABCDEF".getBytes(StandardCharsets.UTF_8);
        MediaDeliveryTarget.StreamRange streamTarget = new MediaDeliveryTarget.StreamRange(
                (offset, length) -> Optional.of(new FileContentRange(
                        new ByteArrayInputStream(payload), payload.length)),
                "sample.txt",
                payload.length,
                "text/plain; charset=utf-8",
                "etag-txt"
        );

        MockHttpServletRequest rangeRequest = new MockHttpServletRequest("GET", "/content");
        rangeRequest.addHeader(HttpHeaders.RANGE, "bytes=0-3");
        ResponseEntity<Object> partial = writer.write(streamTarget, rangeRequest, false);
        assertEquals(HttpStatus.PARTIAL_CONTENT, partial.getStatusCode());
        InputStreamResource resource = assertInstanceOf(InputStreamResource.class, partial.getBody());
        try (var input = resource.getInputStream()) {
            assertEquals("0123", new String(input.readAllBytes(), StandardCharsets.UTF_8));
        }
    }
}
