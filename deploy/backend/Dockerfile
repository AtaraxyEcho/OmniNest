# 阶段一：与运行时使用完全一致的 eclipse-temurin:25-jre 底座编译最新稳定版 FFmpeg（8.1.4），
# 保证编译与运行阶段 Ubuntu LTS / glibc / 编解码共享库 SONAME 100% 一致，修复 6.1.1 历史高危
# 解码器 RCE 漏洞并裁剪冷门/远古解码器，保留 libx264/aac/libwebp/libwebp_anim/gnutls(HTTPS) 能力。
FROM eclipse-temurin:25-jre AS ffmpeg-builder

ARG FFMPEG_VERSION=8.1.4
ARG FFMPEG_SHA256=8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac
ARG FFMPEG_DOWNLOAD_BASE=https://ffmpeg.org/releases
ARG APT_MIRROR=""

RUN if [ -n "${APT_MIRROR}" ] && [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then \
        sed -i "s|http://archive.ubuntu.com/ubuntu|${APT_MIRROR}|g; s|http://security.ubuntu.com/ubuntu|${APT_MIRROR}|g" /etc/apt/sources.list.d/ubuntu.sources; \
    fi && \
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=5 update && \
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=5 install -y --no-install-recommends \
        build-essential ca-certificates curl pkg-config nasm yasm xz-utils \
        libgnutls28-dev libx264-dev libwebp-dev libopus-dev libmp3lame-dev \
        libvorbis-dev libvpx-dev libdav1d-dev libass-dev libfreetype6-dev zlib1g-dev && \
    rm -rf /var/lib/apt/lists/*

RUN for attempt in 1 2 3 4 5 6 7 8; do \
        curl --fail --location --silent --show-error --http1.1 --continue-at - \
            --connect-timeout 20 --speed-time 30 --speed-limit 1024 \
            "${FFMPEG_DOWNLOAD_BASE}/ffmpeg-${FFMPEG_VERSION}.tar.xz" \
            --output /tmp/ffmpeg.tar.xz && break; \
        sleep 3; \
    done && \
    echo "${FFMPEG_SHA256}  /tmp/ffmpeg.tar.xz" | sha256sum --check --strict && \
    tar --extract --xz --file /tmp/ffmpeg.tar.xz --directory /tmp && \
    cd "/tmp/ffmpeg-${FFMPEG_VERSION}" && \
    ./configure \
        --prefix=/usr/local \
        --enable-gpl \
        --enable-version3 \
        --enable-gnutls \
        --enable-libx264 \
        --enable-libwebp \
        --enable-libopus \
        --enable-libmp3lame \
        --enable-libvorbis \
        --enable-libvpx \
        --enable-libdav1d \
        --enable-libass \
        --enable-libfreetype \
        --disable-doc \
        --disable-debug \
        --disable-ffplay \
        --disable-devices \
        --disable-avdevice \
        --disable-decoder=magicyuv,tdsc,mace3,mace6,bink,binkaudio_dct,binkaudio_rdft,smacker,smackaud,vmnc,qtrle,tscc,tscc2,cscd,fraps,lagarith,utvideo && \
    make -j"$(nproc)" && \
    make install && \
    # 自动解析 ffmpeg/ffprobe 实际链接的共享库所属包名，避免跨 Ubuntu LTS 升级时硬编码 SONAME 漂移。
    mkdir -p /usr/local/share && \
    ldd /usr/local/bin/ffmpeg /usr/local/bin/ffprobe \
        | awk '/=> \//{print $3}' | sort -u \
        | while read -r lib; do \
            dpkg-query -S "$lib" 2>/dev/null \
            || dpkg-query -S "/usr${lib}" 2>/dev/null \
            || dpkg-query -S "${lib#/usr}" 2>/dev/null \
            || true; \
        done \
        | cut -d: -f1 | sort -u > /usr/local/share/ffmpeg-runtime-deps.txt && \
    test -s /usr/local/share/ffmpeg-runtime-deps.txt && \
    rm -rf /tmp/ffmpeg.tar.xz "/tmp/ffmpeg-${FFMPEG_VERSION}"

FROM eclipse-temurin:25-jre

ARG APT_MIRROR=""

COPY --from=ffmpeg-builder /usr/local/bin/ffmpeg /usr/local/bin/ffmpeg
COPY --from=ffmpeg-builder /usr/local/bin/ffprobe /usr/local/bin/ffprobe
COPY --from=ffmpeg-builder /usr/local/share/ffmpeg-runtime-deps.txt /tmp/ffmpeg-runtime-deps.txt

# curl 供容器 healthcheck 使用；其余由编译阶段自动解析的最小运行时共享库清单安装，并做构建期冒烟校验。
RUN if [ -n "${APT_MIRROR}" ] && [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then \
        sed -i "s|http://archive.ubuntu.com/ubuntu|${APT_MIRROR}|g; s|http://security.ubuntu.com/ubuntu|${APT_MIRROR}|g" /etc/apt/sources.list.d/ubuntu.sources; \
    fi && \
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=5 update && \
    xargs -a /tmp/ffmpeg-runtime-deps.txt \
        env DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=5 install -y --no-install-recommends \
        curl ca-certificates && \
    rm -rf /var/lib/apt/lists/* /tmp/ffmpeg-runtime-deps.txt && \
    ffmpeg -version >/dev/null && \
    ffprobe -version >/dev/null

# 非 root 运行且固定数字 UID/GID（10001:10001），与 rclone 共享卷属主一致，避免跨容器权限拒绝。
RUN groupadd --system --gid 10001 omninest && \
    useradd --system --uid 10001 --gid omninest --home-dir /app --shell /usr/sbin/nologin omninest && \
    mkdir -p /app/logs /app/aot \
        /var/lib/omninest/geonames \
        /tmp/omninest-probe /tmp/omninest-processing/transcode \
        /mnt/local /mnt/imports /mnt/local-media && \
    chown -R omninest:omninest /app /var/lib/omninest /tmp/omninest-probe \
        /tmp/omninest-processing /mnt

WORKDIR /app
COPY --chown=omninest:omninest omninest-app/target/omninest-app-*.jar app.jar

# 展开为普通 classpath：AOT cache 无法归档嵌套 jar，直接对 fat jar 建缓存只剩三分之一收益。
# 展开后立即算 classpath 指纹，entrypoint 用它匹配同版本的 cache。
RUN java -Djarmode=tools -jar /app/app.jar extract --destination /app/application && \
    rm -f /app/app.jar && \
    test -f /app/application/app.jar && \
    sha256sum /app/application/app.jar /app/application/lib/*.jar | sha256sum | cut -c1-16 \
        > /app/application/.classpath-fingerprint && \
    chown -R omninest:omninest /app/application

# 镜像默认生产 profile；开发对照构建可用 --build-arg OMNINEST_PROFILE=dev 覆盖。
ARG OMNINEST_PROFILE=prod
ENV OMNINEST_PROFILE=${OMNINEST_PROFILE} \
    OMNINEST_ROLE=api \
    JAVA_OPTS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=70.0 -XX:+UseCompactObjectHeaders"
EXPOSE 8080

USER omninest

# JAVA_OPTS 可由 Compose 按角色覆盖，堆上限随容器内存而不是宿主机。
# sun.net.inetaddr.ttl 必须作为 JVM 启动参数：InetAddressCachePolicy 在首次解析
# 主机名时就锁定策略，业务代码里再改 Security 属性不保证生效，SSRF 校验后的
# 二次解析窗口随之失去缓存收敛。
# 缓存按 classpath 指纹命名（train-aot-cache.sh 生成），镜像或依赖变化后自动不匹配并回退。
ENTRYPOINT ["sh", "-c", "FP=$(cat /app/application/.classpath-fingerprint); C=$(ls /app/aot/omninest-$FP.aot 2>/dev/null); [ -n \"$C\" ] || echo \"[aot] 未找到匹配当前镜像的缓存，普通启动\" >&2; exec java $JAVA_OPTS ${C:+-XX:AOTCache=$C} -Dsun.net.inetaddr.ttl=60 -Duser.timezone=Asia/Shanghai -jar /app/application/app.jar"]
