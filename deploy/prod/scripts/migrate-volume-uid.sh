#!/bin/sh
# 存量部署升级至固定非 root UID/GID (10001:10001) 前的一次性数据卷属主迁移脚本。
# 用法：先在 deploy/prod 目录执行 docker compose down 停服，再运行 sh scripts/migrate-volume-uid.sh
set -eu

COMPOSE_FILE="docker-compose.yml"

read_env_value() {
    val="$(sed -n "s/^$1=//p" .env | tail -n 1 | tr -d '\r')"
    case "$val" in
        \"*\") val="${val#\"}"; val="${val%\"}" ;;
        \'*\') val="${val#\'}"; val="${val%\'}" ;;
    esac
    printf '%s' "$val"
}

PROJECT_NAME=""
if [ -f .env ]; then
    PROJECT_NAME="$(read_env_value COMPOSE_PROJECT_NAME)"
fi
PROJECT_NAME="${PROJECT_NAME:-omninest}"

running_containers="$(docker compose -f "${COMPOSE_FILE}" ps -q 2>/dev/null || true)"
if [ -n "${running_containers}" ]; then
    echo "错误: 检测到当前部署仍有运行中的容器，请先执行 docker compose -f ${COMPOSE_FILE} down 停服后再迁移卷权限" >&2
    exit 1
fi

VOLUMES="
omninest-rclone
omninest-rclone-local
omninest-rclone-imports
omninest-geonames
omninest-probe-cache
omninest-processing-cache
omninest-aot
"

for vol in ${VOLUMES}; do
    full_name="${PROJECT_NAME}_${vol}"
    if docker volume inspect "${full_name}" >/dev/null 2>&1; then
        echo "迁移命名卷属主至 10001:10001: ${full_name}"
        docker run --rm -v "${full_name}:/data" alpine:3.21 \
            sh -c 'chown -R "$1" /data' -- "10001:10001"
    else
        echo "跳过不存在的命名卷: ${full_name}"
    fi
done

echo "完成。现在可以执行 docker compose -f ${COMPOSE_FILE} up -d 启动服务。"
