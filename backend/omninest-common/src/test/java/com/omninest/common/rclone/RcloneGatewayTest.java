package com.omninest.common.rclone;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.net.URI;
import org.junit.jupiter.api.Test;

/**
 * {@link RcloneGateway#buildServePath(String, String)} 路径编码与防穿越回归测试。
 */
class RcloneGatewayTest {

    @Test
    void buildServePathPercentEncodesBracketsAndSpecialPathCharsForValidUri() {
        String servePath = RcloneGateway.buildServePath("omni-1234", "中文 目录/Why? #1.mkv");

        assertTrue(servePath.startsWith("/%5Bomni-1234:%5D/"));
        assertEquals(
                "/%5Bomni-1234:%5D/%E4%B8%AD%E6%96%87%20%E7%9B%AE%E5%BD%95/Why%3F%20%231.mkv",
                servePath
        );
        URI uri = URI.create("http://rclone-serve:5572" + servePath);
        assertEquals("/[omni-1234:]/中文 目录/Why? #1.mkv", uri.getPath());
    }

    @Test
    void buildServePathRejectsInvalidRemoteNameAndTraversalSegments() {
        assertThrows(IllegalArgumentException.class, () -> RcloneGateway.buildServePath("", "a.mkv"));
        assertThrows(IllegalArgumentException.class, () -> RcloneGateway.buildServePath("bad:name", "a.mkv"));
        assertThrows(IllegalArgumentException.class, () -> RcloneGateway.buildServePath("../escape", "a.mkv"));
        assertThrows(IllegalArgumentException.class, () -> RcloneGateway.buildServePath("omni-1", "a/../secret.mkv"));
    }
}
