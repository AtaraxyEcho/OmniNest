package com.omninest.common.security;

import static org.assertj.core.api.Assertions.assertThat;

import com.omninest.common.security.ClamAvScanner.ScanResult;
import com.omninest.common.security.ClamAvScanner.Status;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Socket;
import java.net.SocketAddress;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import org.junit.jupiter.api.Test;

/**
 * ClamAV 流式扫描协议测试。
 *
 * @author OmniNest
 */
class ClamAvScannerTest {

    @Test
    void shouldSendChunkedRequestAndParseCleanResponse() {
        byte[] content = new byte[5000];
        Arrays.fill(content, (byte) 7);
        MockSocket socket = new MockSocket("stream: OK\0".getBytes(StandardCharsets.UTF_8));
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                new ByteArrayInputStream(content),
                "localhost",
                3310,
                5000
        );

        assertThat(result.status()).isEqualTo(Status.CLEAN);
        assertThat(result.isClean()).isTrue();
        assertThat(socket.connectTimeout()).isEqualTo(5000);
        assertChunkedRequest(socket.requestBytes(), content);
    }

    @Test
    void shouldReturnInfectedResultForFoundResponse() {
        MockSocket socket = new MockSocket(
                "stream: Eicar-Signature FOUND\0".getBytes(StandardCharsets.UTF_8)
        );
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                InputStream.nullInputStream(),
                "localhost",
                3310,
                5000
        );

        assertThat(result.status()).isEqualTo(Status.INFECTED);
        assertThat(result.message()).contains("Eicar-Signature");
    }

    @Test
    void shouldRejectResponseBeyondConfiguredLimit() {
        byte[] response = new byte[4097];
        Arrays.fill(response, (byte) 'x');
        MockSocket socket = new MockSocket(response);
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                InputStream.nullInputStream(),
                "localhost",
                3310,
                5000
        );

        assertThat(result.status()).isEqualTo(Status.ERROR);
        assertThat(result.message()).isEqualTo("扫描服务不可用");
    }

    @Test
    void shouldRejectStreamExceedingMaxStreamBytesWithClearMessage() {
        byte[] content = new byte[5000];
        Arrays.fill(content, (byte) 3);
        MockSocket socket = new MockSocket("stream: OK\0".getBytes(StandardCharsets.UTF_8));
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                new ByteArrayInputStream(content),
                "localhost",
                3310,
                5000,
                4096L
        );

        assertThat(result.status()).isEqualTo(Status.ERROR);
        assertThat(result.message()).contains("超过扫描大小上限");
    }

    @Test
    void shouldEnforceMonotonicDeadlineAcrossChunkedReads() {
        InputStream slowResponse = new InputStream() {
            private int count;

            @Override
            public int read() {
                return 'x';
            }

            @Override
            public int read(byte[] b, int off, int len) {
                try {
                    Thread.sleep(30);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                }
                if (count++ >= 10) {
                    return -1;
                }
                b[off] = 'x';
                return 1;
            }
        };
        MockSocket socket = new MockSocket(slowResponse);
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                InputStream.nullInputStream(),
                "localhost",
                3310,
                50
        );

        assertThat(result.status()).isEqualTo(Status.ERROR);
        assertThat(result.message()).contains("超时");
    }

    @Test
    void shouldAcceptExactResponseLimitFollowedByNullTerminator() {
        byte[] response = new byte[4097];
        Arrays.fill(response, 0, 4093, (byte) 'a');
        response[4093] = ' ';
        response[4094] = 'O';
        response[4095] = 'K';
        response[4096] = 0;
        MockSocket socket = new MockSocket(response);
        ClamAvScanner scanner = new ClamAvScanner(() -> socket);

        ScanResult result = scanner.scan(
                InputStream.nullInputStream(),
                "localhost",
                3310,
                5000
        );

        assertThat(result.status()).isEqualTo(Status.CLEAN);
    }

    @Test
    void shouldReturnErrorWhenConnectionCannotBeCreated() {
        ClamAvScanner scanner = new ClamAvScanner(() -> {
            throw new IOException("connection failed");
        });

        ScanResult result = scanner.scan(
                InputStream.nullInputStream(),
                "192.0.2.1",
                3310,
                100
        );

        assertThat(result.status()).isEqualTo(Status.ERROR);
        assertThat(result.message()).isEqualTo("扫描服务不可用");
    }

    private void assertChunkedRequest(byte[] request, byte[] content) {
        byte[] command = "zINSTREAM\0".getBytes(StandardCharsets.US_ASCII);
        assertThat(Arrays.copyOfRange(request, 0, command.length)).containsExactly(command);

        ByteBuffer buffer = ByteBuffer.wrap(request, command.length, request.length - command.length)
                .order(ByteOrder.BIG_ENDIAN);
        int firstLength = buffer.getInt();
        byte[] firstChunk = new byte[firstLength];
        buffer.get(firstChunk);
        int secondLength = buffer.getInt();
        byte[] secondChunk = new byte[secondLength];
        buffer.get(secondChunk);

        assertThat(firstLength).isEqualTo(4096);
        assertThat(secondLength).isEqualTo(content.length - firstLength);
        assertThat(firstChunk).containsExactly(Arrays.copyOfRange(content, 0, firstLength));
        assertThat(secondChunk).containsExactly(Arrays.copyOfRange(content, firstLength, content.length));
        assertThat(buffer.getInt()).isZero();
        assertThat(buffer.hasRemaining()).isFalse();
    }

    /**
     * 提供可控输入输出的测试 Socket。
     *
     * @author OmniNest
     */
    private static final class MockSocket extends Socket {
        private final InputStream response;
        private final ByteArrayOutputStream request = new ByteArrayOutputStream();
        private int connectTimeout;

        private MockSocket(byte[] response) {
            this(new ByteArrayInputStream(response));
        }

        private MockSocket(InputStream response) {
            this.response = response;
        }

        private byte[] requestBytes() {
            return request.toByteArray();
        }

        private int connectTimeout() {
            return connectTimeout;
        }

        @Override
        public void connect(SocketAddress endpoint, int timeout) {
            connectTimeout = timeout;
        }

        @Override
        public void setSoTimeout(int timeout) {
            // 测试 Socket 不执行系统级选项设置。
        }

        @Override
        public InputStream getInputStream() {
            return response;
        }

        @Override
        public OutputStream getOutputStream() {
            return request;
        }

        @Override
        public synchronized void close() {
            // 测试流由测试实例持有，无需关闭系统资源。
        }
    }
}
