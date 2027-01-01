"""AI 侧车 OCR、视觉档位与边界逻辑测试。"""

import asyncio
import io
import os
import time
import unittest
import uuid
from types import SimpleNamespace
from unittest.mock import patch

import numpy as np
from fastapi import HTTPException
from PIL import Image

import app


class _FakeUploadFile:
    """模拟 FastAPI UploadFile 的分块读取行为。"""

    def __init__(self, data: bytes, headers: dict | None = None):
        self._data = data
        self._offset = 0
        self.headers = headers or {}

    async def read(self, size: int = -1) -> bytes:
        if self._offset >= len(self._data):
            return b""
        chunk = self._data[self._offset:self._offset + size]
        self._offset += len(chunk)
        return chunk


class ImageBoundaryTest(unittest.TestCase):
    """验证上传图片读取与解码边界。"""

    @staticmethod
    def png_bytes(width: int = 32, height: int = 32) -> bytes:
        buffer = io.BytesIO()
        Image.new("RGB", (width, height)).save(buffer, format="PNG")
        return buffer.getvalue()

    def test_read_image_bytes_accepts_valid_image(self):
        data = self.png_bytes()
        result = asyncio.run(app._read_image_bytes(_FakeUploadFile(data)))
        self.assertEqual(data, bytes(result))

    def test_read_image_bytes_rejects_empty_upload(self):
        with self.assertRaises(HTTPException) as context:
            asyncio.run(app._read_image_bytes(_FakeUploadFile(b"")))
        self.assertEqual(400, context.exception.status_code)

    def test_read_image_bytes_rejects_oversized_upload(self):
        data = self.png_bytes()
        with patch.object(app, "MAX_IMAGE_BYTES", 4):
            with self.assertRaises(HTTPException) as context:
                asyncio.run(app._read_image_bytes(_FakeUploadFile(data)))
        self.assertEqual(413, context.exception.status_code)

    def test_decode_rejects_non_image_bytes(self):
        with self.assertRaises(HTTPException) as context:
            app._decode_single_pass_bgr(b"not-an-image")
        self.assertEqual(400, context.exception.status_code)

    def test_pillow_pixel_limit_matches_service_limit(self):
        self.assertEqual(app.MAX_IMAGE_PIXELS, Image.MAX_IMAGE_PIXELS)

    def test_decode_maps_decompression_bomb_to_413(self):
        with patch.object(
            app.Image,
            "open",
            side_effect=Image.DecompressionBombError("too many pixels"),
        ):
            with self.assertRaises(HTTPException) as context:
                app._decode_single_pass_bgr(self.png_bytes())
        self.assertEqual(413, context.exception.status_code)

    def test_decode_rejects_dimensions_over_limit(self):
        data = self.png_bytes(32, 32)
        with patch.object(app, "MAX_IMAGE_PIXELS", 16):
            with self.assertRaises(HTTPException) as context:
                app._decode_single_pass_bgr(data)
        self.assertEqual(413, context.exception.status_code)

    def test_decode_downscales_long_side_before_bgr_conversion(self):
        data = self.png_bytes(1200, 600)
        with patch.object(app, "DECODE_MAX_SIDE", 600):
            bgr = app._decode_single_pass_bgr(data)
        self.assertEqual((300, 600, 3), bgr.shape)

    def test_decode_applies_exif_orientation(self):
        """竖拍照片按 EXIF Orientation 6 转正，长边方向必须交换。"""
        image = Image.new("RGB", (40, 20), (255, 0, 0))
        exif = Image.Exif()
        exif[0x0112] = 6
        buffer = io.BytesIO()
        image.save(buffer, format="JPEG", exif=exif.tobytes())

        bgr = app._decode_single_pass_bgr(buffer.getvalue())

        self.assertEqual((40, 20, 3), bgr.shape)


class _FakeOcr:
    def __init__(self, result):
        self._result = result

    def __call__(self, _bgr):
        return self._result, [0.01]


class _FakeVisionInput:
    def __init__(self, name):
        self.name = name


class _FakeVisionSession:
    """最小 ONNX Runtime 会话替身，固定返回一个图像嵌入。"""

    def __init__(self, feature):
        self._feature = feature

    def get_inputs(self):
        return [_FakeVisionInput("image")]

    def run(self, _output_names, _inputs):
        return [np.stack([self._feature])]


class OcrGatingTest(unittest.TestCase):
    """验证 OCR 分档阈值与文本拼接。"""

    def test_small_boxes_require_higher_confidence(self):
        box_6px = [[0, 0], [6, 0], [6, 6], [0, 6]]
        box_10px = [[0, 20], [10, 20], [10, 30], [0, 30]]
        box_10px_ok = [[0, 40], [10, 40], [10, 50], [0, 50]]
        box_20px_ok = [[0, 60], [20, 60], [20, 80], [0, 80]]
        box_20px_low = [[0, 90], [20, 90], [20, 110], [0, 110]]
        fake = _FakeOcr([
            (box_6px, "tiny", 0.99),
            (box_10px, "small-low", 0.70),
            (box_10px_ok, "small-ok", 0.90),
            (box_20px_ok, "normal-ok", 0.70),
            (box_20px_low, "normal-low", 0.60),
        ])
        with patch.object(app.model_manager, "get_ocr", return_value=fake):
            text, line_count, area_ratio = app._run_gated_ocr(
                np.zeros((200, 200, 3), dtype=np.uint8)
            )

        self.assertEqual("small-ok\nnormal-ok", text)
        self.assertEqual(2, line_count)
        self.assertGreater(area_ratio, 0.0)

    def test_empty_ocr_result_returns_no_text(self):
        with patch.object(app.model_manager, "get_ocr", return_value=_FakeOcr(None)):
            text, line_count, area_ratio = app._run_gated_ocr(
                np.zeros((20, 20, 3), dtype=np.uint8)
            )
        self.assertIsNone(text)
        self.assertEqual(0, line_count)
        self.assertEqual(0.0, area_ratio)


class AnalysisPipelineTest(unittest.TestCase):
    """验证密集文本短路、skipOcr 与视觉档位分派。"""

    @staticmethod
    def image_bytes(width: int = 800, height: int = 450) -> bytes:
        buffer = io.BytesIO()
        Image.new("RGB", (width, height), color=(10, 20, 30)).save(buffer, format="PNG")
        return buffer.getvalue()

    def test_dense_text_short_circuits_visual_model(self):
        with patch.object(app, "_run_gated_ocr", return_value=("a\nb\nc\nd", 4, 0.2)):
            with patch.object(
                app,
                "_run_lightweight_visual_inference",
                side_effect=AssertionError("visual model must not run"),
            ):
                result = app._analyze_content_sync(
                    self.image_bytes(),
                    "TEXT_GRAPHIC",
                    False,
                )

        self.assertEqual("ppocr-v4-onnx-v1", result.ocr_pipeline_version)
        self.assertEqual("a\nb\nc\nd", result.ocr_text)
        self.assertEqual(1, len(result.observations))
        self.assertEqual("STYLE", result.observations[0].namespace)
        self.assertEqual("screenshot", result.observations[0].code)
        self.assertEqual("rapidocr-layout", result.observations[0].source)

    def test_skip_ocr_runs_visual_model_only(self):
        def add_visual_label(_bgr, scores):
            scores[("SUBJECT", "cat")] = (0.9, "mobileclip-s0-onnx")

        with patch.object(
            app,
            "_run_gated_ocr",
            side_effect=AssertionError("OCR must be skipped"),
        ):
            with patch.object(app, "_run_lightweight_visual_inference", side_effect=add_visual_label):
                result = app._analyze_content_sync(
                    self.image_bytes(),
                    "AUTO",
                    True,
                )

        self.assertIsNone(result.ocr_text)
        self.assertEqual(1, len(result.observations))
        self.assertEqual("SUBJECT", result.observations[0].namespace)
        self.assertEqual("cat", result.observations[0].code)

    def test_pipeline_version_is_opaque_but_tracks_profile_and_model_state(self):
        with patch.object(app, "VISION_PROFILE", "lightweight"):
            with patch.object(app, "_vision_model_state", return_value="ready"):
                ready_version = app.current_content_pipeline_version()
            with patch.object(app, "_vision_model_state", return_value="missing"):
                missing_version = app.current_content_pipeline_version()
        with patch.object(app, "VISION_PROFILE", "ram_plus_int8"):
            with patch.object(app, "_vision_model_state", return_value="ready"):
                other_profile_version = app.current_content_pipeline_version()

        self.assertIn(app.OCR_PIPELINE_VERSION, ready_version)
        self.assertNotIn("lightweight", ready_version)
        self.assertNotIn("ready", ready_version)
        self.assertNotEqual(ready_version, missing_version)
        self.assertNotEqual(ready_version, other_profile_version)

    def test_vision_model_state_requires_all_profile_files(self):
        with patch.object(app.os.path, "isfile", return_value=True):
            self.assertEqual("ready", app._vision_model_state("lightweight"))
        with patch.object(app.os.path, "isfile", return_value=False):
            self.assertEqual("missing", app._vision_model_state("lightweight"))

    def test_mobileclip_preprocess_keeps_square_center_crop(self):
        bgr = np.zeros((200, 400, 3), dtype=np.uint8)
        mean = np.zeros((1, 1, 3), dtype=np.float32)
        std = np.ones((1, 1, 3), dtype=np.float32)
        tensor = app._preprocess_mobileclip_256(bgr, mean, std)
        self.assertEqual((1, 3, 256, 256), tensor.shape)
        self.assertEqual(np.float32, tensor.dtype)

    def test_mobileclip_preprocess_applies_asset_normalization(self):
        bgr = np.full((256, 256, 3), 255, dtype=np.uint8)
        mean = np.full((1, 1, 3), 0.5, dtype=np.float32)
        std = np.full((1, 1, 3), 0.5, dtype=np.float32)
        tensor = app._preprocess_mobileclip_256(bgr, mean, std)
        self.assertTrue(np.allclose(tensor, 1.0))

    def test_lightweight_scores_use_absolute_similarity(self):
        labels = [("SUBJECT", "cat"), ("SCENE", "lake"), ("SCENE", "mountain"), ("STYLE", "anime")]
        similarities = [0.20, 0.29, 0.10, 0.13]
        text_embeds = np.zeros((4, 4), dtype=np.float32)
        for row, value in enumerate(similarities):
            text_embeds[row][0] = value
        image_feature = np.array([1.0, 0.0, 0.0, 0.0], dtype=np.float32)
        scores: dict = {}
        with patch.object(
            app.model_manager,
            "acquire_lightweight_vision",
            return_value=(
                _FakeVisionSession(image_feature),
                labels,
                text_embeds,
                np.zeros((1, 1, 3), dtype=np.float32),
                np.ones((1, 1, 3), dtype=np.float32),
            ),
        ):
            app._run_lightweight_visual_inference(np.zeros((300, 300, 3), dtype=np.uint8), scores)

        self.assertIn(("SCENE", "lake"), scores)
        self.assertAlmostEqual(0.828, scores[("SCENE", "lake")][0], places=3)
        # SUBJECT 相似度未达 0.24 下限；SCENE 只报命名空间内的最大值；
        # STYLE 的相对最优仍是绝对低分，不得被 softmax 抬到可用区间。
        self.assertNotIn(("SUBJECT", "cat"), scores)
        self.assertNotIn(("SCENE", "mountain"), scores)
        self.assertLess(scores[("STYLE", "anime")][0], 0.40)

    def test_ram_plus_profile_is_downgraded_below_two_gigabytes(self):
        with patch.dict(os.environ, {"AI_VISION_PROFILE": "ram_plus_int8"}):
            with patch.object(app, "_read_cgroup_memory_limit", return_value=1024 * 1024 * 1024):
                self.assertEqual("lightweight", app._resolve_safe_vision_profile())

    def test_ram_plus_profile_stays_when_memory_allows(self):
        with patch.dict(os.environ, {"AI_VISION_PROFILE": "ram_plus_int8"}):
            with patch.object(app, "_read_cgroup_memory_limit", return_value=4 * 1024 * 1024 * 1024):
                self.assertEqual("ram_plus_int8", app._resolve_safe_vision_profile())

    def test_ready_reports_pipeline_version_without_internal_model_state(self):
        with patch.object(app, "_vision_model_state", return_value="ready"):
            response = asyncio.run(app.ready())
            expected_version = app.current_content_pipeline_version()
        self.assertEqual("ok", response["status"])
        self.assertEqual(expected_version, response["pipelineVersion"])
        self.assertEqual(app.OCR_PIPELINE_VERSION, response["ocrVersion"])
        self.assertNotIn("visionProfile", response)
        self.assertNotIn("visionModelState", response)

    def test_ready_stays_healthy_but_changes_version_when_models_are_missing(self):
        # /ready 必须始终 200：容器 HEALTHCHECK、Worker 能力探测与后端版本缓存都按 2xx 判定。
        with patch.object(app, "_vision_model_state", return_value="ready"):
            response = asyncio.run(app.ready())
            ready_version = app.current_content_pipeline_version()
        self.assertEqual("ok", response["status"])
        self.assertEqual(ready_version, response["pipelineVersion"])

        with patch.object(app, "_vision_model_state", return_value="missing"):
            degraded = asyncio.run(app.ready())
            missing_version = app.current_content_pipeline_version()
        self.assertEqual("ok", degraded["status"])
        self.assertNotEqual(ready_version, missing_version)
        self.assertNotIn("missing", missing_version)


class SidecarTokenTest(unittest.TestCase):
    """验证推理接口认证、时间戳与签名绑定。"""

    def _request(self) -> SimpleNamespace:
        return SimpleNamespace(
            method="POST",
            url=SimpleNamespace(path="/analyze-content", query=""),
        )

    def _nonce(self) -> str:
        return uuid.uuid4().hex

    def test_sidecar_auth_requires_timestamp_signature_and_nonce(self):
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"):
            with self.assertRaises(HTTPException) as missing:
                app._require_sidecar_auth(self._request())
            timestamp = int(time.time())
            with self.assertRaises(HTTPException) as missing_signature:
                app._require_sidecar_auth(
                    self._request(), str(timestamp), None, self._nonce()
                )
            nonce = self._nonce()
            signature = app._sidecar_signature(
                timestamp, "POST", "/analyze-content", "", nonce
            )
            with self.assertRaises(HTTPException) as missing_nonce:
                app._require_sidecar_auth(self._request(), str(timestamp), signature)

        self.assertEqual(401, missing.exception.status_code)
        self.assertEqual(401, missing_signature.exception.status_code)
        self.assertEqual(401, missing_nonce.exception.status_code)

    def test_sidecar_auth_accepts_valid_timestamp_signature_and_nonce(self):
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"):
            timestamp = int(time.time())
            nonce = self._nonce()
            signature = app._sidecar_signature(
                timestamp, "POST", "/analyze-content", "", nonce
            )
            self.assertIsNone(app._require_sidecar_auth(
                self._request(), str(timestamp), signature, nonce
            ))

    def test_sidecar_auth_rejects_replayed_nonce(self):
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"):
            timestamp = int(time.time())
            nonce = self._nonce()
            signature = app._sidecar_signature(
                timestamp, "POST", "/analyze-content", "", nonce
            )
            self.assertIsNone(app._require_sidecar_auth(
                self._request(), str(timestamp), signature, nonce
            ))
            with self.assertRaises(HTTPException) as replay:
                app._require_sidecar_auth(
                    self._request(), str(timestamp), signature, nonce
                )
        self.assertEqual(401, replay.exception.status_code)

    def test_sidecar_auth_is_verified_once_per_request(self):
        """排队后路由依赖二次校验必须复用首次结果，不能被时钟窗口误拒。"""
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"):
            request = self._request()
            request.state = SimpleNamespace()
            timestamp = int(time.time())
            nonce = self._nonce()
            signature = app._sidecar_signature(
                timestamp, "POST", "/analyze-content", "", nonce
            )
            self.assertIsNone(app._require_sidecar_auth(
                request, str(timestamp), signature, nonce
            ))
            stale = timestamp - app.SIDECAR_CLOCK_SKEW_SECONDS - 1
            self.assertIsNone(app._require_sidecar_auth(
                request, str(stale), "tampered", self._nonce()
            ))

    def test_sidecar_auth_rejects_stale_timestamp_and_tampered_path(self):
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"):
            timestamp = int(time.time()) - app.SIDECAR_CLOCK_SKEW_SECONDS - 1
            nonce = self._nonce()
            signature = app._sidecar_signature(
                timestamp, "POST", "/analyze-content", "", nonce
            )
            with self.assertRaises(HTTPException) as stale:
                app._require_sidecar_auth(
                    self._request(), str(timestamp), signature, nonce
                )
            fresh = int(time.time())
            fresh_nonce = self._nonce()
            wrong_signature = app._sidecar_signature(
                fresh, "POST", "/health", "", fresh_nonce
            )
            with self.assertRaises(HTTPException) as tampered:
                app._require_sidecar_auth(
                    self._request(), str(fresh), wrong_signature, fresh_nonce
                )

        self.assertEqual(401, stale.exception.status_code)
        self.assertEqual(401, tampered.exception.status_code)

    def test_missing_secret_is_reported_as_unavailable(self):
        with patch.object(app, "SIDECAR_SECRET", ""):
            with self.assertRaises(HTTPException) as context:
                app._require_sidecar_auth(self._request())
        self.assertEqual(503, context.exception.status_code)

    async def _enter_lifespan(self):
        async with app.lifespan(app.app):
            pass

    def test_lifespan_fails_fast_when_secret_is_missing_or_short(self):
        for secret in ("", "x" * 31):
            with patch.object(app, "SIDECAR_SECRET", secret):
                with self.assertRaises(RuntimeError):
                    asyncio.run(self._enter_lifespan())

    def test_unauthenticated_analysis_is_rejected_before_taking_the_slot(self):
        """未签名请求不得先占推理槽：否则慢速 Multipart 能把合法分析饿死。"""
        events: list[str] = []

        class _SlotSpy:
            def __enter__(self):
                events.append("acquired")
                return self

            def __exit__(self, *args):
                events.append("released")
                return False

        request = SimpleNamespace(
            url=SimpleNamespace(path="/analyze-content", query=""),
            headers={},
            method="POST",
        )
        with patch.object(app, "SIDECAR_SECRET", "expected-secret"), patch.object(
            app, "inference_slots", _SlotSpy()
        ):
            response = asyncio.run(app.guard_analysis_uploads(request, lambda _: None))

        self.assertEqual(401, response.status_code)
        self.assertEqual([], events)


class NonceStoreEvictionTest(unittest.TestCase):
    """验证 nonce 存储的队首淘汰、过期重用位置与容量 fail-closed 边界。"""

    def setUp(self):
        app._seen_nonces.clear()

    def tearDown(self):
        app._seen_nonces.clear()

    @staticmethod
    def _nonce(label: str, index: int) -> str:
        # _NONCE_PATTERN 要求 16-128 个 [A-Za-z0-9_-] 字符，用固定前缀加长序号补齐。
        return f"{label}-{index:020d}"

    def test_expired_head_entries_are_evicted_before_capacity_refusal(self):
        """满载时队首过期条目必须先被淘汰，新 nonce 应成功登记而不是 503。"""
        now = time.monotonic()
        with patch.object(app, "MAX_TRACKED_NONCES", 8):
            for index in range(4):
                app._seen_nonces[self._nonce("expired-slot", index)] = now - 1
            for index in range(4):
                app._seen_nonces[self._nonce("live-slot", index)] = now + 300
            fresh = self._nonce("fresh-request", 1)

            app._consume_nonce(fresh)

            self.assertIn(fresh, app._seen_nonces)
            self.assertEqual(5, len(app._seen_nonces))

    def test_reused_expired_nonce_is_reinserted_at_the_tail(self):
        """过期后重用的 nonce 必须挪到队尾：对已存在键直接赋值会保留旧位置，
        未来过期时间挂在存活条目之后，队首淘汰循环将永久停摆。"""
        now = time.monotonic()
        stale = self._nonce("reused-nonce", 7)
        app._seen_nonces[self._nonce("live-head-entry", 1)] = now + 5
        app._seen_nonces[stale] = now - 1
        app._seen_nonces[self._nonce("live-tail-entry", 2)] = now + 10

        app._consume_nonce(stale)

        self.assertEqual(stale, next(reversed(app._seen_nonces)))
        # 插入顺序即过期顺序是队首淘汰的前提，重用后该不变量必须成立。
        expiries = list(app._seen_nonces.values())
        self.assertEqual(sorted(expiries), expiries)
        # 重用条目仍在有效期内，再次提交必须按重放拒绝。
        with self.assertRaises(HTTPException) as replay:
            app._consume_nonce(stale)
        self.assertEqual(401, replay.exception.status_code)

    def test_full_store_of_live_nonces_still_fails_closed(self):
        """全部为存活 nonce 的满载存储必须保持 503 fail-closed，不能被淘汰逻辑放行。"""
        now = time.monotonic()
        with patch.object(app, "MAX_TRACKED_NONCES", 8):
            for index in range(8):
                app._seen_nonces[self._nonce("saturating-nonce", index)] = now + 300
            fresh = self._nonce("late-request", 1)
            with self.assertRaises(HTTPException) as full:
                app._consume_nonce(fresh)
        self.assertEqual(503, full.exception.status_code)
        self.assertNotIn(fresh, app._seen_nonces)


class SlotReleaseAndExtremeAspectTest(unittest.TestCase):
    """验证极端宽高比预处理内存安全与排队断连下信号量无泄漏。"""

    def test_mobileclip_preprocess_handles_extreme_aspect_ratio_without_huge_resize(self):
        bgr = np.zeros((1, 2048, 3), dtype=np.uint8)
        mean = np.zeros((1, 1, 3), dtype=np.float32)
        std = np.ones((1, 1, 3), dtype=np.float32)
        tensor = app._preprocess_mobileclip_256(bgr, mean, std)
        self.assertEqual((1, 3, 256, 256), tensor.shape)

    def test_queued_cancel_releases_inference_slot_without_deadlock(self):
        import concurrent.futures
        import threading

        gate = threading.Event()
        ran_decode = []

        async def scenario():
            loop = asyncio.get_running_loop()
            sem = asyncio.Semaphore(1)
            with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
                loop.set_default_executor(pool)
                blocker = loop.run_in_executor(pool, gate.wait, 5.0)
                await asyncio.sleep(0.02)
                with patch.object(app, "inference_slots", sem), patch.object(
                    app,
                    "_decode_single_pass_bgr",
                    side_effect=lambda raw: (ran_decode.append(True), np.zeros((32, 32, 3), dtype=np.uint8))[1],
                ):
                    await sem.acquire()
                    request = SimpleNamespace(
                        state=SimpleNamespace(
                            inference_slot_handed_off=False,
                            inference_slot_loop=loop,
                        )
                    )
                    task = asyncio.create_task(
                        app.analyze_content(
                            request=request,
                            image=_FakeUploadFile(ImageBoundaryTest.png_bytes()),
                            hint="AUTO",
                            skip_ocr=True,
                        )
                    )
                    await asyncio.sleep(0.02)
                    task.cancel()
                    with self.assertRaises(asyncio.CancelledError):
                        await task
                    gate.set()
                    await blocker
                    await asyncio.sleep(0.05)
                    await asyncio.wait_for(sem.acquire(), timeout=1.0)
                    sem.release()

        asyncio.run(scenario())
        self.assertEqual([], ran_decode)


class LocalOfflineTtsTest(unittest.TestCase):
    """验证侧车本地离线 Kokoro-int8 TTS 懒加载、WAV 编码与空闲卸载。"""

    def test_resolve_kokoro_sid_maps_named_and_numeric_voices(self):
        self.assertEqual(47, app._resolve_kokoro_sid("zf_xiaoxiao"))
        self.assertEqual(50, app._resolve_kokoro_sid("ZM_YUNXI"))
        self.assertEqual(3, app._resolve_kokoro_sid("af_heart"))
        self.assertEqual(45, app._resolve_kokoro_sid("45"))
        # 未知、越界或非 ASCII 上标数字安全回落默认晓晓
        self.assertEqual(47, app._resolve_kokoro_sid("unknown_voice"))
        self.assertEqual(47, app._resolve_kokoro_sid("999"))
        self.assertEqual(47, app._resolve_kokoro_sid("²"))

    def test_pcm_float_to_wav_bytes_produces_valid_riff_wave(self):
        samples = np.array([0.0, 0.5, -0.5, 1.5, -1.5, np.nan, np.inf, -np.inf], dtype=np.float32)
        wav_bytes = app._pcm_float_to_wav_bytes(samples, 24000)
        self.assertTrue(wav_bytes.startswith(b"RIFF"))
        self.assertEqual(b"WAVE", wav_bytes[8:12])
        self.assertEqual(44 + 8 * 2, len(wav_bytes))
        pcm = np.frombuffer(wav_bytes[44:], dtype="<i2")
        self.assertEqual(0, int(pcm[5]))
        self.assertEqual(32767, int(pcm[6]))
        self.assertEqual(-32767, int(pcm[7]))
        with self.assertRaises(ValueError):
            app._pcm_float_to_wav_bytes(samples, 0)

    def test_trim_tts_silence_removes_excess_padding_and_keeps_margins(self):
        sr = 16000
        # 500ms 前导静音 + 300ms 语音 + 600ms 尾部静音 = 1.4s
        lead = np.zeros(int(sr * 0.5), dtype=np.float32)
        voice = np.full(int(sr * 0.3), 0.25, dtype=np.float32)
        tail = np.zeros(int(sr * 0.6), dtype=np.float32)
        combined = np.concatenate([lead, voice, tail])
        trimmed = app._trim_tts_silence(combined, sr)
        # 应裁成 30ms 前导 + 300ms 语音 + 70ms 尾气 = 0.40s
        self.assertAlmostEqual(0.40, trimmed.size / sr, delta=0.02)

    def test_select_tts_engine_kind_routes_matcha_and_kokoro(self):
        with patch.object(app, "_matcha_model_ready", return_value=True), patch.object(
            app, "_kokoro_model_ready", return_value=True
        ):
            self.assertEqual("matcha", app._select_tts_engine_kind("matcha_zh_en"))
            self.assertEqual("matcha", app._select_tts_engine_kind(None))
            self.assertEqual("kokoro", app._select_tts_engine_kind("zf_xiaoxiao"))
            self.assertEqual("kokoro", app._select_tts_engine_kind("zm_yunxi"))
        # 仅安装其一时自动回退到已就绪引擎
        with patch.object(app, "_matcha_model_ready", return_value=False), patch.object(
            app, "_kokoro_model_ready", return_value=True
        ):
            self.assertEqual("kokoro", app._select_tts_engine_kind("matcha_zh_en"))
        with patch.object(app, "_matcha_model_ready", return_value=True), patch.object(
            app, "_kokoro_model_ready", return_value=False
        ):
            self.assertEqual("matcha", app._select_tts_engine_kind("zf_xiaoxiao"))

    def test_evict_idle_models_unloads_tts_engine_after_ttl(self):
        manager = app.ModelLifecycleManager()
        manager._tts_engine = object()
        manager._tts_last_used = time.monotonic() - (app.TTS_IDLE_TTL_SECONDS + 5)
        with patch.object(app, "_trim_native_heap") as trim_mock:
            manager.evict_idle_models()
        self.assertIsNone(manager._tts_engine)
        trim_mock.assert_called_once()

    def test_evict_idle_models_skips_tts_when_synthesis_lock_is_held(self):
        manager = app.ModelLifecycleManager()
        sentinel = object()
        manager._tts_engine = sentinel
        manager._tts_last_used = time.monotonic() - (app.TTS_IDLE_TTL_SECONDS + 5)
        with manager._tts_inference_lock:
            manager.evict_idle_models()
        self.assertIs(sentinel, manager._tts_engine)

    def test_tts_middleware_rejects_unauthenticated_and_oversized_payloads(self):
        secret = "0123456789abcdef0123456789abcdef"
        called = []

        async def fake_call_next(_request):
            called.append(True)
            return app.JSONResponse(status_code=200, content={"ok": True})

        with patch.object(app, "SIDECAR_SECRET", secret):
            unauth_req = SimpleNamespace(
                method="POST",
                url=SimpleNamespace(path="/tts/synthesize", query=""),
                headers={"content-length": "128"},
                state=SimpleNamespace(),
            )
            resp = asyncio.run(app.guard_analysis_uploads(unauth_req, fake_call_next))
            self.assertEqual(401, resp.status_code)
            self.assertEqual([], called)

            ts = int(time.time())
            nonce = "tts-oversized-nonce-0001"
            sig = app._sidecar_signature(ts, "POST", "/tts/synthesize", "", nonce)
            oversized_req = SimpleNamespace(
                method="POST",
                url=SimpleNamespace(path="/tts/synthesize", query=""),
                headers={
                    "content-length": str(app.TTS_MAX_REQUEST_BYTES + 1),
                    app.SIDECAR_TIMESTAMP_HEADER: str(ts),
                    app.SIDECAR_SIGNATURE_HEADER: sig,
                    app.SIDECAR_NONCE_HEADER: nonce,
                },
                state=SimpleNamespace(),
            )
            resp2 = asyncio.run(app.guard_analysis_uploads(oversized_req, fake_call_next))
            self.assertEqual(413, resp2.status_code)
            self.assertEqual([], called)

    def test_security_hardening_rejects_default_secret_bad_timestamp_and_chunked_analyze(self):
        # 1. 默认占位符 CHANGE_ME 密钥必须在 lifespan 启动即拒绝
        with patch.object(app, "SIDECAR_SECRET", "CHANGE_ME_0123456789abcdef0123456789"):
            async def _enter():
                async with app.lifespan(app.app):
                    pass
            with self.assertRaises(RuntimeError):
                asyncio.run(_enter())

        secret = "0123456789abcdef0123456789abcdef"

        async def fake_call_next(_request):
            return app.JSONResponse(status_code=200, content={"ok": True})

        with patch.object(app, "SIDECAR_SECRET", secret):
            # 2. 超长时间戳必须直接返回 401（防止 float() OverflowError）
            huge_ts_req = SimpleNamespace(
                method="POST",
                url=SimpleNamespace(path="/analyze-content", query=""),
                headers={
                    "content-length": "16",
                    app.SIDECAR_TIMESTAMP_HEADER: "9" * 400,
                    app.SIDECAR_SIGNATURE_HEADER: "deadbeef",
                    app.SIDECAR_NONCE_HEADER: "nonce-huge-ts-001",
                },
                state=SimpleNamespace(),
            )
            resp_ts = asyncio.run(app.guard_analysis_uploads(huge_ts_req, fake_call_next))
            self.assertEqual(401, resp_ts.status_code)

            # 3. 负 Content-Length 返回 400
            ts = int(time.time())
            nonce_neg = "nonce-neg-len-001"
            sig_neg = app._sidecar_signature(ts, "POST", "/analyze-content", "", nonce_neg)
            neg_req = SimpleNamespace(
                method="POST",
                url=SimpleNamespace(path="/analyze-content", query=""),
                headers={
                    "content-length": "-5",
                    app.SIDECAR_TIMESTAMP_HEADER: str(ts),
                    app.SIDECAR_SIGNATURE_HEADER: sig_neg,
                    app.SIDECAR_NONCE_HEADER: nonce_neg,
                },
                state=SimpleNamespace(),
            )
            resp_neg = asyncio.run(app.guard_analysis_uploads(neg_req, fake_call_next))
            self.assertEqual(400, resp_neg.status_code)

            # 4. /analyze-content 缺失 Content-Length（chunked 绕过）返回 411
            nonce_chunked = "nonce-chunked-001"
            sig_chunked = app._sidecar_signature(ts, "POST", "/analyze-content", "", nonce_chunked)
            chunked_req = SimpleNamespace(
                method="POST",
                url=SimpleNamespace(path="/analyze-content", query=""),
                headers={
                    app.SIDECAR_TIMESTAMP_HEADER: str(ts),
                    app.SIDECAR_SIGNATURE_HEADER: sig_chunked,
                    app.SIDECAR_NONCE_HEADER: nonce_chunked,
                },
                state=SimpleNamespace(),
            )
            resp_chunked = asyncio.run(app.guard_analysis_uploads(chunked_req, fake_call_next))
            self.assertEqual(411, resp_chunked.status_code)

    def test_download_tts_model_rejects_non_https_and_verifies_sha256(self):
        import hashlib
        import importlib.util
        import pathlib
        import tempfile

        script_path = pathlib.Path(__file__).resolve().parent / "scripts" / "download_tts_model.py"
        spec = importlib.util.spec_from_file_location("download_tts_model", script_path)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaises(ValueError):
                mod._install_kokoro(
                    tmp,
                    precision="int8",
                    custom_url="http://example.com/model.tar.bz2",
                    force=True,
                )
            with self.assertRaises(ValueError):
                mod._download_file("http://example.com/model.onnx", os.path.join(tmp, "model.onnx"))

            sample = pathlib.Path(tmp) / "sample.onnx"
            payload = b"omninest-tts-checksum-test"
            sample.write_bytes(payload)
            expected = hashlib.sha256(payload).hexdigest()
            mod._verify_sha256(str(sample), expected)
            with self.assertRaises(RuntimeError):
                mod._verify_sha256(str(sample), "0" * 64)
            with self.assertRaises(ValueError):
                mod._verify_sha256(str(sample), "not-a-valid-sha256")


if __name__ == "__main__":
    unittest.main()
