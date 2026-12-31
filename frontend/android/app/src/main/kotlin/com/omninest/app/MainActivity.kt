package com.omninest.app

import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.util.Rational
import android.view.KeyEvent
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var pipChannel: MethodChannel? = null
    private var pipEligible = false
    private var readerVolumeChannel: MethodChannel? = null
    private var volumeKeyPagingEnabled = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 从首帧启用 Edge-to-Edge 并取消系统强制导航栏黑底/对比层，消除全面屏底部黑边。
        WindowCompat.setDecorFitsSystemWindows(window, false)
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
        enableHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        // 部分厂商 ROM 在多窗口、PiP 或息屏返回后会重置首选显示模式，恢复时重新对齐高刷。
        enableHighRefreshRate()
    }

    /// 锁定与当前物理分辨率一致的最高刷新率模式（90/120Hz），
    /// 避免高刷设备上的 Flutter SurfaceView 被系统默认限制在 60Hz，同时绝不改动分辨率。
    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return
        }
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val currentMode = activeDisplay.mode
            val bestMode = activeDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate }
                ?: return
            if (bestMode.refreshRate > 60.5f &&
                (bestMode.refreshRate > currentMode.refreshRate ||
                    window.attributes.preferredDisplayModeId != bestMode.modeId)
            ) {
                window.attributes = window.attributes.apply {
                    preferredDisplayModeId = bestMode.modeId
                }
            }
        } catch (_: Throwable) {
            // 个别定制 ROM 不允许查询/切换显示模式时静默回退系统默认刷新率。
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val pip = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "omninest/pip"
        )
        pip.setMethodCallHandler { call, result ->
            when (call.method) {
                "setVideoPlaybackActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    pipEligible = active
                    applyPipParams(active)
                    result.success(true)
                }
                "isInPipMode" -> result.success(isInPictureInPictureMode)
                else -> result.notImplemented()
            }
        }
        // 复用同一通道实例，便于在引擎卸载时统一注销回调。
        pipChannel = pip

        // 阅读器音量键翻页：开启后拦截音量键并转发方向，关闭后恢复系统音量。
        val volume = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "omninest/reader_volume"
        )
        volume.setMethodCallHandler { call, result ->
            when (call.method) {
                "setEnabled" -> {
                    volumeKeyPagingEnabled = call.argument<Boolean>("enabled") ?: false
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        readerVolumeChannel = volume
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pipChannel?.setMethodCallHandler(null)
        pipChannel = null
        readerVolumeChannel?.setMethodCallHandler(null)
        readerVolumeChannel = null
        pipEligible = false
        volumeKeyPagingEnabled = false
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        pipEligible = false
        volumeKeyPagingEnabled = false
        super.onDestroy()
    }

    // 构建 PiP 参数；Android 12+ 支持 auto-enter。
    private fun buildPipParams(autoEnter: Boolean): PictureInPictureParams? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return null
        }
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(16, 9))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(autoEnter)
        }
        return builder.build()
    }

    private fun applyPipParams(videoActive: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val params = buildPipParams(autoEnter = videoActive) ?: return
        try {
            setPictureInPictureParams(params)
        } catch (_: IllegalStateException) {
            // 不在可更新 PiP 参数的状态（如已 finish）时忽略。
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (volumeKeyPagingEnabled) {
            when (event.keyCode) {
                KeyEvent.KEYCODE_VOLUME_UP, KeyEvent.KEYCODE_VOLUME_DOWN -> {
                    if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                        readerVolumeChannel?.invokeMethod(
                            "onVolumeKey",
                            if (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP) "up" else "down"
                        )
                    }
                    return true
                }
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Android 12+ 靠 auto-enter；更早版本在此手动进入，必须先检查系统特性并捕获状态异常防止崩溃。
        if (!pipEligible || Build.VERSION.SDK_INT < Build.VERSION_CODES.O || Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return
        }
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) {
            return
        }
        val params = buildPipParams(autoEnter = false) ?: return
        try {
            enterPictureInPictureMode(params)
        } catch (_: IllegalStateException) {
            // 系统设置禁用了 PiP 或 Activity 处于不可切换态时忽略。
        } catch (_: UnsupportedOperationException) {
            // 低内存/Android Go 设备不支持 PiP 时忽略。
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("pipChanged", isInPictureInPictureMode)
    }
}
