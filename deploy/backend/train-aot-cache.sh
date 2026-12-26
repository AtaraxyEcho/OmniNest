#!/bin/sh
# 生成 JDK 25 AOT cache（JEP 514/515），供三个角色共用。
#
#   ./deploy/backend/train-aot-cache.sh [prod|single]
#
# 需 PostgreSQL/Redis/RabbitMQ/SeaweedFS 在线。缓存按 classpath 指纹命名，镜像变化后
# 自动不匹配并回退普通启动，重跑本脚本即可恢复。
# 必须复用运行时 JAVA_OPTS：缓存与 UseCompactObjectHeaders、GC 等 flag 绑定。
set -eu

MODE=${1:-prod}
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
PROD_DIR="$ROOT/deploy/prod"

# 封装 docker compose 调用以安全保留含空格路径，避免未加引号的变量分词失效。
run_compose() {
  case "$MODE" in
    prod)
      docker compose -f "$PROD_DIR/docker-compose.yml" "$@"
      ;;
    single)
      docker compose -f "$PROD_DIR/docker-compose.yml" -f "$PROD_DIR/docker-compose.single.yml" "$@"
      ;;
    *)
      echo "用法: $0 [prod|single]" >&2
      exit 2
      ;;
  esac
}

case "$MODE" in
  prod|single) ;;
  *)
    echo "用法: $0 [prod|single]" >&2
    exit 2
    ;;
esac

echo "==> 启动依赖服务并等待健康"
run_compose up -d --wait postgres redis rabbitmq seaweedfs

echo "==> 读取镜像 classpath 指纹"
FP=$(run_compose run --rm --no-deps --entrypoint cat \
      backend-api /app/application/.classpath-fingerprint | tr -d '\r\n')
if [ -z "$FP" ]; then
    echo "无法读取 classpath 指纹，镜像可能不是当前版本" >&2
    exit 1
fi
CACHE="/app/aot/omninest-$FP.aot"
echo "    $CACHE"

echo "==> 训练运行（refresh 完成即退出，不写业务数据）"
# 必须显式清空镜像 ENTRYPOINT（Dockerfile 使用 sh -c 忽略多余命令参数，不清空会启动常驻服务永久挂起）。
# 先写入临时文件再原子改名替换目标缓存，防止原地覆写已被运行中 JVM mmap 映射的 AOT 文件触发 SIGBUS。
run_compose run --rm --no-deps --entrypoint "" \
  -e OMNINEST_ROLE=api \
  backend-api \
  sh -c 'tmp="$1.tmp.$$"; trap "rm -f \"$tmp\"" EXIT; java $JAVA_OPTS \
    -XX:AOTCacheOutput="$tmp" \
    -Dspring.context.exit=onRefresh \
    -Dsun.net.inetaddr.ttl=60 -Duser.timezone=Asia/Shanghai \
    -jar /app/application/app.jar && mv -f "$tmp" "$1"' _ "$CACHE"

echo "==> 校验缓存产物"
run_compose run --rm --no-deps --entrypoint "" backend-api ls -lh /app/aot/

if [ "$MODE" = "single" ]; then
  RESTART_HINT="cd \"$PROD_DIR\" && docker compose -f docker-compose.yml -f docker-compose.single.yml up -d --force-recreate backend-api"
else
  RESTART_HINT="cd \"$PROD_DIR\" && docker compose up -d --force-recreate backend-api backend-worker backend-scheduler"
fi

cat <<EOF

完成。重启后端以加载缓存：
  $RESTART_HINT

旧版本的 omninest-*.aot 不会自动清理，按需删除。
EOF
