package com.omninest.common.storage;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.github.benmanes.caffeine.cache.RemovalCause;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SafeUrlValidator;
import jakarta.annotation.PreDestroy;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.ResponseInputStream;
import software.amazon.awssdk.core.checksums.RequestChecksumCalculation;
import software.amazon.awssdk.core.checksums.ResponseChecksumValidation;
import software.amazon.awssdk.core.interceptor.Context;
import software.amazon.awssdk.core.interceptor.ExecutionAttributes;
import software.amazon.awssdk.core.interceptor.ExecutionInterceptor;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;
import software.amazon.awssdk.services.s3.model.CommonPrefix;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectResponse;
import software.amazon.awssdk.services.s3.model.HeadObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectResponse;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Request;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Response;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;
import software.amazon.awssdk.services.s3.model.S3Exception;
import software.amazon.awssdk.services.s3.model.S3Object;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.GetObjectPresignRequest;

/**
 * 基于 AWS SDK v2 的外部 S3 兼容存储网关实现。
 *
 * <p>按 {@code (accountId, credentialFingerprint)} 池化复用客户端连接池，并通过引用计数租约防止
 * 缓存驱逐或凭据变更中断在途流式读取；底层 HTTP 客户端挂接建连级 SSRF DNS 解析校验，
 * 防御 Virtual-Hosted 域名与 DNS Rebinding 绕过。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class AwsExternalS3Gateway implements ExternalS3Gateway {

    private static final long MAX_CACHED_CLIENTS = 128L;
    private static final long CLIENT_CACHE_EXPIRE_MINUTES = 30L;
    private static final Duration API_CALL_TIMEOUT = Duration.ofSeconds(120);
    private static final Duration API_ATTEMPT_TIMEOUT = Duration.ofSeconds(45);

    private final SafeUrlValidator safeUrlValidator;
    private final boolean allowPrivateNetwork;

    private final Cache<String, ClientBundle> clientCache = Caffeine.newBuilder()
            .maximumSize(MAX_CACHED_CLIENTS)
            .expireAfterAccess(CLIENT_CACHE_EXPIRE_MINUTES, TimeUnit.MINUTES)
            .removalListener((String key, ClientBundle value, RemovalCause cause) -> {
                if (value != null) {
                    value.markEvicted();
                }
            })
            .build();

    @Autowired
    public AwsExternalS3Gateway(
            SafeUrlValidator safeUrlValidator,
            @Value("${omninest.external-storage.endpoint.allow-private-network:false}") boolean allowPrivateNetwork
    ) {
        this.safeUrlValidator = safeUrlValidator;
        this.allowPrivateNetwork = allowPrivateNetwork;
    }

    /** 兼容无参构造（供不依赖 Spring 容器的轻量单测使用）。 */
    public AwsExternalS3Gateway() {
        this(null, false);
    }

    @Override
    public ExternalS3ListPage listObjects(
            ExternalS3Config config,
            String prefix,
            String delimiter,
            String continuationToken,
            int maxKeys
    ) {
        ClientBundle bundle = acquireBundle(config);
        try {
            ListObjectsV2Request.Builder builder = ListObjectsV2Request.builder()
                    .bucket(config.bucket())
                    .maxKeys(Math.max(1, Math.min(maxKeys, 1000)));
            if (prefix != null && !prefix.isBlank()) {
                builder.prefix(prefix);
            }
            if (delimiter != null && !delimiter.isBlank()) {
                builder.delimiter(delimiter);
            }
            if (continuationToken != null && !continuationToken.isBlank()) {
                builder.continuationToken(continuationToken);
            }
            ListObjectsV2Response response = bundle.s3Client.listObjectsV2(builder.build());
            List<ExternalS3ObjectMeta> objects = response.contents().stream()
                    .map(this::toObjectMeta)
                    .toList();
            List<String> commonPrefixes = response.commonPrefixes().stream()
                    .map(CommonPrefix::prefix)
                    .toList();
            return new ExternalS3ListPage(
                    objects,
                    commonPrefixes,
                    response.nextContinuationToken(),
                    Boolean.TRUE.equals(response.isTruncated())
            );
        } catch (S3Exception exception) {
            throw translateS3Exception("列举外部 S3 对象失败", exception);
        } catch (BusinessException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            BusinessException business = unwrapBusinessException(exception);
            if (business != null) {
                throw business;
            }
            log.warn("列举外部 S3 对象异常: accountId={}, message={}", config.accountId(), exception.getMessage());
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "外部 S3 存储暂不可达");
        } finally {
            bundle.release();
        }
    }

    @Override
    public ExternalS3ObjectMeta headObject(ExternalS3Config config, String objectKey) {
        ClientBundle bundle = acquireBundle(config);
        try {
            HeadObjectResponse response = bundle.s3Client.headObject(HeadObjectRequest.builder()
                    .bucket(config.bucket())
                    .key(objectKey)
                    .build());
            return new ExternalS3ObjectMeta(
                    objectKey,
                    response.contentLength() == null ? 0L : response.contentLength(),
                    response.lastModified(),
                    stripQuotes(response.eTag()),
                    response.contentType()
            );
        } catch (NoSuchKeyException exception) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "外部 S3 文件不存在");
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "外部 S3 文件不存在");
            }
            throw translateS3Exception("读取外部 S3 对象元数据失败", exception);
        } catch (BusinessException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            BusinessException business = unwrapBusinessException(exception);
            if (business != null) {
                throw business;
            }
            log.warn("读取外部 S3 对象元数据异常: accountId={}, message={}", config.accountId(), exception.getMessage());
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "外部 S3 存储暂不可达");
        } finally {
            bundle.release();
        }
    }

    @Override
    public URI createPresignedGetUrl(
            ExternalS3Config config,
            String objectKey,
            Duration ttl,
            String contentType,
            String contentDisposition
    ) {
        ClientBundle bundle = acquireBundle(config);
        try {
            GetObjectRequest.Builder getBuilder = GetObjectRequest.builder()
                    .bucket(config.bucket())
                    .key(objectKey);
            if (contentType != null && !contentType.isBlank()) {
                getBuilder.responseContentType(contentType);
            }
            if (contentDisposition != null && !contentDisposition.isBlank()) {
                getBuilder.responseContentDisposition(contentDisposition);
            }
            GetObjectPresignRequest presignRequest = GetObjectPresignRequest.builder()
                    .signatureDuration(ttl)
                    .getObjectRequest(getBuilder.build())
                    .build();
            return bundle.s3Presigner.presignGetObject(presignRequest).url().toURI();
        } catch (Exception exception) {
            log.warn("生成外部 S3 预签名地址异常: accountId={}, message={}", config.accountId(), exception.getMessage());
            throw new BusinessException(ErrorCode.INTERNAL_ERROR, "生成外部 S3 预签名地址失败");
        } finally {
            bundle.release();
        }
    }

    @Override
    public ExternalS3RangeStream openRange(ExternalS3Config config, String objectKey, long offset, long length) {
        ClientBundle bundle = acquireBundle(config);
        boolean ownershipTransferred = false;
        long safeOffset = Math.max(0L, offset);
        GetObjectRequest.Builder getBuilder = GetObjectRequest.builder()
                .bucket(config.bucket())
                .key(objectKey);
        if (length > 0L) {
            long end = length > Long.MAX_VALUE - safeOffset ? Long.MAX_VALUE : safeOffset + length - 1L;
            getBuilder.range("bytes=" + safeOffset + "-" + end);
        } else if (safeOffset > 0L) {
            getBuilder.range("bytes=" + safeOffset + "-");
        }
        try {
            ResponseInputStream<GetObjectResponse> response = bundle.s3Client.getObject(getBuilder.build());
            GetObjectResponse meta = response.response();
            long contentLength = meta.contentLength() == null ? 0L : meta.contentLength();
            long totalBytes = parseTotalBytesFromContentRange(meta.contentRange(), contentLength);
            InputStream leasedStream = new LeasedInputStream(response, bundle);
            ownershipTransferred = true;
            return new ExternalS3RangeStream(
                    leasedStream,
                    totalBytes,
                    contentLength,
                    stripQuotes(meta.eTag()),
                    meta.contentType()
            );
        } catch (NoSuchKeyException exception) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "外部 S3 文件不存在");
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "外部 S3 文件不存在");
            }
            if (exception.statusCode() == 416) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "请求字节区间超出文件范围");
            }
            throw translateS3Exception("读取外部 S3 文件流失败", exception);
        } catch (BusinessException exception) {
            throw exception;
        } catch (RuntimeException exception) {
            BusinessException business = unwrapBusinessException(exception);
            if (business != null) {
                throw business;
            }
            log.warn("读取外部 S3 文件流异常: accountId={}, message={}", config.accountId(), exception.getMessage());
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "外部 S3 存储暂不可达");
        } finally {
            if (!ownershipTransferred) {
                bundle.release();
            }
        }
    }

    @Override
    public void invalidateAccount(UUID accountId) {
        if (accountId == null) {
            return;
        }
        String prefix = accountId + ":";
        clientCache.asMap().keySet().stream()
                .filter(key -> key.startsWith(prefix))
                .forEach(clientCache::invalidate);
    }

    @PreDestroy
    public void shutdown() {
        clientCache.invalidateAll();
        clientCache.cleanUp();
    }

    private ClientBundle acquireBundle(ExternalS3Config config) {
        String cacheKey = config.accountId() + ":" + config.credentialFingerprint();
        for (int attempt = 0; attempt < 3; attempt++) {
            ClientBundle bundle = clientCache.get(cacheKey, ignored -> buildClientBundle(config));
            if (bundle != null && bundle.tryAcquire()) {
                return bundle;
            }
            clientCache.invalidate(cacheKey);
        }
        ClientBundle fresh = buildClientBundle(config);
        fresh.tryAcquire();
        fresh.markEvicted();
        return fresh;
    }

    private ClientBundle buildClientBundle(ExternalS3Config config) {
        URI endpoint = URI.create(config.endpoint());
        Region region = Region.of(
                config.region() == null || config.region().isBlank() ? "us-east-1" : config.region().trim()
        );
        StaticCredentialsProvider credentialsProvider = StaticCredentialsProvider.create(
                AwsBasicCredentials.create(config.accessKeyId(), config.secretAccessKey())
        );
        S3Configuration s3Configuration = S3Configuration.builder()
                .pathStyleAccessEnabled(config.pathStyleAccessEnabled())
                .build();
        S3Client client = S3Client.builder()
                .endpointOverride(endpoint)
                .region(region)
                .credentialsProvider(credentialsProvider)
                .serviceConfiguration(s3Configuration)
                .requestChecksumCalculation(RequestChecksumCalculation.WHEN_REQUIRED)
                .responseChecksumValidation(ResponseChecksumValidation.WHEN_REQUIRED)
                .overrideConfiguration(override -> {
                    override.apiCallTimeout(API_CALL_TIMEOUT)
                            .apiCallAttemptTimeout(API_ATTEMPT_TIMEOUT);
                    if (safeUrlValidator != null) {
                        override.addExecutionInterceptor(new SsrfGuardExecutionInterceptor(
                                safeUrlValidator,
                                allowPrivateNetwork
                        ));
                    }
                })
                .build();
        S3Presigner presigner = S3Presigner.builder()
                .endpointOverride(endpoint)
                .region(region)
                .credentialsProvider(credentialsProvider)
                .serviceConfiguration(s3Configuration)
                .build();
        return new ClientBundle(client, presigner);
    }

    private static BusinessException unwrapBusinessException(Throwable throwable) {
        Throwable cursor = throwable;
        for (int depth = 0; cursor != null && depth < 8; depth++) {
            if (cursor instanceof BusinessException business) {
                return business;
            }
            cursor = cursor.getCause();
        }
        return null;
    }

    private static final class SsrfGuardExecutionInterceptor implements ExecutionInterceptor {

        private final SafeUrlValidator safeUrlValidator;
        private final boolean allowPrivateNetwork;

        private SsrfGuardExecutionInterceptor(SafeUrlValidator safeUrlValidator, boolean allowPrivateNetwork) {
            this.safeUrlValidator = safeUrlValidator;
            this.allowPrivateNetwork = allowPrivateNetwork;
        }

        @Override
        public void beforeTransmission(
                Context.BeforeTransmission context,
                ExecutionAttributes executionAttributes
        ) {
            safeUrlValidator.requireSafeHost(context.httpRequest().getUri(), allowPrivateNetwork);
        }
    }

    private ExternalS3ObjectMeta toObjectMeta(S3Object object) {
        return new ExternalS3ObjectMeta(
                object.key(),
                object.size() == null ? 0L : object.size(),
                object.lastModified(),
                stripQuotes(object.eTag()),
                null
        );
    }

    private BusinessException translateS3Exception(String prefix, S3Exception exception) {
        int status = exception.statusCode();
        log.warn("{}: status={}, code={}", prefix, status,
                exception.awsErrorDetails() == null ? null : exception.awsErrorDetails().errorCode());
        if (status == 401 || status == 403) {
            return new BusinessException(ErrorCode.FORBIDDEN, prefix + "（外部 S3 认证或权限被拒绝）");
        }
        if (status == 429 || status == 503) {
            return new BusinessException(ErrorCode.RATE_LIMITED, prefix + "（外部 S3 限流或繁忙）");
        }
        return new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, prefix);
    }

    private static long parseTotalBytesFromContentRange(String contentRange, long fallbackLength) {
        if (contentRange == null || contentRange.isBlank()) {
            return fallbackLength;
        }
        int slash = contentRange.lastIndexOf('/');
        if (slash < 0 || slash + 1 >= contentRange.length()) {
            return fallbackLength;
        }
        String totalText = contentRange.substring(slash + 1).trim();
        if ("*".equals(totalText)) {
            return fallbackLength;
        }
        try {
            return Long.parseLong(totalText);
        } catch (NumberFormatException ignored) {
            return fallbackLength;
        }
    }

    private static String stripQuotes(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.length() >= 2 && trimmed.startsWith("\"") && trimmed.endsWith("\"")) {
            return trimmed.substring(1, trimmed.length() - 1);
        }
        return trimmed;
    }

    private static final class ClientBundle {

        private final S3Client s3Client;
        private final S3Presigner s3Presigner;
        private final AtomicInteger activeLeases = new AtomicInteger(0);
        private final AtomicBoolean evicted = new AtomicBoolean(false);
        private final AtomicBoolean closed = new AtomicBoolean(false);

        private ClientBundle(S3Client s3Client, S3Presigner s3Presigner) {
            this.s3Client = s3Client;
            this.s3Presigner = s3Presigner;
        }

        private boolean tryAcquire() {
            while (true) {
                if (evicted.get() || closed.get()) {
                    return false;
                }
                int current = activeLeases.get();
                if (activeLeases.compareAndSet(current, current + 1)) {
                    if (evicted.get() || closed.get()) {
                        release();
                        return false;
                    }
                    return true;
                }
            }
        }

        private void release() {
            int remaining = activeLeases.decrementAndGet();
            if (remaining <= 0 && evicted.get()) {
                closeQuietly();
            }
        }

        private void markEvicted() {
            evicted.set(true);
            if (activeLeases.get() <= 0) {
                closeQuietly();
            }
        }

        private void closeQuietly() {
            if (!closed.compareAndSet(false, true)) {
                return;
            }
            try {
                s3Presigner.close();
            } catch (RuntimeException exception) {
                log.debug("关闭外部 S3Presigner 失败: {}", exception.getMessage());
            }
            try {
                s3Client.close();
            } catch (RuntimeException exception) {
                log.debug("关闭外部 S3Client 失败: {}", exception.getMessage());
            }
        }
    }

    private static final class LeasedInputStream extends FilterInputStream {

        private final ClientBundle bundle;
        private final AtomicBoolean released = new AtomicBoolean(false);

        private LeasedInputStream(InputStream delegate, ClientBundle bundle) {
            super(delegate);
            this.bundle = bundle;
        }

        @Override
        public void close() throws IOException {
            try {
                super.close();
            } finally {
                if (released.compareAndSet(false, true)) {
                    bundle.release();
                }
            }
        }
    }
}
