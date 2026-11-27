#!/bin/sh
set -eu

interval="${CERTBOT_RELOAD_INTERVAL_SECONDS:-15}"
case "$interval" in
    ''|*[!0-9]*)
        echo "CERTBOT_RELOAD_INTERVAL_SECONDS 必须是正整数" >&2
        exit 1
        ;;
esac
if [ "$interval" -lt 5 ]; then
    echo "CERTBOT_RELOAD_INTERVAL_SECONDS 不能小于 5 秒" >&2
    exit 1
fi

certificate_name="${CERTBOT_CERT_NAME:-omninest}"
certificate_directory="/etc/letsencrypt/live/${certificate_name}"

certificate_state() {
    if [ "${OMNINEST_HTTPS_ENABLED:-false}" != "true" ]; then
        printf '%s' 'http'
        return 0
    fi
    if [ ! -s "${certificate_directory}/fullchain.pem" ] || [ ! -s "${certificate_directory}/privkey.pem" ]; then
        printf '%s' 'missing'
        return 0
    fi
    if hashes="$(sha256sum "${certificate_directory}/fullchain.pem" "${certificate_directory}/privkey.pem" 2>/dev/null)"; then
        printf '%s' "$hashes"
    else
        printf '%s' 'unreadable'
    fi
}

previous_state="$(certificate_state)"
# 续签切换窗口内文件可能瞬态不可读或尚未写齐：循环内禁止因单次失败退出监听进程，
# 并在新配置校验失败时自动回滚上一份有效配置，确保 Nginx 不留坏配置。
while sleep "$interval"; do
    current_state="$(certificate_state)"
    if [ "$current_state" = "unreadable" ] || [ "$current_state" = "$previous_state" ]; then
        continue
    fi
    backup_conf=""
    if [ -f /etc/nginx/conf.d/default.conf ]; then
        backup_conf="$(mktemp /etc/nginx/conf.d/.default.conf.bak.XXXXXX)"
        cp -f /etc/nginx/conf.d/default.conf "$backup_conf" || {
            rm -f "$backup_conf"
            continue
        }
    fi
    if /opt/omninest/render-config.sh && nginx -t; then
        if nginx -s reload; then
            previous_state="$current_state"
            [ -n "$backup_conf" ] && rm -f "$backup_conf"
        else
            echo "警告: nginx -s reload 失败，将在下个周期重试" >&2
            if [ -n "$backup_conf" ]; then
                chmod 0644 "$backup_conf" 2>/dev/null || true
                mv -f "$backup_conf" /etc/nginx/conf.d/default.conf
            fi
        fi
    else
        echo "警告: 证书变更后渲染或校验 Nginx 配置失败，已回滚原配置" >&2
        if [ -n "$backup_conf" ]; then
            chmod 0644 "$backup_conf" 2>/dev/null || true
            mv -f "$backup_conf" /etc/nginx/conf.d/default.conf
        fi
    fi
done
