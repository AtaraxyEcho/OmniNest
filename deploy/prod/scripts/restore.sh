#!/bin/sh
# OmniNest 生产数据恢复：将 backup.sh 的产物恢复到当前部署。
# 用法：sh scripts/restore.sh <备份目录>
# 兼容新版加密产物（*.enc）与旧版明文产物（postgres.dump / seaweedfs-data.tar.gz）。
# 前置：先 docker compose down 停止全部服务，恢复后 up -d。
set -eu

BACKUP_DIR="${1:?用法: restore.sh <备份目录>}"
COMPOSE_FILE="docker-compose.yml"

if [ -f "${BACKUP_DIR}/minio-data.tar.gz.enc" ] || [ -f "${BACKUP_DIR}/minio-data.tar.gz" ]; then
    if [ ! -f "${BACKUP_DIR}/seaweedfs-data.tar.gz.enc" ] && [ ! -f "${BACKUP_DIR}/seaweedfs-data.tar.gz" ]; then
        echo "错误: 检测到旧版 MinIO 备份归档（minio-data.tar.gz），不可直接解压进 SeaweedFS 卷。" >&2
        echo "      请先用旧版 MinIO 恢复或按 deploy/README.md 迁移指引通过 rclone 同步对象至 SeaweedFS。" >&2
        exit 1
    fi
fi

ENCRYPTED_BACKUP=false
if [ -f "${BACKUP_DIR}/postgres.dump.enc" ] && [ -f "${BACKUP_DIR}/seaweedfs-data.tar.gz.enc" ]; then
    ENCRYPTED_BACKUP=true
elif [ ! -f "${BACKUP_DIR}/postgres.dump" ] || [ ! -f "${BACKUP_DIR}/seaweedfs-data.tar.gz" ]; then
    echo "错误: ${BACKUP_DIR} 缺少 postgres.dump(.enc) 或 seaweedfs-data.tar.gz(.enc)" >&2
    exit 1
fi

# MANIFEST 记录加密密钥指纹。缺失时无法确认当前 .env 的密钥能否解密数据，
# 恢复后会出现"数据在但外部存储/OAuth/TOTP 全部解不开"的静默故障，因此直接中止。
if [ ! -f "${BACKUP_DIR}/MANIFEST.txt" ]; then
    echo "错误: 备份缺少 MANIFEST.txt，无法校验加密密钥指纹；请使用 backup.sh 生成的完整产物" >&2
    exit 1
fi

# 现代 CBC 加密备份无 AEAD 认证，必须依赖 SHA256SUMS 校验完整性，拒绝静默跳过；
# 仅旧版本明文产物允许告警后继续。
if [ -f "${BACKUP_DIR}/SHA256SUMS" ]; then
    (cd "${BACKUP_DIR}" && sha256sum -c SHA256SUMS) || {
        echo "错误: 备份文件 SHA-256 校验失败" >&2
        exit 1
    }
elif [ "${ENCRYPTED_BACKUP}" = "true" ] || [ -f "${BACKUP_DIR}/KEYCHECK.enc" ]; then
    echo "错误: 加密备份缺少 SHA256SUMS，拒绝在无完整性校验的情况下恢复 CBC 密文" >&2
    exit 1
else
    echo "警告: 备份缺少 SHA256SUMS（旧版本产物），跳过完整性校验" >&2
fi

# .env 是 Compose 的属性文件而非 shell 脚本（值可能含括号/空格），整体
# source 会语法错误，只提取所需键。
read_env_value() {
    val="$(sed -n "s/^$1=//p" .env | tail -n 1 | tr -d '\r')"
    case "$val" in
        \"*\") val="${val#\"}"; val="${val%\"}" ;;
        \'*\') val="${val#\'}"; val="${val%\'}" ;;
    esac
    printf '%s' "$val"
}
ENV_BACKUP_KEY="${OMNINEST_BACKUP_ENCRYPTION_KEY:-}"
ENV_CRED_KEY="${OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY:-}"
if [ -f .env ]; then
    POSTGRES_DB="$(read_env_value POSTGRES_DB)"
    POSTGRES_USER="$(read_env_value POSTGRES_USER)"
    PROJECT_NAME="$(read_env_value COMPOSE_PROJECT_NAME)"
    CREDENTIAL_KEY="${ENV_CRED_KEY:-$(read_env_value OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY)}"
    BACKUP_ENCRYPTION_KEY="${ENV_BACKUP_KEY:-$(read_env_value OMNINEST_BACKUP_ENCRYPTION_KEY)}"
else
    CREDENTIAL_KEY="${ENV_CRED_KEY}"
    BACKUP_ENCRYPTION_KEY="${ENV_BACKUP_KEY}"
fi
POSTGRES_DB="${POSTGRES_DB:-omninest}"
POSTGRES_USER="${POSTGRES_USER:-omninest}"
PROJECT_NAME="${PROJECT_NAME:-omninest}"
BACKUP_PASSPHRASE="${BACKUP_ENCRYPTION_KEY:-${CREDENTIAL_KEY:-}}"

umask 077
WORK_TMP="$(mktemp -d "${TMPDIR:-/tmp}/omninest-restore.XXXXXX")"
cleanup_restore() {
    rm -rf "${WORK_TMP}" 2>/dev/null || true
}
trap 'cleanup_restore; exit 130' INT
trap 'cleanup_restore; exit 143' TERM
trap cleanup_restore EXIT

# 恢复前强校验容器已全部停止，避免在运行中的 SeaweedFS/rclone/PostgreSQL 脚下覆写数据卷导致脏写或锁冲突。
running_containers="$(docker compose -f "${COMPOSE_FILE}" ps -q 2>/dev/null || true)"
if [ -n "${running_containers}" ]; then
    echo "错误: 检测到当前部署仍有运行中的容器，请先执行 docker compose -f ${COMPOSE_FILE} down 停止全部服务后再恢复" >&2
    exit 1
fi

BACKUP_CRED_KEY_SHA256=""
if [ "${ENCRYPTED_BACKUP}" = "true" ]; then
    if [ -z "${BACKUP_PASSPHRASE}" ]; then
        echo "错误: 加密备份恢复需要配置 OMNINEST_BACKUP_ENCRYPTION_KEY 或 OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY" >&2
        exit 1
    fi
    if ! command -v openssl >/dev/null 2>&1; then
        echo "错误: 宿主机缺少 openssl 命令，无法解密备份" >&2
        exit 1
    fi
    export BACKUP_PASSPHRASE
    if [ -f "${BACKUP_DIR}/KEYCHECK.enc" ]; then
        keycheck_file="${WORK_TMP}/keycheck.txt"
        if ! openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
            -pass env:BACKUP_PASSPHRASE -in "${BACKUP_DIR}/KEYCHECK.enc" > "${keycheck_file}" 2>/dev/null; then
            echo "错误: 当前备份解密口令无法解密 KEYCHECK.enc，中止恢复以免破坏现有数据" >&2
            exit 1
        fi
        keycheck_header="$(head -n 1 "${keycheck_file}" | tr -d '\r')"
        if [ "${keycheck_header}" != "omninest-keycheck-v1" ]; then
            echo "错误: KEYCHECK.enc 哨兵内容异常，当前解密口令与备份不一致，中止恢复" >&2
            exit 1
        fi
        BACKUP_CRED_KEY_SHA256="$(sed -n 's/^credential-key-sha256: //p' "${keycheck_file}" | head -n 1 | tr -d '\r')"
        rm -f "${keycheck_file}"
    else
        # 兼容旧版未生成 KEYCHECK.enc 的加密备份产物
        EXPECTED_BACKUP_KEY_SHA256="$(sed -n 's/^backup-key-sha256: //p' "${BACKUP_DIR}/MANIFEST.txt" | head -n 1 | tr -d '\r')"
        CURRENT_BACKUP_KEY_SHA256="$(printf '%s' "${BACKUP_PASSPHRASE}" | sha256sum | cut -d' ' -f1)"
        if [ -z "${EXPECTED_BACKUP_KEY_SHA256}" ]; then
            echo "错误: 加密备份既缺少 KEYCHECK.enc 也缺少 backup-key-sha256，无法校验解密口令" >&2
            exit 1
        fi
        if [ "${EXPECTED_BACKUP_KEY_SHA256}" != "${CURRENT_BACKUP_KEY_SHA256}" ]; then
            echo "错误: 当前备份解密口令与备份清单不一致，中止恢复以免破坏现有数据" >&2
            exit 1
        fi
        BACKUP_CRED_KEY_SHA256="$(sed -n 's/^credential-key-sha256: //p' "${BACKUP_DIR}/MANIFEST.txt" | head -n 1 | tr -d '\r')"
    fi
else
    BACKUP_CRED_KEY_SHA256="$(sed -n 's/^credential-key-sha256: //p' "${BACKUP_DIR}/MANIFEST.txt" | head -n 1 | tr -d '\r')"
fi

# 加密密钥指纹必须与备份时一致：密钥不同时外部存储凭据、OAuth 密钥与
# TOTP 秘钥无法解密，恢复出来的数据看似完整但关键功能全部失效。
if [ -n "${BACKUP_CRED_KEY_SHA256}" ] && [ "${BACKUP_CRED_KEY_SHA256}" != "(未配置 OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY)" ]; then
    if [ -z "${CREDENTIAL_KEY:-}" ]; then
        echo "错误: 备份记录了指纹 ${BACKUP_CRED_KEY_SHA256}，但当前 .env 未配置 OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY" >&2
        exit 1
    fi
    CURRENT_KEY_SHA256="$(printf '%s' "${CREDENTIAL_KEY}" | sha256sum | cut -d' ' -f1)"
    if [ "${CURRENT_KEY_SHA256}" != "${BACKUP_CRED_KEY_SHA256}" ]; then
        echo "错误: 当前 OMNINEST_SECURITY_CREDENTIAL_ENCRYPTION_KEY 与备份不一致" >&2
        echo "      备份指纹: ${BACKUP_CRED_KEY_SHA256}" >&2
        echo "      当前指纹: ${CURRENT_KEY_SHA256}" >&2
        echo "      使用错误密钥恢复会让外部存储凭据、OAuth 密钥与 TOTP 秘钥永久无法解密。" >&2
        exit 1
    fi
fi

# 直接挂载命名卷：docker compose down 之后容器已不存在，
# --volumes-from 会因找不到容器而在第一步失败。
#
# 容器内先解到卷内暂存目录，解包成功后才清空目标并搬回：归档损坏或口令错误时
# 目标卷保持原样，不会出现"删干净了但没解开"的半恢复。同卷 mv 不额外占用空间。
RESTORE_INTO_VOLUME_SCRIPT='set -e
owner="$1"
staging=/data/.omninest-restore
cleanup() {
  rm -rf "$staging"
}
trap cleanup EXIT INT TERM
rm -rf "$staging"
mkdir -p "$staging"
tar xzf - -C "$staging"
find /data -mindepth 1 -maxdepth 1 ! -name .omninest-restore -exec rm -rf {} \;
for entry in "$staging"/* "$staging"/.[!.]* "$staging"/..?*; do
  [ -e "$entry" ] || [ -L "$entry" ] || continue
  mv "$entry" /data/
done
rmdir "$staging"
if [ -n "$owner" ]; then
  chown -R "$owner" /data
fi'

restore_volume() {
    volume="$1"
    archive="$2"
    owner="${3:-}"
    if [ "${ENCRYPTED_BACKUP}" = "true" ]; then
        enc_archive="${archive}.enc"
        if [ ! -f "${BACKUP_DIR}/${enc_archive}" ]; then
            echo "警告: 备份缺少 ${enc_archive}，跳过 ${volume}" >&2
            return 0
        fi
        docker volume create "${PROJECT_NAME}_${volume}" >/dev/null
        # POSIX sh 没有 pipefail：左侧 openssl 的退出码必须用状态文件取回，
        # 否则解密失败会被右侧 docker 的 0 掩盖成"恢复成功"。
        status_file="${WORK_TMP}/decrypt.status"
        rm -f "${status_file}"
        set +e
        { openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
            -pass env:BACKUP_PASSPHRASE -in "${BACKUP_DIR}/${enc_archive}"
          echo $? > "${status_file}"; } \
            | docker run --rm -i -v "${PROJECT_NAME}_${volume}:/data" alpine:3.25 \
                sh -c "${RESTORE_INTO_VOLUME_SCRIPT}" -- "${owner}"
        extract_status=$?
        set -e
        decrypt_status="$(cat "${status_file}" 2>/dev/null || echo 1)"
        rm -f "${status_file}"
        if [ "${decrypt_status}" != "0" ]; then
            echo "错误: 解密 ${enc_archive} 失败（退出码 ${decrypt_status}），${volume} 保持原状" >&2
            return 1
        fi
        if [ "${extract_status}" != "0" ]; then
            echo "错误: 解包 ${enc_archive} 失败，${volume} 未完成恢复" >&2
            return 1
        fi
        return 0
    fi
    if [ ! -f "${BACKUP_DIR}/${archive}" ]; then
        echo "警告: 备份缺少 ${archive}，跳过 ${volume}" >&2
        return 0
    fi
    docker volume create "${PROJECT_NAME}_${volume}" >/dev/null
    docker run --rm -i -v "${PROJECT_NAME}_${volume}:/data" alpine:3.25 \
        sh -c "${RESTORE_INTO_VOLUME_SCRIPT}" -- "${owner}" < "${BACKUP_DIR}/${archive}"
}

echo "[1/6] 恢复 SeaweedFS 数据卷..."
restore_volume omninest-seaweedfs seaweedfs-data.tar.gz

echo "[2/6] 恢复 rclone 配置与本地卷（对齐 UID/GID 10001:10001）..."
restore_volume omninest-rclone rclone-config.tar.gz 10001:10001
restore_volume omninest-rclone-local rclone-local-data.tar.gz 10001:10001
restore_volume omninest-rclone-imports rclone-imports-data.tar.gz 10001:10001

echo "[3/6] 启动 PostgreSQL..."
docker compose -f "${COMPOSE_FILE}" up -d postgres
# 等待 PostgreSQL 就绪：首次初始化（建库、恢复基线卷）耗时不定，固定 sleep 会竞态失败。
attempts=0
until docker compose -f "${COMPOSE_FILE}" exec -T postgres \
        pg_isready -h 127.0.0.1 -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" >/dev/null 2>&1; do
    attempts=$((attempts + 1))
    if [ "$attempts" -ge 30 ]; then
        echo "错误: PostgreSQL 在 ${attempts} 次探测（约 60 秒）后仍未就绪" >&2
        exit 1
    fi
    sleep 2
done

echo "[4/6] 重建数据库 ${POSTGRES_DB}..."
if [ "${ENCRYPTED_BACKUP}" = "true" ]; then
    # 在 dropdb 销毁现库之前先验证 postgres.dump.enc 能完整解密，避免口令/密文损坏导致双失。
    if ! openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
        -pass env:BACKUP_PASSPHRASE -in "${BACKUP_DIR}/postgres.dump.enc" > /dev/null 2>&1; then
        echo "错误: postgres.dump.enc 解密预检失败，已中止恢复（未销毁现有数据库）" >&2
        exit 1
    fi
fi
# dropdb/recreatedb 需要连接可用；容器内本地信任认证。
# .env 的库名/用户名可能含空格或分号，统一用位置参数传入，禁止拼进 sh -c 脚本。
docker compose -f "${COMPOSE_FILE}" exec -T postgres \
    sh -c 'dropdb --if-exists -U "$1" "$2" && createdb -U "$1" "$2"' -- "${POSTGRES_USER}" "${POSTGRES_DB}"
if [ "${ENCRYPTED_BACKUP}" = "true" ]; then
    # 解密与导入同样要分别取退出码：任何一端失败都必须中止，
    # 不能以管道右端的 0 掩盖左端的解密失败。
    status_file="${WORK_TMP}/pg-decrypt.status"
    rm -f "${status_file}"
    set +e
    { openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
        -pass env:BACKUP_PASSPHRASE -in "${BACKUP_DIR}/postgres.dump.enc"
      echo $? > "${status_file}"; } \
        | docker compose -f "${COMPOSE_FILE}" exec -T postgres \
            pg_restore -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" \
                --no-owner --no-privileges --exit-on-error --single-transaction
    restore_status=$?
    set -e
    decrypt_status="$(cat "${status_file}" 2>/dev/null || echo 1)"
    rm -f "${status_file}"
    if [ "${decrypt_status}" != "0" ]; then
        echo "错误: 解密 postgres.dump.enc 失败（退出码 ${decrypt_status}）" >&2
        exit 1
    fi
    if [ "${restore_status}" != "0" ]; then
        echo "错误: pg_restore 失败（退出码 ${restore_status}），数据库未完整恢复" >&2
        exit 1
    fi
else
    # 默认行为会跳过失败对象并以 0 结束：半恢复的库看起来"恢复成功"。
    docker compose -f "${COMPOSE_FILE}" exec -T postgres \
        pg_restore -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" \
            --no-owner --no-privileges --exit-on-error --single-transaction \
        < "${BACKUP_DIR}/postgres.dump"
fi

echo "[5/6] 校验备份清单..."
sed -n '1,9p' "${BACKUP_DIR}/MANIFEST.txt"

echo "[6/6] 完成。现在可以 docker compose -f ${COMPOSE_FILE} up -d 启动全部服务。"
echo "提示：恢复后首次启动应用会执行 Flyway 基线校验；如跨版本恢复请先阅读发布说明。"
# 旧备份包可能含 lucene-search.tar.gz；文件搜索已改为数据库文件名匹配，
# 该压缩包属于可重建的派生数据，不再恢复，可直接忽略。
