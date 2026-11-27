FROM rclone/rclone:1.74.2

# 与后端容器（deploy/backend/Dockerfile）保持相同的固定数字 UID/GID 10001:10001，
# 消除共享命名卷（omninest-rclone-local / omninest-rclone-imports）的 root 属主冲突。
RUN addgroup -g 10001 -S omninest \
    && adduser -u 10001 -S -G omninest -h /config/rclone omninest \
    && mkdir -p /config/rclone /mnt/local /mnt/imports \
    && chown -R 10001:10001 /config/rclone /mnt/local /mnt/imports

USER 10001:10001
