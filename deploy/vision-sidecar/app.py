"""
OmniNest 图像识别侧车服务。
提供基于 ONNX Runtime 的 RapidOCR 文字提取与双档位视觉多标签识别。
"""

import asyncio
from collections import OrderedDict
import ctypes
import gc
import hashlib
import hmac
import io
import logging
import os
import platform
import re
import threading
import time
import wave
from asyncio import Semaphore, to_thread
from contextlib import asynccontextmanager
from typing import Annotated, Dict, List, Optional, Tuple

import cv2
import numpy as np
import onnxruntime as ort
from fastapi import Depends, FastAPI, File, Header, HTTPException, Query, Request, UploadFile
from fastapi.responses import JSONResponse, Response
from PIL import Image, ImageOps
from pydantic import BaseModel, Field
from rapidocr_onnxruntime import RapidOCR

try:
    import sherpa_onnx  # type: ignore[import-not-found]
except ImportError:
    sherpa_onnx = None

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("omninest-vision-sidecar")

SIDECAR_TIMESTAMP_HEADER = "X-OmniNest-Timestamp"
SIDECAR_SIGNATURE_HEADER = "X-OmniNest-Signature"
SIDECAR_NONCE_HEADER = "X-OmniNest-Nonce"
# 签名载荷含查询串与一次性 nonce 的那一版；两侧必须同版本发布。
SIGNATURE_PROTOCOL = "v3"
SIDECAR_CLOCK_SKEW_SECONDS = 300
# nonce 只需覆盖时间戳可接受的整个窗口；窗口外的请求会先被时钟校验拒绝。
NONCE_TTL_SECONDS = SIDECAR_CLOCK_SKEW_SECONDS * 2 + 60
MAX_TRACKED_NONCES = 100_000
_NONCE_PATTERN = re.compile(r"[A-Za-z0-9_-]{16,128}")
_nonce_lock = threading.Lock()
# 插入顺序即过期时间顺序（TTL 固定），队首永远是最早过期的条目；
# 用 dict 时满载淘汰要全表扫描并阻塞 _nonce_lock，是单请求就能触发的拒绝服务面。
_seen_nonces: OrderedDict[str, float] = OrderedDict()
SIDECAR_SECRET = os.environ.get("OMNINEST_AI_SIDECAR_SECRET", "").strip()
MAX_IMAGE_BYTES = int(os.environ.get("AI_MAX_IMAGE_BYTES", str(64 * 1024 * 1024)))
MAX_IMAGE_WIDTH = int(os.environ.get("AI_MAX_IMAGE_WIDTH", "30000"))
MAX_IMAGE_HEIGHT = int(os.environ.get("AI_MAX_IMAGE_HEIGHT", "30000"))
MAX_IMAGE_PIXELS = int(os.environ.get("AI_MAX_IMAGE_PIXELS", "100000000"))
Image.MAX_IMAGE_PIXELS = MAX_IMAGE_PIXELS
# OCR 检测长边本身就是 2048；超过该尺寸再保留原图只会放大解码峰值。
# 先按长边缩放再转 BGR，避免 1 亿像素同时持有 RGB 与 OpenCV 两份全尺寸数组。
DECODE_MAX_SIDE = max(256, int(os.environ.get("AI_DECODE_MAX_SIDE", "2048")))

MAX_CONCURRENT_INFERENCES = max(1, int(os.environ.get("AI_MAX_CONCURRENT_INFERENCES", "1")))
SIDECAR_SLOT_WAIT_TIMEOUT_SEC = max(
    0.5, float(os.environ.get("SIDECAR_SLOT_WAIT_TIMEOUT_SEC", "15.0"))
)
ORT_INTRA_THREADS = max(1, int(os.environ.get("AI_ORT_INTRA_THREADS", "2")))
# GPU 开关：显式启用时才把 CUDA 放在 CPU 前；CUDA 不可用时 ORT 会回落到第二个 provider。
VISION_ENABLE_GPU = os.environ.get("VISION_ENABLE_GPU", "false").strip().lower() in {
    "1",
    "true",
    "yes",
    "on",
}
VISION_EXECUTION_PROVIDERS = (
    ["CUDAExecutionProvider", "CPUExecutionProvider"]
    if VISION_ENABLE_GPU
    else ["CPUExecutionProvider"]
)
UPLOAD_READ_CHUNK_SIZE = 1024 * 1024
MIN_RAM_PLUS_CONTAINER_BYTES = 2 * 1024 * 1024 * 1024


def _read_cgroup_memory_limit() -> Optional[int]:
    """读取容器 cgroup v2/v1 内存上限（字节），无限制或宿主机直跑时返回 None。"""
    for path in ("/sys/fs/cgroup/memory.max", "/sys/fs/cgroup/memory/memory.limit_in_bytes"):
        if os.path.isfile(path):
            try:
                with open(path, "r", encoding="utf-8") as handle:
                    raw = handle.read().strip()
                if raw and raw != "max":
                    value = int(raw)
                    if 0 < value < (1 << 60):
                        return value
            except (OSError, ValueError):
                pass
    return None


def _resolve_safe_vision_profile() -> str:
    requested = os.environ.get("AI_VISION_PROFILE", "lightweight").strip().lower()
    if requested == "ram_plus_int8":
        memory_limit = _read_cgroup_memory_limit()
        if memory_limit is not None and memory_limit < MIN_RAM_PLUS_CONTAINER_BYTES:
            logger.warning(
                "容器内存限制 (%d MB) 低于 RAM++ 最低准入要求 (2048 MB)，已自动降级为 lightweight 档位",
                memory_limit // (1024 * 1024),
            )
            return "lightweight"
    return requested if requested in ("lightweight", "ram_plus_int8") else "lightweight"


VISION_PROFILE = _resolve_safe_vision_profile()
MODEL_DIR = os.environ.get("AI_MODEL_DIR", "/app/models")

LIGHTWEIGHT_VISION_ONNX_PATH = os.environ.get(
    "AI_LIGHTWEIGHT_ONNX_PATH",
    os.path.join(MODEL_DIR, "mobileclip2_s0_vision_fp32.onnx"),
)
LIGHTWEIGHT_TEXT_EMBEDS_PATH = os.environ.get(
    "AI_LIGHTWEIGHT_EMBEDS_PATH",
    os.path.join(MODEL_DIR, "policy_text_embeds.npz"),
)
LIGHTWEIGHT_LOGIT_SCALE = float(os.environ.get("AI_LIGHTWEIGHT_LOGIT_SCALE", "14.28"))
# 实测 MobileCLIP2-S0 与 40 条受控 prompt 的余弦分布：无意义图像的上沿是 0.12-0.16，
# 命中的标签落在 0.23-0.29。0.18 取在两者之间，作为相似度到置信度的映射中点。
LIGHTWEIGHT_SIMILARITY_MIDPOINT = 0.18
LIGHTWEIGHT_SUBJECT_MIN_SIMILARITY = float(
    os.environ.get("AI_LIGHTWEIGHT_SUBJECT_MIN_SIMILARITY", "0.24")
)

RAM_ONNX_PATH = os.environ.get(
    "AI_RAM_ONNX_PATH",
    os.path.join(MODEL_DIR, "ram_plus_swin_base_int8.onnx"),
)
RAM_TAGS_PATH = os.environ.get(
    "AI_RAM_TAGS_PATH",
    os.path.join(MODEL_DIR, "ram_tag_list_zh_en.txt"),
)
RAM_IDLE_TTL_SECONDS = max(30, int(os.environ.get("AI_RAM_IDLE_TTL_SECONDS", "180")))
TTS_MODEL_DIR = os.environ.get(
    "AI_TTS_MODEL_DIR",
    os.path.join(MODEL_DIR, "kokoro-multi-lang-v1_0"),
)
TTS_LEGACY_KOKORO_DIR = os.path.join(MODEL_DIR, "kokoro-int8-multi-lang-v1_0")
TTS_MATCHA_MODEL_DIR = os.environ.get(
    "AI_TTS_MATCHA_MODEL_DIR",
    os.path.join(MODEL_DIR, "matcha-icefall-zh-en"),
)
TTS_IDLE_TTL_SECONDS = max(30, int(os.environ.get("AI_TTS_IDLE_TTL_SECONDS", "180")))
TTS_KOKORO_PRECISION = os.environ.get("AI_TTS_KOKORO_PRECISION", "auto").strip().lower()
TTS_SLOT_WAIT_TIMEOUT_SEC = max(SIDECAR_SLOT_WAIT_TIMEOUT_SEC, 35.0)
TTS_MAX_TEXT_CHARS = 1200


def _host_has_fast_int8_simd() -> bool:
    """判断当前 CPU 是否具备高效 int8 SIMD（ARM64 NEON 或 x86 AVX-512 VNNI）。

    仅支持 AVX2 而无 AVX-512 VNNI 的主流桌面/NAS x86 处理器运行 int8 动态量化算子时
    会退化为慢速路径，往往比原生 FP32 慢 3~5 倍。
    """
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


def _prefer_int8_kokoro() -> bool:
    if TTS_KOKORO_PRECISION == "int8":
        return True
    if TTS_KOKORO_PRECISION == "fp32":
        return False
    return _host_has_fast_int8_simd()


def _resolve_tts_num_threads(is_int8_model: bool) -> int:
    explicit = os.environ.get("AI_TTS_NUM_THREADS", "").strip()
    if explicit:
        return max(1, int(explicit))
    # int8 无 VNNI 时 2 线程最优（避免 OpenMP 争用）；FP32（Matcha / Kokoro FP32）使用 4 线程加速明显。
    if is_int8_model and not _host_has_fast_int8_simd():
        return ORT_INTRA_THREADS
    return min(4, max(ORT_INTRA_THREADS, (os.cpu_count() or 4) // 2))


# 极速中英离线音色标识（底层路由至 Matcha-TTS + Vocos，普通 CPU RTF 约 0.1~0.25）。
MATCHA_VOICE_ID = "matcha_zh_en"

# Kokoro multi-lang v1.0 官方说话人编码映射（覆盖常用中文与英文音色）。
KOKORO_VOICE_TO_SID: Dict[str, int] = {
    "af_alloy": 0,
    "af_aoede": 1,
    "af_bella": 2,
    "af_heart": 3,
    "af_jessica": 4,
    "af_kore": 5,
    "af_nicole": 6,
    "af_nova": 7,
    "af_river": 8,
    "af_sarah": 9,
    "af_sky": 10,
    "am_adam": 11,
    "am_echo": 12,
    "am_eric": 13,
    "am_fenrir": 14,
    "am_liam": 15,
    "am_michael": 16,
    "am_onyx": 17,
    "am_puck": 18,
    "am_santa": 19,
    "bf_alice": 20,
    "bf_emma": 21,
    "bf_isabella": 22,
    "bf_lily": 23,
    "bm_daniel": 24,
    "bm_fable": 25,
    "bm_george": 26,
    "bm_lewis": 27,
    "jf_alpha": 37,
    "jm_kumo": 41,
    "zf_xiaobei": 45,
    "zf_xiaoni": 46,
    "zf_xiaoxiao": 47,
    "zf_xiaoyi": 48,
    "zm_yunjian": 49,
    "zm_yunxi": 50,
    "zm_yunxia": 51,
    "zm_yunyang": 52,
}
DEFAULT_KOKORO_VOICE = "zf_xiaoxiao"
DEFAULT_SIDECAR_VOICE = MATCHA_VOICE_ID


def _collect_rule_fsts(base_dir: str) -> str:
    fsts = [
        os.path.join(base_dir, name)
        for name in ("date-zh.fst", "number-zh.fst", "phone-zh.fst")
        if os.path.isfile(os.path.join(base_dir, name))
    ]
    return ",".join(fsts)


def _resolve_matcha_model_paths() -> Tuple[str, str, str, str, str, str, str]:
    base = TTS_MATCHA_MODEL_DIR
    acoustic = os.path.join(base, "model-steps-3.onnx")
    vocoder = os.path.join(base, "vocos-16khz-univ.onnx")
    tokens = os.path.join(base, "tokens.txt")
    lexicon = os.path.join(base, "lexicon.txt")
    data_dir = os.path.join(base, "espeak-ng-data")
    dict_dir = os.path.join(base, "dict")
    return (
        acoustic,
        vocoder,
        tokens,
        lexicon if os.path.isfile(lexicon) else "",
        data_dir if os.path.isdir(data_dir) else "",
        dict_dir if os.path.isdir(dict_dir) else "",
        _collect_rule_fsts(base),
    )


def _resolve_kokoro_model_paths() -> Tuple[str, str, str, str, str, str, str, bool]:
    prefer_int8 = _prefer_int8_kokoro()
    candidates = [TTS_MODEL_DIR]
    if TTS_LEGACY_KOKORO_DIR not in candidates:
        candidates.append(TTS_LEGACY_KOKORO_DIR)

    # 先按本机 SIMD 偏好顺序寻找精确匹配的模型文件（非 VNNI 优先 FP32，ARM/VNNI 优先 INT8）。
    preferred_names = ("model.int8.onnx", "model.onnx") if prefer_int8 else ("model.onnx", "model.int8.onnx")
    chosen_dir = TTS_MODEL_DIR
    chosen_model = os.path.join(TTS_MODEL_DIR, preferred_names[0])
    chosen_is_int8 = preferred_names[0].endswith(".int8.onnx")
    found = False
    for model_name in preferred_names:
        for directory in candidates:
            candidate_model = os.path.join(directory, model_name)
            if (
                os.path.isfile(candidate_model)
                and os.path.isfile(os.path.join(directory, "voices.bin"))
                and os.path.isfile(os.path.join(directory, "tokens.txt"))
            ):
                chosen_dir = directory
                chosen_model = candidate_model
                chosen_is_int8 = model_name.endswith(".int8.onnx")
                found = True
                break
        if found:
            break

    voices_path = os.path.join(chosen_dir, "voices.bin")
    tokens_path = os.path.join(chosen_dir, "tokens.txt")
    data_dir = os.path.join(chosen_dir, "espeak-ng-data")
    dict_dir = os.path.join(chosen_dir, "dict")
    lexicon_candidates = [
        os.path.join(chosen_dir, name)
        for name in ("lexicon-us-en.txt", "lexicon-zh.txt")
        if os.path.isfile(os.path.join(chosen_dir, name))
    ]
    return (
        chosen_model,
        voices_path,
        tokens_path,
        data_dir if os.path.isdir(data_dir) else "",
        dict_dir if os.path.isdir(dict_dir) else "",
        ",".join(lexicon_candidates),
        _collect_rule_fsts(chosen_dir),
        chosen_is_int8,
    )


def _matcha_model_ready() -> bool:
    if sherpa_onnx is None:
        return False
    acoustic, vocoder, tokens, _, _, _, _ = _resolve_matcha_model_paths()
    return (
        os.path.isfile(acoustic)
        and os.path.isfile(vocoder)
        and os.path.isfile(tokens)
    )


def _kokoro_model_ready() -> bool:
    if sherpa_onnx is None:
        return False
    model_path, voices_path, tokens_path, _, _, _, _, _ = _resolve_kokoro_model_paths()
    return (
        os.path.isfile(model_path)
        and os.path.isfile(voices_path)
        and os.path.isfile(tokens_path)
    )


def _tts_model_ready() -> bool:
    return _matcha_model_ready() or _kokoro_model_ready()


def _select_tts_engine_kind(voice: Optional[str]) -> str:
    """根据音色编码与本地已安装模型决定使用极速 Matcha 还是高精多音色 Kokoro。"""
    normalized = (voice or "").strip().lower()
    wants_matcha = not normalized or normalized == MATCHA_VOICE_ID or normalized.startswith("matcha")
    matcha_ok = _matcha_model_ready()
    kokoro_ok = _kokoro_model_ready()
    if wants_matcha:
        return "matcha" if matcha_ok or not kokoro_ok else "kokoro"
    return "kokoro" if kokoro_ok or not matcha_ok else "matcha"


def _resolve_kokoro_sid(voice: Optional[str]) -> int:
    if not voice:
        return KOKORO_VOICE_TO_SID[DEFAULT_KOKORO_VOICE]
    normalized = voice.strip().lower()
    if normalized in KOKORO_VOICE_TO_SID:
        return KOKORO_VOICE_TO_SID[normalized]
    if normalized.isascii() and normalized.isdigit():
        sid = int(normalized)
        if 0 <= sid <= 52:
            return sid
    return KOKORO_VOICE_TO_SID[DEFAULT_KOKORO_VOICE]


def _trim_tts_silence(samples: np.ndarray, sample_rate: int) -> np.ndarray:
    """裁去模型句首/句尾过长空白静音（保留 30ms 前导 + 70ms 自然尾气），显著收紧句间衔接。"""
    min_trim_samples = int(sample_rate * 0.25)
    if samples.size <= min_trim_samples:
        return samples
    active = np.flatnonzero(np.abs(samples) > 0.008)
    if active.size == 0:
        return samples
    lead_margin = int(sample_rate * 0.03)
    tail_margin = int(sample_rate * 0.07)
    start = max(0, int(active[0]) - lead_margin)
    end = min(samples.size, int(active[-1]) + 1 + tail_margin)
    if end - start < int(sample_rate * 0.08):
        return samples
    trimmed = samples[start:end].copy()
    fade = min(int(sample_rate * 0.005), trimmed.size // 4)
    if fade > 1:
        ramp = np.linspace(0.0, 1.0, fade, dtype=np.float32)
        trimmed[:fade] *= ramp
        trimmed[-fade:] *= ramp[::-1]
    return trimmed


def _pcm_float_to_wav_bytes(samples: np.ndarray, sample_rate: int) -> bytes:
    arr = np.asarray(samples, dtype=np.float32).reshape(-1)
    if arr.size == 0:
        raise ValueError("TTS 模型未生成有效音频样本")
    if isinstance(sample_rate, bool) or not isinstance(sample_rate, (int, np.integer)):
        raise ValueError("TTS 模型采样率非法")
    rate = int(sample_rate)
    if rate <= 0 or rate > 192000:
        raise ValueError(f"TTS 模型采样率越界: {rate}")
    sanitized = np.nan_to_num(arr, nan=0.0, posinf=1.0, neginf=-1.0)
    clipped = np.clip(sanitized, -1.0, 1.0)
    trimmed = _trim_tts_silence(clipped, rate)
    pcm16 = (trimmed * 32767.0).astype("<i2")
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(rate)
        wav_file.writeframes(pcm16.tobytes())
    return buffer.getvalue()


def _vision_model_state(profile: str) -> str:
    """返回当前视觉档位所需模型文件是否齐全，用于阻止缺模型结果被误判为已完成。"""
    if profile == "ram_plus_int8":
        required_paths = (RAM_ONNX_PATH, RAM_TAGS_PATH)
    else:
        required_paths = (LIGHTWEIGHT_VISION_ONNX_PATH, LIGHTWEIGHT_TEXT_EMBEDS_PATH)
    return "ready" if all(os.path.isfile(path) for path in required_paths) else "missing"


def current_vision_pipeline_version() -> str:
    """模型目录可能在容器启动后才挂载，版本串必须在每次响应时重新计算。

    对外版本号使用不透明指纹：模型档位与文件是否齐全属于内部诊断信息，
    但其中任一变化都必须改变版本串，才能触发依赖版本比对的重新分析。
    """
    descriptor = f"{VISION_PROFILE}:{_vision_model_state(VISION_PROFILE)}"
    digest = hashlib.sha256(descriptor.encode("utf-8")).hexdigest()[:12]
    return f"vision-v7-{digest}"


def current_content_pipeline_version() -> str:
    return f"{current_vision_pipeline_version()}+{OCR_PIPELINE_VERSION}"


OCR_DET_LIMIT_SIDE_LEN = int(os.environ.get("AI_OCR_DET_LIMIT_SIDE_LEN", "2048"))
OCR_MIN_SCORE = float(os.environ.get("AI_OCR_MIN_SCORE", "0.65"))
OCR_SMALL_BOX_MIN_SCORE = float(os.environ.get("AI_OCR_SMALL_BOX_MIN_SCORE", "0.78"))
OCR_NORMAL_BOX_SIDE = float(os.environ.get("AI_OCR_NORMAL_BOX_SIDE", "12.0"))
OCR_MIN_BOX_SIDE = float(os.environ.get("AI_OCR_MIN_BOX_SIDE", "8.0"))
OCR_MAX_BOXES = int(os.environ.get("AI_OCR_MAX_BOXES", "40"))
OCR_MAX_TEXT_CHARS = int(os.environ.get("AI_OCR_MAX_TEXT_CHARS", "4000"))

CONTENT_ANALYSIS_SCHEMA_VERSION = 2
OCR_PIPELINE_VERSION = "ppocr-v4-onnx-v1"

inference_slots = Semaphore(MAX_CONCURRENT_INFERENCES)

_libc_malloc_trim = None
try:
    _libc = ctypes.CDLL("libc.so.6")
    if hasattr(_libc, "malloc_trim"):
        _libc.malloc_trim.argtypes = [ctypes.c_size_t]
        _libc.malloc_trim.restype = ctypes.c_int
        _libc_malloc_trim = _libc.malloc_trim
        logger.info("已启用 glibc malloc_trim(0) 原生堆内存回收支持")
except (OSError, AttributeError) as exception:
    logger.warning("当前运行环境未检测到 glibc libc.so.6 malloc_trim: %s", exception)


def _trim_native_heap() -> None:
    if _libc_malloc_trim is not None:
        try:
            _libc_malloc_trim(0)
        except Exception as exception:
            logger.debug("执行 malloc_trim(0) 失败: %s", exception)


def _build_restricted_session_options() -> ort.SessionOptions:
    """显式关闭 CPU Memory Arena 与 MemPattern，防止 RSS 膨胀。"""
    options = ort.SessionOptions()
    options.intra_op_num_threads = ORT_INTRA_THREADS
    options.inter_op_num_threads = 1
    options.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
    options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    options.enable_cpu_mem_arena = False
    options.enable_mem_pattern = False
    return options


# RAM++ 开放集英文原始词归一化为 PhotoLabelPolicy 的受控 (namespace, code)。
# STYLE:screenshot/document 完全由 RapidOCR 版面分析产出，不由自然图像模型触发。
RAW_TAG_TO_POLICY_CODE: Dict[str, Tuple[str, str]] = {
    "person": ("SUBJECT", "person"), "man": ("SUBJECT", "person"), "woman": ("SUBJECT", "person"),
    "child": ("SUBJECT", "person"), "girl": ("SUBJECT", "person"), "boy": ("SUBJECT", "person"),
    "cat": ("SUBJECT", "cat"), "kitten": ("SUBJECT", "cat"),
    "dog": ("SUBJECT", "dog"), "puppy": ("SUBJECT", "dog"),
    "bird": ("SUBJECT", "bird"), "horse": ("SUBJECT", "horse"), "sheep": ("SUBJECT", "sheep"),
    "cow": ("SUBJECT", "cow"), "elephant": ("SUBJECT", "elephant"), "bear": ("SUBJECT", "bear"),
    "zebra": ("SUBJECT", "zebra"), "giraffe": ("SUBJECT", "giraffe"),
    "car": ("SUBJECT", "vehicle"), "bus": ("SUBJECT", "vehicle"), "train": ("SUBJECT", "vehicle"),
    "bicycle": ("SUBJECT", "vehicle"), "motorcycle": ("SUBJECT", "vehicle"),
    "vehicle": ("SUBJECT", "vehicle"),
    "food": ("SUBJECT", "food"), "dish": ("SUBJECT", "food"), "dessert": ("SUBJECT", "food"),
    "fruit": ("SUBJECT", "food"),
    "plant": ("SUBJECT", "plant"), "flower": ("SUBJECT", "plant"), "tree": ("SUBJECT", "plant"),
    "book": ("SUBJECT", "book"),
    "indoor": ("SCENE", "indoor"), "outdoor": ("SCENE", "outdoor"), "nature": ("SCENE", "nature"),
    "urban": ("SCENE", "urban"), "beach": ("SCENE", "beach"), "mountain": ("SCENE", "mountain"),
    "forest": ("SCENE", "forest"), "lake": ("SCENE", "lake"), "ocean": ("SCENE", "ocean"),
    "river": ("SCENE", "river"), "office": ("SCENE", "office"), "restaurant": ("SCENE", "restaurant"),
    "kitchen": ("SCENE", "kitchen"), "bedroom": ("SCENE", "bedroom"),
    "classroom": ("SCENE", "classroom"), "city": ("SCENE", "city"), "street": ("SCENE", "street"),
    "park": ("SCENE", "park"), "stadium": ("SCENE", "stadium"), "night": ("SCENE", "night"),
    "photograph": ("STYLE", "photograph"), "illustration": ("STYLE", "illustration"),
    "drawing": ("STYLE", "illustration"), "sketch": ("STYLE", "illustration"),
    "anime": ("STYLE", "anime"), "cartoon": ("STYLE", "anime"), "comic": ("STYLE", "anime"),
    "3d_render": ("STYLE", "3d_render"), "artwork": ("STYLE", "artwork"),
    "painting": ("STYLE", "artwork"),
}


class ModelLifecycleManager:
    """管理 RapidOCR、轻量常驻视觉模型与 RAM++ 按需懒加载/空闲卸载。"""

    DEFAULT_IMAGE_MEAN = np.zeros((1, 1, 3), dtype=np.float32)
    DEFAULT_IMAGE_STD = np.ones((1, 1, 3), dtype=np.float32)

    def __init__(self) -> None:
        self._lock = threading.Lock()
        # RapidOCR 单例内部状态不是线程安全的；即使把并发档位调高，也不能并发调用。
        self._ocr_inference_lock = threading.Lock()
        self._ocr: Optional[RapidOCR] = None
        self._lw_session: Optional[ort.InferenceSession] = None
        self._lw_labels: List[Tuple[str, str]] = []
        self._lw_text_embeds: Optional[np.ndarray] = None
        self._lw_image_mean = self.DEFAULT_IMAGE_MEAN.copy()
        self._lw_image_std = self.DEFAULT_IMAGE_STD.copy()
        self._ram_session: Optional[ort.InferenceSession] = None
        self._ram_tags: List[Tuple[str, str]] = []
        self._ram_last_used: float = 0.0
        self._tts_inference_lock = threading.Lock()
        self._tts_engine = None
        self._tts_engine_kind: Optional[str] = None
        self._tts_last_used: float = 0.0
        self._lw_missing_logged = False
        self._ram_missing_logged = False

    def get_ocr(self) -> RapidOCR:
        if self._ocr is None:
            with self._lock:
                if self._ocr is None:
                    logger.info(
                        "初始化 RapidOCR (PP-OCRv4 ONNX, det_limit_side_len=%s)",
                        OCR_DET_LIMIT_SIDE_LEN,
                    )
                    self._ocr = RapidOCR(
                        det_use_cuda=VISION_ENABLE_GPU,
                        cls_use_cuda=VISION_ENABLE_GPU,
                        rec_use_cuda=VISION_ENABLE_GPU,
                        det_limit_side_len=OCR_DET_LIMIT_SIDE_LEN,
                        det_limit_type="max",
                        intra_op_num_threads=ORT_INTRA_THREADS,
                    )
        return self._ocr

    def run_ocr(self, bgr: np.ndarray):
        """串行执行 RapidOCR 推理，避免多线程共享单例内部状态。"""
        with self._ocr_inference_lock:
            return self.get_ocr()(bgr)

    def acquire_lightweight_vision(
        self,
    ) -> Tuple[
        Optional[ort.InferenceSession],
        List[Tuple[str, str]],
        Optional[np.ndarray],
        np.ndarray,
        np.ndarray,
    ]:
        if not os.path.isfile(LIGHTWEIGHT_VISION_ONNX_PATH) or not os.path.isfile(
            LIGHTWEIGHT_TEXT_EMBEDS_PATH
        ):
            if not self._lw_missing_logged:
                self._lw_missing_logged = True
                logger.warning(
                    "Lightweight 视觉模型或嵌入文件缺失，视觉标签暂不可用: onnx=%s, embeds=%s",
                    LIGHTWEIGHT_VISION_ONNX_PATH,
                    LIGHTWEIGHT_TEXT_EMBEDS_PATH,
                )
            return None, [], None, self.DEFAULT_IMAGE_MEAN.copy(), self.DEFAULT_IMAGE_STD.copy()
        if self._lw_session is None:
            with self._lock:
                if self._lw_session is None:
                    started_at = time.monotonic()
                    options = _build_restricted_session_options()
                    session = ort.InferenceSession(
                        LIGHTWEIGHT_VISION_ONNX_PATH,
                        sess_options=options,
                        providers=VISION_EXECUTION_PROVIDERS,
                    )
                    with np.load(LIGHTWEIGHT_TEXT_EMBEDS_PATH, allow_pickle=False) as data:
                        namespaces = [str(value) for value in data["namespaces"]]
                        codes = [str(value) for value in data["codes"]]
                        embeddings = np.asarray(data["embeddings"], dtype=np.float32)
                        norms = np.linalg.norm(embeddings, axis=1, keepdims=True)
                        embeds = embeddings / np.clip(norms, 1e-6, None)
                        labels = list(zip(namespaces, codes))
                        mean = data["image_mean"] if "image_mean" in data else self.DEFAULT_IMAGE_MEAN
                        std = data["image_std"] if "image_std" in data else self.DEFAULT_IMAGE_STD
                        image_mean = np.asarray(mean, dtype=np.float32).reshape(1, 1, 3)
                        image_std = np.asarray(std, dtype=np.float32).reshape(1, 1, 3)
                    # 先写入所有配套字段，最后发布 _lw_session，避免无锁快路径观察到半初始化状态。
                    self._lw_text_embeds = embeds
                    self._lw_labels = labels
                    self._lw_image_mean = image_mean
                    self._lw_image_std = image_std
                    self._lw_session = session
                    logger.info(
                        "Lightweight 视觉模型加载完成: labels=%d, 耗时 %.2fs",
                        len(labels),
                        time.monotonic() - started_at,
                    )
        return (
            self._lw_session,
            self._lw_labels,
            self._lw_text_embeds,
            self._lw_image_mean.copy(),
            self._lw_image_std.copy(),
        )

    def acquire_ram_session(self) -> Tuple[Optional[ort.InferenceSession], List[Tuple[str, str]]]:
        if (
            VISION_PROFILE != "ram_plus_int8"
            or not (os.path.isfile(RAM_ONNX_PATH) and os.path.isfile(RAM_TAGS_PATH))
        ):
            if VISION_PROFILE == "ram_plus_int8" and not self._ram_missing_logged:
                self._ram_missing_logged = True
                logger.warning(
                    "RAM++ 模型或词表文件缺失，视觉标签暂不可用: onnx=%s, tags=%s",
                    RAM_ONNX_PATH,
                    RAM_TAGS_PATH,
                )
            return None, []
        with self._lock:
            self._ram_last_used = time.monotonic()
            if self._ram_session is None:
                started_at = time.monotonic()
                logger.info("按需懒加载 RAM++ INT8 ONNX 模型: %s", RAM_ONNX_PATH)
                options = _build_restricted_session_options()
                session = ort.InferenceSession(
                    RAM_ONNX_PATH,
                    sess_options=options,
                    providers=VISION_EXECUTION_PROVIDERS,
                )
                tags = self._ram_tags
                if not tags:
                    with open(RAM_TAGS_PATH, "r", encoding="utf-8") as handle:
                        tags = [
                            tuple(line.strip().split("\t")[:2])
                            if "\t" in line
                            else (line.strip(), line.strip())
                            for line in handle
                            if line.strip()
                        ]
                self._ram_tags = tags
                self._ram_session = session
                logger.info("RAM++ ONNX 加载完成，耗时 %.2fs", time.monotonic() - started_at)
            return self._ram_session, self._ram_tags

    def _build_offline_tts(self, model_cfg_builder, rule_fsts: str):
        providers = ("cuda", "cpu") if VISION_ENABLE_GPU else ("cpu",)
        last_err: Optional[Exception] = None
        for provider in providers:
            try:
                model_cfg = model_cfg_builder(provider)
                tts_kwargs = {"model": model_cfg}
                if rule_fsts:
                    tts_kwargs["rule_fsts"] = rule_fsts
                tts_cfg = sherpa_onnx.OfflineTtsConfig(**tts_kwargs)
                return sherpa_onnx.OfflineTts(tts_cfg)
            except Exception as err:
                last_err = err
                if provider == "cuda":
                    logger.warning("TTS CUDA 加速初始化失败，自动回落 CPU 推理: %s", err)
                    continue
                raise
        raise last_err or RuntimeError("TTS 引擎初始化失败")

    def acquire_tts_engine(self, engine_kind: str = "matcha"):
        """按需互斥懒加载本地离线神经语音引擎（matcha 极速档 / kokoro 高精多音色档）。

        内存中同时最多仅驻留一个 TTS 模型；切换档位时主动卸载旧模型并归还物理内存。
        """
        if sherpa_onnx is None:
            raise HTTPException(
                status_code=503,
                detail="侧车未安装 sherpa-onnx 运行时，请重建 vision-sidecar 镜像",
            )
        with self._lock:
            if self._tts_engine is not None and self._tts_engine_kind == engine_kind:
                self._tts_last_used = time.monotonic()
                return self._tts_engine
            # 切换档位时先释放旧模型，确保任意时刻仅驻留一份权重。
            if self._tts_engine is not None and self._tts_engine_kind != engine_kind:
                logger.info(
                    "切换本地离线 TTS 引擎 (%s -> %s)，卸载旧引擎并归还内存",
                    self._tts_engine_kind,
                    engine_kind,
                )
                self._tts_engine = None
                self._tts_engine_kind = None
                gc.collect()
                _trim_native_heap()

        started_at = time.monotonic()
        if engine_kind == "matcha":
            acoustic, vocoder, tokens, lexicon, data_dir, dict_dir, rule_fsts = (
                _resolve_matcha_model_paths()
            )
            if not (
                os.path.isfile(acoustic)
                and os.path.isfile(vocoder)
                and os.path.isfile(tokens)
            ):
                raise HTTPException(
                    status_code=503,
                    detail=(
                        f"本地极速语音模型尚未准备就绪（缺失 {TTS_MATCHA_MODEL_DIR}），"
                        "请先运行 deploy/vision-sidecar/scripts/download_tts_model.py 下载离线语音模型"
                    ),
                )
            num_threads = _resolve_tts_num_threads(is_int8_model=False)
            logger.info(
                "按需懒加载本地极速 Matcha-TTS 引擎: %s (threads=%d)",
                acoustic,
                num_threads,
            )
            matcha_kwargs = {
                "acoustic_model": acoustic,
                "vocoder": vocoder,
                "tokens": tokens,
            }
            if lexicon:
                matcha_kwargs["lexicon"] = lexicon
            if data_dir:
                matcha_kwargs["data_dir"] = data_dir
            if dict_dir:
                matcha_kwargs["dict_dir"] = dict_dir
            try:
                loaded_engine = self._build_offline_tts(
                    lambda prov: sherpa_onnx.OfflineTtsModelConfig(
                        matcha=sherpa_onnx.OfflineTtsMatchaModelConfig(**matcha_kwargs),
                        num_threads=num_threads,
                        provider=prov,
                        debug=False,
                    ),
                    rule_fsts,
                )
            except Exception as err:
                logger.exception("Matcha-TTS 模型初始化失败")
                raise HTTPException(status_code=503, detail=f"本地极速语音模型加载失败: {err}")
            logger.info("Matcha-TTS 加载完成，耗时 %.2fs", time.monotonic() - started_at)
        else:
            model_path, voices_path, tokens_path, data_dir, dict_dir, lexicon, rule_fsts, is_int8 = (
                _resolve_kokoro_model_paths()
            )
            if not (
                os.path.isfile(model_path)
                and os.path.isfile(voices_path)
                and os.path.isfile(tokens_path)
            ):
                raise HTTPException(
                    status_code=503,
                    detail=(
                        f"本地离线语音模型尚未准备就绪（缺失 {TTS_MODEL_DIR}），"
                        "请先运行 deploy/vision-sidecar/scripts/download_tts_model.py 下载离线语音模型"
                    ),
                )
            num_threads = _resolve_tts_num_threads(is_int8_model=is_int8)
            logger.info(
                "按需懒加载本地高精 Kokoro TTS 引擎: %s (int8=%s, threads=%d)",
                model_path,
                is_int8,
                num_threads,
            )
            kokoro_kwargs = {
                "model": model_path,
                "voices": voices_path,
                "tokens": tokens_path,
            }
            if data_dir:
                kokoro_kwargs["data_dir"] = data_dir
            if dict_dir:
                kokoro_kwargs["dict_dir"] = dict_dir
            if lexicon:
                kokoro_kwargs["lexicon"] = lexicon
            try:
                loaded_engine = self._build_offline_tts(
                    lambda prov: sherpa_onnx.OfflineTtsModelConfig(
                        kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(**kokoro_kwargs),
                        num_threads=num_threads,
                        provider=prov,
                        debug=False,
                    ),
                    rule_fsts,
                )
            except Exception as err:
                logger.exception("Kokoro TTS 模型初始化失败")
                raise HTTPException(status_code=503, detail=f"本地离线语音模型加载失败: {err}")
            logger.info("Kokoro TTS 加载完成，耗时 %.2fs", time.monotonic() - started_at)

        with self._lock:
            self._tts_engine = loaded_engine
            self._tts_engine_kind = engine_kind
            self._tts_last_used = time.monotonic()
            return self._tts_engine

    def synthesize_tts_wav(self, text: str, voice: Optional[str], speed: float) -> bytes:
        """串行执行本地离线语音合成（自动路由 Matcha 极速档 / Kokoro 高精档），输出 16-bit WAV。"""
        with self._tts_inference_lock:
            engine_kind = _select_tts_engine_kind(voice)
            engine = self.acquire_tts_engine(engine_kind)
            with self._lock:
                self._tts_last_used = time.monotonic()
            sid = 0 if engine_kind == "matcha" else _resolve_kokoro_sid(voice)
            try:
                audio = engine.generate(text, sid=sid, speed=speed)
                samples = getattr(audio, "samples", None)
                sample_rate = getattr(audio, "sample_rate", 16000 if engine_kind == "matcha" else 24000)
                if samples is None or len(samples) == 0:
                    raise HTTPException(status_code=503, detail="本地离线语音合成未生成有效音频")
                return _pcm_float_to_wav_bytes(samples, sample_rate)
            except HTTPException:
                raise
            except Exception as err:
                logger.exception("本地离线 TTS 合成失败 (engine=%s)", engine_kind)
                raise HTTPException(status_code=503, detail=f"本地离线语音合成失败: {err}")
            finally:
                with self._lock:
                    self._tts_last_used = time.monotonic()

    def evict_idle_models(self) -> None:
        evicted = False
        now = time.monotonic()
        with self._lock:
            if self._ram_session is not None and (now - self._ram_last_used) >= RAM_IDLE_TTL_SECONDS:
                logger.info(
                    "RAM++ 空闲超过 %ss，卸载 Session 并执行 malloc_trim(0)",
                    RAM_IDLE_TTL_SECONDS,
                )
                self._ram_session = None
                evicted = True
            if (
                self._tts_engine is not None
                and not self._tts_inference_lock.locked()
                and (now - self._tts_last_used) >= TTS_IDLE_TTL_SECONDS
            ):
                logger.info(
                    "本地离线 TTS (%s) 空闲超过 %ss，卸载引擎并执行 malloc_trim(0)",
                    self._tts_engine_kind or "unknown",
                    TTS_IDLE_TTL_SECONDS,
                )
                self._tts_engine = None
                self._tts_engine_kind = None
                evicted = True
            if evicted:
                gc.collect()
                _trim_native_heap()

    def shutdown(self) -> None:
        with self._lock:
            self._ram_session = None
            self._tts_engine = None
            self._tts_engine_kind = None
            self._lw_session = None
            self._lw_text_embeds = None
            self._lw_image_mean = self.DEFAULT_IMAGE_MEAN.copy()
            self._lw_image_std = self.DEFAULT_IMAGE_STD.copy()
            self._ocr = None
            gc.collect()
            _trim_native_heap()


model_manager = ModelLifecycleManager()


class BoundingBox(BaseModel):
    x: float
    y: float
    width: float
    height: float


class ContentObservation(BaseModel):
    namespace: str
    code: str
    confidence: float
    source: str
    boxes: list[BoundingBox] = Field(default_factory=list)


class ContentAnalysis(BaseModel):
    schema_version: int = Field(alias="schemaVersion")
    pipeline_version: str = Field(alias="pipelineVersion")
    ocr_pipeline_version: str = Field(default=OCR_PIPELINE_VERSION, alias="ocrPipelineVersion")
    observations: list[ContentObservation]
    semantic_tags: list[str] = Field(default_factory=list, alias="semanticTags")
    ocr_text: Optional[str] = Field(default=None, alias="ocrText")

    model_config = {"populate_by_name": True}


def _sidecar_signature(timestamp: int, method: str, path: str, query: str, nonce: str) -> str:
    # 查询串一并入签名：只签路径时，同一路径上的分析参数（hint/skipOcr 等）可被中间人改写。
    # nonce 让截获的签名在时间窗口内也只能使用一次，无需为几十 MB 的图片再做一遍摘要。
    canonical = f"{timestamp}\n{method}\n{path}\n{query}\n{nonce}".encode()
    return hmac.new(SIDECAR_SECRET.encode(), canonical, hashlib.sha256).hexdigest()


def _consume_nonce(nonce: str) -> None:
    """登记一次性 nonce；重放或非法格式一律拒绝。"""
    if not nonce or not _NONCE_PATTERN.fullmatch(nonce):
        logger.warning(
            "侧车鉴权拒绝: nonce 格式异常 (length=%d)",
            len(nonce) if nonce else 0,
        )
        raise HTTPException(status_code=401, detail="Unauthorized")
    now = time.monotonic()
    with _nonce_lock:
        # 均摊 O(1)：从队首弹出所有已过期条目，正常流量下几乎每次只需看一个。
        while _seen_nonces:
            oldest_nonce, oldest_expires_at = next(iter(_seen_nonces.items()))
            if oldest_expires_at > now:
                break
            del _seen_nonces[oldest_nonce]
        if _seen_nonces.get(nonce, 0) > now:
            logger.warning("侧车鉴权拒绝: 检测到重放 nonce")
            raise HTTPException(status_code=401, detail="Unauthorized (replayed nonce)")
        if len(_seen_nonces) >= MAX_TRACKED_NONCES:
            # 只接受已通过签名校验的请求，容量耗尽按 fail-closed 处理。
            raise HTTPException(status_code=503, detail="Nonce store is full")
        # 头部淘汰依赖"插入顺序即过期顺序"：对已存在的键直接赋值会保留它原来的位置，
        # 于是过期后重用的 nonce 会把一个未来过期时间挂在队首，淘汰循环永久停在那里，
        # 最终把容量上限变成常态 503。先删后插才能把它挪到队尾。
        _seen_nonces.pop(nonce, None)
        _seen_nonces[nonce] = now + NONCE_TTL_SECONDS


def _require_sidecar_auth(
    request: Request,
    timestamp: Annotated[str | None, Header(alias=SIDECAR_TIMESTAMP_HEADER)] = None,
    signature: Annotated[str | None, Header(alias=SIDECAR_SIGNATURE_HEADER)] = None,
    nonce: Annotated[str | None, Header(alias=SIDECAR_NONCE_HEADER)] = None,
) -> None:
    # 中间件在进入推理槽前已校验一次；高负载排队接近时钟窗口上限后，路由依赖
    # 会再次执行本函数。同一请求只校验一次，避免合法请求排队后被时间戳误拒。
    request_state = getattr(request, "state", None)
    if request_state is not None and getattr(request_state, "sidecar_auth_verified", False):
        return
    if not SIDECAR_SECRET:
        raise HTTPException(status_code=503, detail="AI sidecar authentication is not configured")
    if timestamp is None or signature is None or nonce is None:
        missing_headers = [
            name
            for name, value in (
                (SIDECAR_TIMESTAMP_HEADER, timestamp),
                (SIDECAR_SIGNATURE_HEADER, signature),
                (SIDECAR_NONCE_HEADER, nonce),
            )
            if value is None
        ]
        logger.warning(
            "侧车鉴权拒绝: 缺少认证头 path=%s missing=%s",
            request.url.path,
            ",".join(missing_headers),
        )
        raise HTTPException(status_code=401, detail="Unauthorized")
    if len(timestamp) > 16:
        logger.warning(
            "侧车鉴权拒绝: 时间戳长度异常 path=%s timestamp=%r",
            request.url.path,
            timestamp[:32],
        )
        raise HTTPException(status_code=401, detail="Unauthorized")
    try:
        timestamp_value = int(timestamp)
        skew_seconds = abs(int(time.time()) - timestamp_value)
    except (ValueError, OverflowError) as exception:
        logger.warning(
            "侧车鉴权拒绝: 时间戳非法 path=%s timestamp=%r",
            request.url.path,
            timestamp[:32],
        )
        raise HTTPException(status_code=401, detail="Unauthorized") from exception
    if skew_seconds > SIDECAR_CLOCK_SKEW_SECONDS:
        logger.warning(
            "侧车鉴权拒绝: 时钟偏差超限 path=%s skew=%.1fs limit=%ds",
            request.url.path,
            skew_seconds,
            SIDECAR_CLOCK_SKEW_SECONDS,
        )
        raise HTTPException(status_code=401, detail="Unauthorized (clock skew exceeded)")
    expected = _sidecar_signature(
        timestamp_value, request.method, request.url.path, request.url.query, nonce
    )
    if not hmac.compare_digest(signature, expected):
        logger.warning(
            "侧车鉴权拒绝: 签名不匹配 method=%s path=%s hasQuery=%s protocol=%s",
            request.method,
            request.url.path,
            bool(request.url.query),
            SIGNATURE_PROTOCOL,
        )
        # 带上协议版本：两侧混跑时后端日志能直接定位到"签名格式不一致"，
        # 而不是只看到一片 401。
        raise HTTPException(
            status_code=401,
            detail=f"Unauthorized (signature protocol {SIGNATURE_PROTOCOL})",
        )
    _consume_nonce(nonce)
    if request_state is not None:
        request_state.sidecar_auth_verified = True


async def _read_image_bytes(image: UploadFile) -> bytes:
    chunks = bytearray()
    while True:
        chunk = await image.read(UPLOAD_READ_CHUNK_SIZE)
        if not chunk:
            break
        if len(chunks) + len(chunk) > MAX_IMAGE_BYTES:
            raise HTTPException(status_code=413, detail="Image exceeds size limit")
        chunks.extend(chunk)
    if not chunks:
        raise HTTPException(status_code=400, detail="Image is empty")
    return bytes(chunks)


def _decode_single_pass_bgr(raw_bytes: bytes) -> np.ndarray:
    try:
        with Image.open(io.BytesIO(raw_bytes)) as raw_image:
            width, height = raw_image.size
            if (
                width <= 0
                or height <= 0
                or width > MAX_IMAGE_WIDTH
                or height > MAX_IMAGE_HEIGHT
                or width * height > MAX_IMAGE_PIXELS
            ):
                raise HTTPException(status_code=413, detail="Image dimensions exceed limit")
            # JPEG 可先按目标尺寸解码；其余格式先通过 thumbnail 原地缩放后再做 EXIF 转正，
            # 避免 100MP PNG/WebP 先在全尺寸下分配转正副本，降低峰值内存占用。
            raw_image.draft("RGB", (DECODE_MAX_SIDE, DECODE_MAX_SIDE))
            if raw_image.width > DECODE_MAX_SIDE or raw_image.height > DECODE_MAX_SIDE:
                raw_image.thumbnail(
                    (DECODE_MAX_SIDE, DECODE_MAX_SIDE),
                    Image.Resampling.LANCZOS,
                )
            # 手机竖拍照片以横置传感器像素存储，靠 EXIF Orientation 标记显示方向；
            # 不校正会让 OCR 与视觉模型拿到旋转后的构图。
            decoded = ImageOps.exif_transpose(raw_image)
            try:
                rgb = decoded.convert("RGB")
                try:
                    return cv2.cvtColor(np.asarray(rgb), cv2.COLOR_RGB2BGR)
                finally:
                    if rgb is not decoded:
                        rgb.close()
            finally:
                if decoded is not raw_image:
                    decoded.close()
    except HTTPException:
        raise
    except Image.DecompressionBombError as exception:
        raise HTTPException(status_code=413, detail="Image exceeds maximum pixel limit") from exception
    except Exception as exception:
        raise HTTPException(status_code=400, detail="Unable to decode image") from exception


def _run_gated_ocr(bgr: np.ndarray) -> Tuple[Optional[str], int, float]:
    """
    执行 RapidOCR 并按框高分档过滤：
    短边 < 8px 丢弃；8~12px 要求 score >= 0.78；>= 12px 要求 score >= 0.65。
    """
    height, width = bgr.shape[:2]
    ocr_result, _ = model_manager.run_ocr(bgr)
    if not ocr_result:
        return None, 0, 0.0

    valid_items = []
    total_text_area = 0.0
    for box, text, score in ocr_result:
        if not text or not text.strip():
            continue
        points = np.asarray(box, dtype=np.float32)
        box_width = float(np.linalg.norm(points[1] - points[0]))
        box_height = float(np.linalg.norm(points[3] - points[0]))
        min_side = min(box_width, box_height)
        if min_side < OCR_MIN_BOX_SIDE:
            continue
        effective_min_score = OCR_MIN_SCORE if min_side >= OCR_NORMAL_BOX_SIDE else OCR_SMALL_BOX_MIN_SCORE
        if float(score) < effective_min_score:
            continue
        total_text_area += box_width * box_height
        valid_items.append((float(points[0][1]), float(points[0][0]), text.strip()))

    if not valid_items:
        return None, 0, 0.0

    valid_items.sort(key=lambda item: (round(item[0] / 12.0), item[1]))
    lines = [item[2] for item in valid_items[:OCR_MAX_BOXES]]
    joined = "\n".join(lines)[:OCR_MAX_TEXT_CHARS]
    area_ratio = total_text_area / float(max(1, width * height))
    return joined, len(lines), area_ratio


def _preprocess_mobileclip_256(
    bgr: np.ndarray,
    image_mean: np.ndarray,
    image_std: np.ndarray,
) -> np.ndarray:
    """先按短边居中裁为正方形再缩放至 256x256，防止 2048x1 等极端宽高比图在 resize 阶段分配数百 MB 内存。"""
    height, width = bgr.shape[:2]
    short_side = min(height, width)
    top = (height - short_side) // 2
    left = (width - short_side) // 2
    square = bgr[top : top + short_side, left : left + short_side]
    # 导出的 open_clip 预处理链用 antialias 双线性缩小；cv2 的 INTER_AREA 是等价降采样，
    # INTER_LINEAR 只在放大时使用。
    interpolation = cv2.INTER_AREA if short_side > 256 else cv2.INTER_LINEAR
    cropped = cv2.resize(square, (256, 256), interpolation=interpolation)
    rgb = cv2.cvtColor(cropped, cv2.COLOR_BGR2RGB)
    normalized = (rgb.astype(np.float32) / 255.0 - image_mean) / image_std
    return np.transpose(normalized, (2, 0, 1))[np.newaxis, ...]


def _lightweight_confidence(similarity: float) -> float:
    """把绝对余弦相似度映射为置信度。

    命名空间内部的 softmax 只保留相对名次：实测正确标签（lake 0.232、mountain 0.291）
    的概率只有 0.18-0.30，后端 0.55/0.70 的门永远够不到，而无关图像也会推出一个
    "相对最优"的错标签，因此三个命名空间统一按绝对相似度打分。
    """
    return float(
        1.0 / (1.0 + np.exp(-(similarity - LIGHTWEIGHT_SIMILARITY_MIDPOINT) * LIGHTWEIGHT_LOGIT_SCALE))
    )


def _run_lightweight_visual_inference(
    bgr: np.ndarray,
    policy_scores: Dict[Tuple[str, str], Tuple[float, str]],
) -> None:
    session, labels, text_embeds, image_mean, image_std = model_manager.acquire_lightweight_vision()
    if session is None or text_embeds is None or not labels:
        return

    input_tensor = _preprocess_mobileclip_256(bgr, image_mean, image_std)
    input_name = session.get_inputs()[0].name
    image_feature = session.run(None, {input_name: input_tensor})[0][0]
    image_norm = float(np.linalg.norm(image_feature))
    if image_norm <= 1e-6 or not np.isfinite(image_norm):
        return
    image_feature = image_feature / image_norm

    similarities = np.dot(text_embeds, image_feature)
    namespace_indices: Dict[str, List[int]] = {"SUBJECT": [], "SCENE": [], "STYLE": []}
    for index, (namespace, _) in enumerate(labels):
        if namespace in namespace_indices:
            namespace_indices[namespace].append(index)

    for index in namespace_indices["SUBJECT"]:
        similarity = float(similarities[index])
        if similarity >= LIGHTWEIGHT_SUBJECT_MIN_SIMILARITY:
            confidence = _lightweight_confidence(similarity)
            key = labels[index]
            if confidence > policy_scores.get(key, (0.0, ""))[0]:
                policy_scores[key] = (confidence, "mobileclip2-s0-onnx")

    for namespace in ("SCENE", "STYLE"):
        indices = namespace_indices[namespace]
        if not indices:
            continue
        best_index = max(indices, key=lambda position: similarities[position])
        confidence = _lightweight_confidence(float(similarities[best_index]))
        key = labels[best_index]
        if confidence > policy_scores.get(key, (0.0, ""))[0]:
            policy_scores[key] = (confidence, "mobileclip2-s0-onnx")


def _run_ram_plus_inference(
    bgr: np.ndarray,
    policy_scores: Dict[Tuple[str, str], Tuple[float, str]],
    semantic_tags: List[str],
) -> None:
    """RAM++ 官方预处理为 384x384 直接拉伸，保持官方规范。"""
    session, tags = model_manager.acquire_ram_session()
    if session is None or not tags:
        return
    resized = cv2.resize(
        cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB),
        (384, 384),
        interpolation=cv2.INTER_CUBIC,
    )
    normalized = resized.astype(np.float32) / 255.0
    mean = np.array([0.485, 0.456, 0.406], dtype=np.float32)
    std = np.array([0.229, 0.224, 0.225], dtype=np.float32)
    input_tensor = np.transpose((normalized - mean) / std, (2, 0, 1))[np.newaxis, ...]

    input_name = session.get_inputs()[0].name
    logits = session.run(None, {input_name: input_tensor})[0][0]
    logits = np.clip(logits, -88.0, 88.0)
    probabilities = 1.0 / (1.0 + np.exp(-logits))
    top_indices = np.where(probabilities >= 0.68)[0]
    ranked_indices = top_indices[np.argsort(-probabilities[top_indices])][:15]

    for index in ranked_indices:
        if index >= len(tags):
            continue
        en_tag, zh_tag = tags[index]
        confidence = float(probabilities[index])
        semantic_tag = zh_tag or en_tag
        if semantic_tag and semantic_tag not in semantic_tags and len(semantic_tags) < 10:
            semantic_tags.append(semantic_tag)
        mapped = RAW_TAG_TO_POLICY_CODE.get(en_tag.lower().strip())
        if mapped is not None and confidence > policy_scores.get(mapped, (0.0, ""))[0]:
            policy_scores[mapped] = (confidence, "ram-plus-onnx")


def _analyze_bgr_sync(bgr: np.ndarray, hint: str, skip_ocr: bool) -> ContentAnalysis:
    height, width = bgr.shape[:2]
    aspect = max(width, height) / float(max(1, min(width, height)))

    policy_scores: Dict[Tuple[str, str], Tuple[float, str]] = {}
    semantic_tags: List[str] = []
    ocr_text: Optional[str] = None
    is_dense_text = False

    if not skip_ocr:
        ocr_text, line_count, text_area_ratio = _run_gated_ocr(bgr)
        if line_count >= 4 and hint == "TEXT_GRAPHIC" and 1.7 <= aspect <= 2.4:
            policy_scores[("STYLE", "screenshot")] = (
                min(0.96, 0.72 + text_area_ratio * 2.0),
                "rapidocr-layout",
            )
            is_dense_text = True
        elif line_count >= 6 or text_area_ratio >= 0.08:
            style_code = (
                "screenshot"
                if (hint == "TEXT_GRAPHIC" and 1.7 <= aspect <= 2.4)
                else "document"
            )
            policy_scores[("STYLE", style_code)] = (
                min(0.97, 0.74 + text_area_ratio * 2.0),
                "rapidocr-layout",
            )
            is_dense_text = True

    if not is_dense_text:
        if VISION_PROFILE == "ram_plus_int8":
            _run_ram_plus_inference(bgr, policy_scores, semantic_tags)
        else:
            _run_lightweight_visual_inference(bgr, policy_scores)

    observations = [
        ContentObservation(
            namespace=namespace,
            code=code,
            confidence=round(confidence, 4),
            source=source,
            boxes=[],
        )
        for (namespace, code), (confidence, source) in sorted(
            policy_scores.items(), key=lambda item: -item[1][0]
        )
    ]

    return ContentAnalysis(
        schemaVersion=CONTENT_ANALYSIS_SCHEMA_VERSION,
        pipelineVersion=current_content_pipeline_version(),
        ocrPipelineVersion=OCR_PIPELINE_VERSION,
        observations=observations,
        semanticTags=semantic_tags,
        ocrText=ocr_text,
    )


def _analyze_content_sync(contents: bytes, hint: str, skip_ocr: bool) -> ContentAnalysis:
    bgr = _decode_single_pass_bgr(contents)
    del contents
    return _analyze_bgr_sync(bgr, hint, skip_ocr)


def _analyze_content_sync_with_release(
    payload: List[bytes],
    hint: str,
    skip_ocr: bool,
    loop: asyncio.AbstractEventLoop,
    cancel_event: Optional[threading.Event] = None,
) -> Optional[ContentAnalysis]:
    """在工作线程完成推理后再释放并发槽，避免客户端提前断连导致槽位早释或排队取消漏释。"""
    try:
        raw_bytes = payload.pop()
        if cancel_event is not None and cancel_event.is_set():
            del raw_bytes
            return None
        bgr = _decode_single_pass_bgr(raw_bytes)
        # 解码后立即丢弃原始上传字节（最大 64MB），减少 OCR/ONNX 推理期间的内存峰值。
        del raw_bytes
        if cancel_event is not None and cancel_event.is_set():
            return None
        return _analyze_bgr_sync(bgr, hint, skip_ocr)
    finally:
        try:
            loop.call_soon_threadsafe(inference_slots.release)
        except RuntimeError:
            pass


def _consume_future_exception(future: asyncio.Future) -> None:
    """消费已屏蔽后台 Future 的异常，避免客户端断开后触发未检索异常告警。"""
    if not future.cancelled():
        future.exception()


@asynccontextmanager
async def lifespan(app: FastAPI):
    # 配置遗漏或仍保留发布占位符必须在容器启动阶段暴露：否则健康检查通过，首批 AI 任务才逐请求 503。
    if len(SIDECAR_SECRET) < 32 or SIDECAR_SECRET.upper().startswith("CHANGE_ME"):
        raise RuntimeError(
            "OMNINEST_AI_SIDECAR_SECRET 未配置、仍为占位符或长度不足 32 字符，拒绝启动"
        )
    stop_event = asyncio.Event()

    async def _eviction_loop():
        while not stop_event.is_set():
            await asyncio.sleep(30)
            await to_thread(model_manager.evict_idle_models)

    eviction_task = asyncio.create_task(_eviction_loop())
    logger.info(
        "OmniNest Vision Sidecar V6 已启动 (profile=%s, visionModel=%s)",
        VISION_PROFILE,
        _vision_model_state(VISION_PROFILE),
    )
    yield
    stop_event.set()
    eviction_task.cancel()
    try:
        await eviction_task
    except asyncio.CancelledError:
        pass
    await asyncio.to_thread(model_manager.shutdown)


app = FastAPI(
    title="OmniNest Image Analysis Sidecar",
    version="6.0.0",
    lifespan=lifespan,
    docs_url=None,
    redoc_url=None,
    openapi_url=None,
)


# 多部分表单在进入路由函数前就会被 Starlette 解析：并发槽必须包住整个请求，
# 否则排队请求会在槽外各自把请求体落盘，槽位只限制推理而限制不到上传。
MULTIPART_OVERHEAD_BYTES = 64 * 1024
TTS_MAX_REQUEST_BYTES = 32 * 1024


def _synthesize_tts_sync_with_release(
    text: str,
    voice: Optional[str],
    speed: float,
    loop: asyncio.AbstractEventLoop,
    cancel_event: Optional[threading.Event],
) -> Optional[bytes]:
    try:
        if cancel_event is not None and cancel_event.is_set():
            return None
        return model_manager.synthesize_tts_wav(text, voice, speed)
    finally:
        try:
            loop.call_soon_threadsafe(inference_slots.release)
        except RuntimeError:
            pass


@app.middleware("http")
async def guard_analysis_uploads(request: Request, call_next):
    path = request.url.path
    if path not in ("/analyze-content", "/tts/synthesize"):
        return await call_next(request)
    # 鉴权必须先于并发槽与请求体解析：路由依赖在手写中间件之后才执行，
    # 未签名请求若能先占住唯一的推理槽，慢速请求就能把合法推理全部饿死。
    try:
        _require_sidecar_auth(
            request,
            request.headers.get(SIDECAR_TIMESTAMP_HEADER),
            request.headers.get(SIDECAR_SIGNATURE_HEADER),
            request.headers.get(SIDECAR_NONCE_HEADER),
        )
    except HTTPException as exception:
        return JSONResponse(
            status_code=exception.status_code,
            content={"detail": exception.detail},
            headers=dict(exception.headers or {}),
        )
    max_body_bytes = (
        TTS_MAX_REQUEST_BYTES
        if path == "/tts/synthesize"
        else MAX_IMAGE_BYTES + MULTIPART_OVERHEAD_BYTES
    )
    declared_length = request.headers.get("content-length")
    if declared_length is not None:
        try:
            declared = int(declared_length)
        except ValueError:
            return JSONResponse(status_code=400, content={"detail": "Invalid Content-Length"})
        if declared < 0:
            return JSONResponse(status_code=400, content={"detail": "Invalid Content-Length"})
        if declared > max_body_bytes:
            detail = (
                "TTS payload exceeds size limit"
                if path == "/tts/synthesize"
                else "Image exceeds size limit"
            )
            return JSONResponse(status_code=413, content={"detail": detail})
    elif path == "/tts/synthesize":
        # 无 Content-Length 的分块请求也在进入 JSON 解析前按 32 KB 硬上限流式校验并缓存到 request._body。
        chunks: list[bytes] = []
        total = 0
        async for chunk in request.stream():
            total += len(chunk)
            if total > max_body_bytes:
                return JSONResponse(
                    status_code=413,
                    content={"detail": "TTS payload exceeds size limit"},
                )
            chunks.append(chunk)
        request._body = b"".join(chunks)
    else:
        # /analyze-content 的分块传输缺少 Content-Length 时会绕过体积上限并在 /tmp 无界落盘；
        # 强制要求显式 Content-Length（后端 HttpClient 始终发送定长多部分请求）。
        return JSONResponse(
            status_code=411,
            content={"detail": "Content-Length header is required for /analyze-content"},
        )
    slot_timeout = (
        TTS_SLOT_WAIT_TIMEOUT_SEC
        if path == "/tts/synthesize"
        else SIDECAR_SLOT_WAIT_TIMEOUT_SEC
    )
    try:
        await asyncio.wait_for(
            inference_slots.acquire(),
            timeout=slot_timeout,
        )
    except asyncio.TimeoutError:
        logger.warning(
            "推理并发槽等待超时 (path=%s, timeout=%.1fs)，拒绝当前请求",
            path,
            slot_timeout,
        )
        return JSONResponse(
            status_code=503,
            content={"detail": "Vision sidecar inference slots busy"},
            headers={"Retry-After": "5"},
        )
    request_state = getattr(request, "state", None)
    if request_state is not None:
        request_state.inference_slot_handed_off = False
        request_state.inference_slot_loop = asyncio.get_running_loop()
    try:
        return await call_next(request)
    finally:
        if request_state is None or not getattr(
            request_state, "inference_slot_handed_off", False
        ):
            inference_slots.release()


@app.get("/health")
async def health():
    return {"status": "ok"}


@app.get("/ready")
async def ready():
    # 匿名探针只拿健康与不透明版本号，模型档位与文件状态不外泄。
    # 始终返回 200：容器 HEALTHCHECK、Worker 能力探测与后端流水线版本缓存都按 2xx 判定，
    # 缺模型时 OCR 仍可用；模型文件变化只会改变版本指纹，由版本比对触发重分析。
    return {
        "status": "ok",
        "pipelineVersion": current_content_pipeline_version(),
        "ocrVersion": OCR_PIPELINE_VERSION,
        # 签名协议的显式版本：后端版本探测据此发现"只升级了一侧"的混跑。
        "signatureProtocol": SIGNATURE_PROTOCOL,
    }


@app.post(
    "/analyze-content",
    response_model=ContentAnalysis,
    dependencies=[Depends(_require_sidecar_auth)],
)
async def analyze_content(
    request: Request,
    image: UploadFile = File(...),
    hint: str = Query(default="AUTO", description="AUTO | TEXT_GRAPHIC | NATURAL_PHOTO"),
    skip_ocr: bool = Query(default=False, alias="skipOcr", description="OCR 版本未变时跳过重复识别"),
):
    # 并发槽由 guard_analysis_uploads 中间件持有：请求体解析发生在槽位内，
    # 排队请求不会在槽外先把最多 64MB 原图读进内存或落盘。
    try:
        contents = await _read_image_bytes(image)
    finally:
        close_fn = getattr(image, "close", None)
        if close_fn is not None:
            await close_fn()
    request_state = getattr(request, "state", None)
    loop = getattr(request_state, "inference_slot_loop", None)
    if request_state is not None and loop is not None:
        payload = [contents]
        del contents
        cancel_event = threading.Event()
        future = loop.run_in_executor(
            None,
            _analyze_content_sync_with_release,
            payload,
            hint.upper(),
            skip_ocr,
            loop,
            cancel_event,
        )
        del payload
        future.add_done_callback(_consume_future_exception)
        request_state.inference_slot_handed_off = True
        try:
            # 用 asyncio.shield 避免排队中的 concurrent.futures.Future 被直接取消而跳过 finally 释放信号量；
            # 同时通过 cancel_event 通知工作线程入场后立即短路跳过解码/推理并归还槽位。
            return await asyncio.shield(future)
        except asyncio.CancelledError:
            cancel_event.set()
            raise
    return await to_thread(_analyze_content_sync, contents, hint.upper(), skip_ocr)


class TtsSynthesizePayload(BaseModel):
    text: str = Field(min_length=1, max_length=TTS_MAX_TEXT_CHARS)
    voice: Optional[str] = Field(default=DEFAULT_SIDECAR_VOICE, max_length=128)
    speed: float = Field(default=1.0, ge=0.5, le=2.0)


@app.get("/tts/status", dependencies=[Depends(_require_sidecar_auth)])
async def tts_status():
    return {
        "runtimeInstalled": sherpa_onnx is not None,
        "modelReady": _tts_model_ready(),
        "matchaReady": _matcha_model_ready(),
        "kokoroReady": _kokoro_model_ready(),
        "defaultVoice": DEFAULT_SIDECAR_VOICE,
    }


@app.post("/tts/synthesize", dependencies=[Depends(_require_sidecar_auth)])
async def synthesize_tts(request: Request, payload: TtsSynthesizePayload):
    text = payload.text.strip()
    if not text:
        raise HTTPException(status_code=400, detail="待朗读文本不能为空")
    started_at = time.monotonic()
    request_state = getattr(request, "state", None)
    loop = getattr(request_state, "inference_slot_loop", None)
    if request_state is not None and loop is not None:
        cancel_event = threading.Event()
        future = loop.run_in_executor(
            None,
            _synthesize_tts_sync_with_release,
            text,
            payload.voice,
            float(payload.speed),
            loop,
            cancel_event,
        )
        future.add_done_callback(_consume_future_exception)
        request_state.inference_slot_handed_off = True
        try:
            wav_bytes = await asyncio.shield(future)
        except asyncio.CancelledError:
            cancel_event.set()
            raise
    else:
        wav_bytes = await to_thread(
            model_manager.synthesize_tts_wav,
            text,
            payload.voice,
            float(payload.speed),
        )
    if wav_bytes is None:
        raise HTTPException(status_code=499, detail="TTS request cancelled")
    logger.debug(
        "本地离线 TTS 合成完成: voice=%s, chars=%d, bytes=%d, elapsed=%.2fs",
        payload.voice,
        len(text),
        len(wav_bytes),
        time.monotonic() - started_at,
    )
    return Response(
        content=wav_bytes,
        media_type="audio/wav",
        headers={"Cache-Control": "no-store"},
    )
