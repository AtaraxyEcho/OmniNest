#!/bin/sh
set -eu

https_enabled="${OMNINEST_HTTPS_ENABLED:-false}"
public_host="${OMNINEST_PUBLIC_HOST:-localhost}"
https_port="${OMNINEST_PUBLIC_HTTPS_PORT:-443}"
certificate_name="${CERTBOT_CERT_NAME:-omninest}"
web_base_href="${OMNINEST_WEB_BASE_HREF:-/}"
media_cache_max_size="${OMNINEST_MEDIA_CACHE_MAX_SIZE:-10g}"
media_cache_inactive="${OMNINEST_MEDIA_CACHE_INACTIVE:-24h}"
media_slice_size="${OMNINEST_MEDIA_SLICE_SIZE:-4m}"

case "$https_enabled" in
    true|false)
        ;;
    *)
        echo "OMNINEST_HTTPS_ENABLED 只能是 true 或 false" >&2
        exit 1
        ;;
esac

# 根部署的 "/" 是默认值（env 模板与 compose 都取它），必须与子路径前缀同等放行；
# 仅放行安全路径字符集，杜绝正则元字符或空白符注入 Nginx rewrite 规则。
if ! printf '%s' "$web_base_href" | grep -Eq '^/([A-Za-z0-9_-]+/)*$'; then
    echo "OMNINEST_WEB_BASE_HREF 必须形如 / 或 /omninest/，仅允许字母、数字、下划线与连字符" >&2
    exit 1
fi

if ! printf '%s' "$public_host" | grep -Eq '^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$'; then
    echo "OMNINEST_PUBLIC_HOST 必须是有效域名或 IPv4 地址" >&2
    exit 1
fi

if ! printf '%s' "$certificate_name" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$'; then
    echo "CERTBOT_CERT_NAME 包含非法字符" >&2
    exit 1
fi

if ! printf '%s' "$media_cache_max_size" | grep -Eq '^[1-9][0-9]*[kmgKMG]$'; then
    echo "OMNINEST_MEDIA_CACHE_MAX_SIZE 格式无效（示例：10g）" >&2
    exit 1
fi

if ! printf '%s' "$media_cache_inactive" | grep -Eq '^[1-9][0-9]*[smhd]$'; then
    echo "OMNINEST_MEDIA_CACHE_INACTIVE 格式无效（示例：24h，单位仅支持小写 s/m/h/d）" >&2
    exit 1
fi

if ! printf '%s' "$media_slice_size" | grep -Eq '^[1-9][0-9]*[kmgKMG]$'; then
    echo "OMNINEST_MEDIA_SLICE_SIZE 格式无效（示例：4m）" >&2
    exit 1
fi

case "$https_port" in
    ''|*[!0-9]*)
        echo "OMNINEST_PUBLIC_HTTPS_PORT 必须是有效端口" >&2
        exit 1
        ;;
esac
if [ "$https_port" -lt 1 ] || [ "$https_port" -gt 65535 ]; then
    echo "OMNINEST_PUBLIC_HTTPS_PORT 必须位于 1 到 65535" >&2
    exit 1
fi

if [ "$https_port" = "443" ]; then
    https_authority="$public_host"
else
    https_authority="${public_host}:${https_port}"
fi

certificate_directory="/etc/letsencrypt/live/${certificate_name}"
if [ "$https_enabled" = "false" ]; then
    template="/opt/omninest/templates/http.conf.template"
elif [ -s "${certificate_directory}/fullchain.pem" ] && [ -s "${certificate_directory}/privkey.pem" ]; then
    template="/opt/omninest/templates/https.conf.template"
else
    template="/opt/omninest/templates/https-bootstrap.conf.template"
fi

export OMNINEST_PUBLIC_HOST="$public_host"
export OMNINEST_HTTPS_REDIRECT_AUTHORITY="$https_authority"
export CERTBOT_CERT_NAME="$certificate_name"
export OMNINEST_WEB_BASE_PATH="$web_base_href"
export OMNINEST_MEDIA_CACHE_MAX_SIZE="$media_cache_max_size"
export OMNINEST_MEDIA_CACHE_INACTIVE="$media_cache_inactive"
export OMNINEST_MEDIA_SLICE_SIZE="$media_slice_size"

# 准备媒体切片磁盘缓存目录，并把 Rclone RC Basic Auth 凭据以 0600 权限原子写入独立片段，
# 避免把明文或 Base64 凭据直接渲染进 0644 的主配置文件 default.conf。
mkdir -p /var/cache/nginx/omninest_media
chown nginx:nginx /var/cache/nginx/omninest_media 2>/dev/null || true

if [ -z "${RCLONE_RC_PASS:-}" ]; then
    echo "RCLONE_RC_PASS 必须显式配置，无法渲染 Rclone 内部加速认证头" >&2
    exit 1
fi

mkdir -p /run/omninest-nginx
chmod 0700 /run/omninest-nginx
rclone_auth_b64="$(printf '%s:%s' "${RCLONE_RC_USER:-admin}" "${RCLONE_RC_PASS}" | base64 | tr -d '\r\n')"
tmp_auth="$(mktemp /run/omninest-nginx/.rclone-auth.conf.XXXXXX)"
tmp_conf="$(mktemp /etc/nginx/conf.d/.default.conf.XXXXXX)"
trap 'rm -f "$tmp_auth" "$tmp_conf"' EXIT
printf 'proxy_set_header Authorization "Basic %s";\n' "$rclone_auth_b64" > "$tmp_auth"
chmod 0600 "$tmp_auth"
mv -f "$tmp_auth" /run/omninest-nginx/rclone-auth.conf

envsubst '${OMNINEST_PUBLIC_HOST} ${OMNINEST_HTTPS_REDIRECT_AUTHORITY} ${CERTBOT_CERT_NAME} ${OMNINEST_WEB_BASE_PATH} ${OMNINEST_MEDIA_CACHE_MAX_SIZE} ${OMNINEST_MEDIA_CACHE_INACTIVE} ${OMNINEST_MEDIA_SLICE_SIZE}' \
    < "$template" \
    > "$tmp_conf"
chmod 0644 "$tmp_conf"
mv -f "$tmp_conf" /etc/nginx/conf.d/default.conf
trap - EXIT
