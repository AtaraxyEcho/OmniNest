"""下载并安装 OmniNest 本地离线神经语音模型（双档位：极速 Matcha-TTS + 高精多音色 Kokoro）。

- 极速档（matcha-icefall-zh-en + vocos-16khz-univ.onnx，约 95 MB）：普通 x86/ARM CPU、NAS、WSL2 均可达到 RTF 0.1~0.25，实现句间 0ms 无缝衔接。
- 高精多音色档（kokoro-multi-lang-v1_0）：按宿主机 CPU SIMD 自动选择最优精度（AVX2 无 VNNI 默认 FP32 避开 int8 软件退化；ARM64 / AVX-512 VNNI 自动选 int8）。

用法示例：
  # 同时准备极速 Matcha 与高精 Kokoro（推荐，自动写入侧车容器挂载的模型卷）
  docker run --rm --volumes-from omninest-vision-sidecar \
      -v "$PWD/deploy/vision-sidecar/scripts:/scripts:ro" \
      python:3.11-slim python /scripts/download_tts_model.py

  # 仅下载极速 Matcha（约 95 MB，适合低功耗 NAS）
  python deploy/vision-sidecar/scripts/download_tts_model.py --model matcha --target-dir /app/models
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import json
import os
import platform
import shutil
import tarfile
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

HF_MIRROR_BASE = "https://hf-mirror.com"

MATCHA_SUBDIR = "matcha-icefall-zh-en"
MATCHA_HF_REPO = "csukuangfj/matcha-icefall-zh-en"
MATCHA_REQUIRED_FILES = ("model-steps-3.onnx", "vocos-16khz-univ.onnx", "tokens.txt")
MATCHA_VOCODER_URLS = (
    "https://modelscope.cn/models/dengcunqin/matcha_tts_zh_en_20251010/resolve/master/vocos-16khz-univ.onnx",
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/vocoder-models/vocos-16khz-univ.onnx",
    "https://gh-proxy.org/https://github.com/k2-fsa/sherpa-onnx/releases/download/vocoder-models/vocos-16khz-univ.onnx",
)

KOKORO_SUBDIR = "kokoro-multi-lang-v1_0"
KOKORO_FP32_REPO = "csukuangfj/kokoro-multi-lang-v1_0"
KOKORO_INT8_REPO = "csukuangfj/kokoro-int8-multi-lang-v1_0"
KOKORO_ARCHIVE_URLS_FP32 = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2",
    "https://gh-proxy.org/https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2",
)
KOKORO_ARCHIVE_URLS_INT8 = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-multi-lang-v1_0.tar.bz2",
    "https://gh-proxy.org/https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-multi-lang-v1_0.tar.bz2",
)


def _host_has_fast_int8_simd() -> bool:
    machine = platform.machine().lower()
    if machine in ("aarch64", "arm64"):
        return True
    try:
        with open("/proc/cpuinfo", "r", encoding="utf-8", errors="ignore") as handle:
            for line in handle:
                if line.lower().startswith("flags"):
                    flags = set(line.split(":", 1)[-1].split())
                    return "avx512_vnni" in flags
    except OSError:
        pass
    return False


def _verify_sha256(file_path: str, expected_hex: str) -> None:
    """校验已下载文件的 SHA-256 摘要，不匹配时立即抛出异常阻止原子替换。"""
    normalized = expected_hex.strip().lower()
    if len(normalized) != 64 or any(c not in "0123456789abcdef" for c in normalized):
        raise ValueError(f"无效的 SHA-256 摘要格式: {expected_hex!r}")
    digest = hashlib.sha256()
    with open(file_path, "rb") as handle:
        while True:
            chunk = handle.read(256 * 1024)
            if not chunk:
                break
            digest.update(chunk)
    actual = digest.hexdigest().lower()
    if actual != normalized:
        raise RuntimeError(
            f"文件 SHA-256 校验失败: {os.path.basename(file_path)} "
            f"(expected={normalized}, actual={actual})"
        )


def _load_sha256_manifest(manifest_path: str) -> dict[str, str]:
    if not manifest_path:
        return {}
    with open(manifest_path, "r", encoding="utf-8") as handle:
        raw = json.load(handle)
    if not isinstance(raw, dict):
        raise ValueError("SHA-256 清单必须是 JSON 对象（文件名 -> 十六进制摘要）")
    return {str(k): str(v).strip().lower() for k, v in raw.items() if str(v).strip()}


def _verify_staging_manifest(staging_dir: str, manifest: dict[str, str], required_files: tuple[str, ...]) -> None:
    if not manifest:
        return
    for filename in required_files:
        expected = manifest.get(filename)
        if expected:
            _verify_sha256(os.path.join(staging_dir, filename), expected)


def _download_file(url: str, dest_path: str, show_progress: bool = False) -> None:
    if not url.lower().startswith("https://"):
        raise ValueError(f"模型下载地址必须使用 https:// 协议: {url}")
    os.makedirs(os.path.dirname(dest_path), exist_ok=True)
    expected_total = 0
    downloaded = 0
    last_pct = -1
    for attempt in range(1, 6):
        headers = {"User-Agent": "OmniNest-ModelDownloader/1.1"}
        mode = "wb"
        if downloaded > 0:
            headers["Range"] = f"bytes={downloaded}-"
            mode = "ab"
        req = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                status = getattr(resp, "status", 200)
                if downloaded > 0 and status != 206:
                    downloaded = 0
                    mode = "wb"
                content_len = int(resp.headers.get("Content-Length") or "0")
                if content_len > 0:
                    expected_total = (
                        downloaded + content_len if status == 206 else content_len
                    )
                with open(dest_path, mode) as out:
                    while True:
                        chunk = resp.read(256 * 1024)
                        if not chunk:
                            break
                        out.write(chunk)
                        downloaded += len(chunk)
                        if show_progress and expected_total > 0:
                            pct = int(downloaded * 100 / expected_total)
                            if pct >= last_pct + 20 or pct == 100:
                                last_pct = pct
                                print(
                                    f"[OmniNest TTS] 下载进度: {pct}% ({downloaded / 1048576:.1f} / {expected_total / 1048576:.1f} MB)",
                                    flush=True,
                                )
            if expected_total <= 0 or downloaded >= expected_total:
                return
            print(
                f"[OmniNest TTS] 连接提前断开 ({downloaded}/{expected_total})，断点续传第 {attempt + 1} 次...",
                flush=True,
            )
        except urllib.error.HTTPError as err:
            if err.code == 416 and downloaded > 0:
                downloaded = 0
                expected_total = 0
                if os.path.exists(dest_path):
                    os.remove(dest_path)
                continue
            if attempt >= 5:
                raise
            time.sleep(min(4.0, 0.5 * attempt))
        except Exception as err:
            if attempt >= 5:
                raise
            time.sleep(min(4.0, 0.5 * attempt))
            print(
                f"[OmniNest TTS] 下载中断 ({err})，断点续传第 {attempt + 1} 次...",
                flush=True,
            )
    raise IOError(f"文件下载不完整: {downloaded}/{expected_total} bytes")


def _download_from_hf_mirror(repo: str, staging_dir: str, big_files: tuple[str, ...]) -> None:
    api_url = f"{HF_MIRROR_BASE}/api/models/{repo}"
    print(f"[OmniNest TTS] 正在从镜像获取文件清单: {api_url}", flush=True)
    req = urllib.request.Request(api_url, headers={"User-Agent": "OmniNest-ModelDownloader/1.1"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        meta = json.loads(resp.read().decode("utf-8-sig"))
    files = [
        item["rfilename"]
        for item in meta.get("siblings", [])
        if item.get("rfilename") and not item["rfilename"].startswith(".")
    ]
    if not files:
        raise RuntimeError(f"镜像返回空文件清单: {repo}")
    os.makedirs(staging_dir, exist_ok=True)
    staging_real = os.path.realpath(staging_dir)

    def fetch_one(rel_path: str) -> str:
        target = os.path.realpath(os.path.join(staging_real, rel_path))
        if not target.startswith(staging_real + os.sep):
            raise RuntimeError(f"非法文件路径: {rel_path}")
        encoded = urllib.parse.quote(rel_path, safe="/")
        file_url = f"{HF_MIRROR_BASE}/{repo}/resolve/main/{encoded}"
        is_big = rel_path in big_files
        if is_big:
            print(f"[OmniNest TTS] 正在下载权重: {repo}/{rel_path}", flush=True)
        _download_file(file_url, target, show_progress=is_big)
        return rel_path

    done = 0
    total = len(files)
    with ThreadPoolExecutor(max_workers=8) as pool:
        futures = [pool.submit(fetch_one, rel) for rel in files]
        try:
            for fut in as_completed(futures):
                fut.result()
                done += 1
                if done % 100 == 0 or done == total:
                    print(f"[OmniNest TTS] {repo} 文件同步进度: {done}/{total}", flush=True)
        except Exception:
            for fut in futures:
                fut.cancel()
            raise


def _safe_extract_tar(archive_path: str, dest_dir: str) -> None:
    dest_real = os.path.realpath(dest_dir)
    with tarfile.open(archive_path, "r:bz2") as tar:
        members = tar.getmembers()
        for member in members:
            if not (member.isfile() or member.isdir()):
                raise RuntimeError(f"压缩包包含非法条目类型: {member.name}")
            member_target = os.path.realpath(os.path.join(dest_real, member.name))
            if not (member_target == dest_real or member_target.startswith(dest_real + os.sep)):
                raise RuntimeError(f"压缩包包含非法路径穿越项: {member.name}")
        if hasattr(tarfile, "data_filter"):
            tar.extractall(path=dest_real, members=members, filter="data")
        else:
            tar.extractall(path=dest_real, members=members)


def _atomic_swap_dir(staging_dir: str, final_dir: str) -> None:
    backup_dir = final_dir + ".old"
    if os.path.exists(backup_dir):
        shutil.rmtree(backup_dir)
    moved_existing = False
    if os.path.exists(final_dir):
        os.replace(final_dir, backup_dir)
        moved_existing = True
    try:
        os.replace(staging_dir, final_dir)
    except Exception:
        if moved_existing and os.path.exists(backup_dir) and not os.path.exists(final_dir):
            os.replace(backup_dir, final_dir)
        raise
    if moved_existing and os.path.exists(backup_dir):
        shutil.rmtree(backup_dir, ignore_errors=True)


def _install_matcha(
    target_root: str,
    force: bool,
    sha256_manifest: dict[str, str] | None = None,
) -> None:
    final_dir = os.path.join(target_root, MATCHA_SUBDIR)
    if not force and all(os.path.isfile(os.path.join(final_dir, f)) for f in MATCHA_REQUIRED_FILES):
        print(f"[OmniNest TTS] 极速 Matcha 模型已就绪: {final_dir}", flush=True)
        return

    staging_dir = final_dir + ".staging"
    if os.path.exists(staging_dir):
        shutil.rmtree(staging_dir)
    try:
        _download_from_hf_mirror(
            MATCHA_HF_REPO,
            staging_dir,
            big_files=("model-steps-3.onnx",),
        )
        vocoder_path = os.path.join(staging_dir, "vocos-16khz-univ.onnx")
        last_err: Exception | None = None
        for url in MATCHA_VOCODER_URLS:
            try:
                print(f"[OmniNest TTS] 正在下载 Matcha 声码器: {url}", flush=True)
                _download_file(url, vocoder_path, show_progress=True)
                last_err = None
                break
            except Exception as err:
                last_err = err
                print(f"[OmniNest TTS] 声码器源失败 ({url}): {err}", flush=True)
        if last_err is not None:
            raise RuntimeError(f"Matcha 声码器下载失败: {last_err}")

        for filename in MATCHA_REQUIRED_FILES:
            if not os.path.isfile(os.path.join(staging_dir, filename)):
                raise RuntimeError(f"Matcha 模型缺少必需文件: {filename}")
        _verify_staging_manifest(staging_dir, sha256_manifest or {}, MATCHA_REQUIRED_FILES)
        _atomic_swap_dir(staging_dir, final_dir)
        print(f"[OmniNest TTS] 极速 Matcha 模型安装完成: {final_dir}", flush=True)
    except Exception:
        if os.path.exists(staging_dir):
            shutil.rmtree(staging_dir, ignore_errors=True)
        raise


def _install_kokoro(
    target_root: str,
    precision: str,
    custom_url: str,
    force: bool,
    expected_archive_sha256: str = "",
    sha256_manifest: dict[str, str] | None = None,
) -> None:
    use_int8 = (precision == "int8") or (precision == "auto" and _host_has_fast_int8_simd())
    model_file = "model.int8.onnx" if use_int8 else "model.onnx"
    repo = KOKORO_INT8_REPO if use_int8 else KOKORO_FP32_REPO
    final_dir = os.path.join(target_root, KOKORO_SUBDIR)
    required = (model_file, "voices.bin", "tokens.txt")

    if not force and all(os.path.isfile(os.path.join(final_dir, f)) for f in required):
        print(f"[OmniNest TTS] 高精 Kokoro ({model_file}) 已就绪: {final_dir}", flush=True)
        return

    staging_dir = final_dir + ".staging"
    if os.path.exists(staging_dir):
        shutil.rmtree(staging_dir)
    try:
        if custom_url:
            if not custom_url.lower().startswith("https://"):
                raise ValueError("自定义模型下载地址必须使用 https:// 协议")
            with tempfile.TemporaryDirectory(prefix="omninest_kokoro_") as tmp:
                archive = os.path.join(tmp, "kokoro.tar.bz2")
                _download_file(custom_url, archive, show_progress=True)
                if expected_archive_sha256:
                    _verify_sha256(archive, expected_archive_sha256)
                ext = os.path.join(tmp, "extracted")
                os.makedirs(ext, exist_ok=True)
                _safe_extract_tar(archive, ext)
                sub = next(
                    (
                        os.path.join(ext, name)
                        for name in os.listdir(ext)
                        if os.path.isdir(os.path.join(ext, name))
                    ),
                    ext,
                )
                shutil.copytree(sub, staging_dir)
        else:
            try:
                _download_from_hf_mirror(
                    repo,
                    staging_dir,
                    big_files=(model_file, "voices.bin"),
                )
            except Exception as mirror_err:
                print(f"[OmniNest TTS] 镜像拉取失败，回落压缩包: {mirror_err}", flush=True)
                if os.path.exists(staging_dir):
                    shutil.rmtree(staging_dir)
                archive_urls = KOKORO_ARCHIVE_URLS_INT8 if use_int8 else KOKORO_ARCHIVE_URLS_FP32
                with tempfile.TemporaryDirectory(prefix="omninest_kokoro_") as tmp:
                    archive = os.path.join(tmp, "kokoro.tar.bz2")
                    last_err: Exception | None = None
                    for url in archive_urls:
                        try:
                            _download_file(url, archive, show_progress=True)
                            last_err = None
                            break
                        except Exception as err:
                            last_err = err
                    if last_err is not None:
                        raise RuntimeError(f"Kokoro 压缩包全部源失败: {last_err}")
                    ext = os.path.join(tmp, "extracted")
                    os.makedirs(ext, exist_ok=True)
                    _safe_extract_tar(archive, ext)
                    sub = next(
                        (
                            os.path.join(ext, name)
                            for name in os.listdir(ext)
                            if os.path.isdir(os.path.join(ext, name))
                        ),
                        ext,
                    )
                    shutil.copytree(sub, staging_dir)

        for filename in required:
            if not os.path.isfile(os.path.join(staging_dir, filename)):
                raise RuntimeError(f"Kokoro 模型缺少必需文件: {filename}")
        _verify_staging_manifest(staging_dir, sha256_manifest or {}, required)
        _atomic_swap_dir(staging_dir, final_dir)
        print(f"[OmniNest TTS] 高精 Kokoro ({model_file}) 安装完成: {final_dir}", flush=True)
    except Exception:
        if os.path.exists(staging_dir):
            shutil.rmtree(staging_dir, ignore_errors=True)
        raise


def main() -> int:
    parser = argparse.ArgumentParser(description="准备 OmniNest 本地离线神经语音模型（Matcha + Kokoro）")
    parser.add_argument(
        "--target-dir",
        default=os.environ.get("AI_MODEL_DIR", "/app/models"),
        help="模型根目录（默认 /app/models）",
    )
    parser.add_argument(
        "--model",
        choices=("all", "matcha", "kokoro"),
        default="all",
        help="下载范围：all（极速 Matcha + 高精 Kokoro，默认）、matcha（仅极速档）、kokoro（仅高精档）",
    )
    parser.add_argument(
        "--precision",
        choices=("auto", "fp32", "int8"),
        default="auto",
        help="Kokoro 精度：auto（按 CPU SIMD 自动选，非 VNNI 选 fp32，ARM/VNNI 选 int8）、fp32、int8",
    )
    parser.add_argument(
        "--url",
        default="",
        help="可选：自定义 Kokoro 压缩包下载地址（仅允许 https://）",
    )
    parser.add_argument(
        "--sha256",
        default="",
        help="可选：自定义 --url 压缩包的预期 SHA-256 摘要（不匹配时拒绝安装）",
    )
    parser.add_argument(
        "--sha256-manifest",
        default="",
        help="可选：模型必需文件 SHA-256 校验清单 JSON 路径（不匹配时拒绝安装）",
    )
    parser.add_argument("--force", action="store_true", help="已存在时强制重新下载覆盖")
    args = parser.parse_args()

    manifest = _load_sha256_manifest(args.sha256_manifest.strip())
    os.makedirs(args.target_dir, exist_ok=True)
    if args.model in ("all", "matcha"):
        _install_matcha(args.target_dir, force=args.force, sha256_manifest=manifest)
    if args.model in ("all", "kokoro"):
        _install_kokoro(
            args.target_dir,
            precision=args.precision,
            custom_url=args.url.strip(),
            force=args.force,
            expected_archive_sha256=args.sha256.strip(),
            sha256_manifest=manifest,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
