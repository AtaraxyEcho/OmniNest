import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/reader/application/reader_neural_tts_engine.dart';
import 'package:omninest/features/reader/application/reader_tts_clip_player.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';

class _ChannelMeta {
  const _ChannelMeta({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String subtitle;
}

const List<_ChannelMeta> _kChannels = <_ChannelMeta>[
  _ChannelMeta(
    id: 'sidecar',
    label: '本地 AI 侧车（离线免费）',
    shortLabel: '本地离线',
    subtitle:
        '复用现有 vision-sidecar 双档离线引擎：Matcha 极速档（普通 CPU 零停顿）与 Kokoro 高精多音色档（高配 CPU / GPU），空闲 3 分钟自动卸载归还内存',
  ),
  _ChannelMeta(
    id: 'azure',
    label: '微软 Azure Speech',
    shortLabel: '微软 Azure',
    subtitle: '官方 F0 免费层每月 50 万字符免费，支持正版晓晓 / 云希 / 云健等高拟真神经音色',
  ),
  _ChannelMeta(
    id: 'openai',
    label: '自定义 OpenAI 兼容',
    shortLabel: 'OpenAI 兼容',
    subtitle: '接入硅基流动 CosyVoice2、Fish-Speech 或任意 /v1/audio/speech 兼容语音服务',
  ),
];

const List<(String, String)> _kSidecarVoices = <(String, String)>[
  ('matcha_zh_en', '极速中英 · Matcha（推荐）'),
  ('zf_xiaoxiao', '晓晓 · Kokoro 女声'),
  ('zf_xiaobei', '晓北 · Kokoro 女声'),
  ('zf_xiaoni', '晓妮 · Kokoro 女声'),
  ('zf_xiaoyi', '晓伊 · Kokoro 女声'),
  ('zm_yunxi', '云希 · Kokoro 男声'),
  ('zm_yunjian', '云健 · Kokoro 有声书'),
  ('zm_yunyang', '云扬 · Kokoro 播音'),
  ('af_heart', 'Heart · 英文女声'),
  ('am_adam', 'Adam · 英文男声'),
];

const List<(String, String)> _kAzureVoices = <(String, String)>[
  ('zh-CN-XiaoxiaoNeural', '晓晓 · 温暖叙事女声'),
  ('zh-CN-YunxiNeural', '云希 · 自然男声'),
  ('zh-CN-YunjianNeural', '云健 · 沉稳有声书'),
  ('zh-CN-XiaoyiNeural', '晓伊 · 轻快女声'),
  ('zh-CN-YunyangNeural', '云扬 · 新闻播音'),
  ('zh-CN-XiaochenNeural', '晓辰 · 松弛对话'),
  ('en-US-AvaMultilingualNeural', 'Ava · 多语种女声'),
];

class _OpenAiPreset {
  const _OpenAiPreset({
    required this.label,
    required this.baseUrl,
    required this.model,
    required this.voice,
  });

  final String label;
  final String baseUrl;
  final String model;
  final String voice;
}

const List<_OpenAiPreset> _kOpenAiPresets = <_OpenAiPreset>[
  _OpenAiPreset(
    label: '硅基流动 CosyVoice2',
    baseUrl: 'https://api.siliconflow.cn',
    model: 'FunAudioLLM/CosyVoice2-0.5B',
    voice: 'FunAudioLLM/CosyVoice2-0.5B:alex',
  ),
  _OpenAiPreset(
    label: 'OpenAI 官方',
    baseUrl: 'https://api.openai.com',
    model: 'gpt-4o-mini-tts',
    voice: 'nova',
  ),
  _OpenAiPreset(
    label: '本机兼容容器',
    baseUrl: 'http://127.0.0.1:8880',
    model: 'kokoro',
    voice: 'zf_xiaoxiao',
  ),
];

/// 系统管理 → 配置中心（阅读分组）内嵌的「多渠道神经语音（TTS）」快捷配置与试听卡片。
///
/// 管理员可并行开启多个独立语音渠道（本地 AI 侧车 / 微软 Azure / OpenAI 兼容），
/// 互不互斥；读者可在阅读器「朗读音色」面板中自由切换已开放渠道与个人音色。
class AdminReaderTtsSection extends ConsumerStatefulWidget {
  const AdminReaderTtsSection({
    super.key,
    this.isDesktop = false,
    this.onConfigSaved,
  });

  final bool isDesktop;
  final VoidCallback? onConfigSaved;

  @override
  ConsumerState<AdminReaderTtsSection> createState() =>
      _AdminReaderTtsSectionState();
}

class _AdminReaderTtsSectionState extends ConsumerState<AdminReaderTtsSection> {
  final _sidecarVoiceCtrl = TextEditingController();
  final _azureRegionCtrl = TextEditingController();
  final _azureKeyCtrl = TextEditingController();
  final _azureVoiceCtrl = TextEditingController();
  final _openAiBaseUrlCtrl = TextEditingController();
  final _openAiKeyCtrl = TextEditingController();
  final _openAiModelCtrl = TextEditingController();
  final _openAiVoiceCtrl = TextEditingController();

  ReaderTtsAudioClipPlayer? _auditionPlayer;
  bool _loading = true;
  bool _saving = false;
  bool _testing = false;
  bool _auditionPlaying = false;
  String? _loadError;
  bool _canManage = false;
  bool _dirty = false;
  int _auditionEpoch = 0;

  /// 当前正在编辑查看的渠道页签（`sidecar` / `azure` / `openai`），不影响其他渠道的开关态。
  String _editingChannel = 'sidecar';

  /// 新用户默认推荐渠道（`system` / `sidecar` / `azure` / `openai`）。
  String _defaultProvider = 'system';

  /// 三个独立渠道开关（互不互斥，可同时开启）。
  bool _sidecarEnabled = false;
  bool _azureEnabled = false;
  bool _openAiEnabled = false;

  bool _azureKeyConfigured = false;
  bool _clearAzureKey = false;
  bool _openAiKeyConfigured = false;
  bool _clearOpenAiKey = false;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadConfig());
  }

  @override
  void dispose() {
    _auditionEpoch++;
    _sidecarVoiceCtrl.dispose();
    _azureRegionCtrl.dispose();
    _azureKeyCtrl.dispose();
    _azureVoiceCtrl.dispose();
    _openAiBaseUrlCtrl.dispose();
    _openAiKeyCtrl.dispose();
    _openAiModelCtrl.dispose();
    _openAiVoiceCtrl.dispose();
    final player = _auditionPlayer;
    _auditionPlayer = null;
    if (player != null) {
      unawaited(player.dispose());
    }
    super.dispose();
  }

  bool _isSuperAdmin() {
    final user = ref.read(authSessionProvider).asData?.value.user;
    if (user == null) return false;
    return user.role == 'SUPER_ADMIN' || user.roles.contains('SUPER_ADMIN');
  }

  bool _isChannelEnabled(String channelId) => switch (channelId) {
    'sidecar' => _sidecarEnabled,
    'azure' => _azureEnabled,
    'openai' => _openAiEnabled,
    _ => false,
  };

  void _setChannelEnabled(String channelId, bool enabled) {
    setState(() {
      _dirty = true;
      switch (channelId) {
        case 'sidecar':
          _sidecarEnabled = enabled;
        case 'azure':
          _azureEnabled = enabled;
        case 'openai':
          _openAiEnabled = enabled;
      }
      // 首次启用某个渠道时顺手设为默认推荐；关闭当前默认渠道时自动回退到其余已开渠道或系统语音。
      if (enabled && _defaultProvider == 'system') {
        _defaultProvider = channelId;
      } else if (!enabled && _defaultProvider == channelId) {
        if (_sidecarEnabled) {
          _defaultProvider = 'sidecar';
        } else if (_azureEnabled) {
          _defaultProvider = 'azure';
        } else if (_openAiEnabled) {
          _defaultProvider = 'openai';
        } else {
          _defaultProvider = 'system';
        }
      }
    });
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    if (widget.isDesktop) {
      showDesktopToast(
        context,
        message,
        kind: isError ? DesktopToastKind.error : DesktopToastKind.success,
      );
    } else {
      showOmniFeedback(
        context,
        message,
        severity:
            isError ? OmniFeedbackSeverity.error : OmniFeedbackSeverity.success,
      );
    }
  }

  Future<void> _loadConfig() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    if (!_isSuperAdmin()) {
      setState(() {
        _loading = false;
        _canManage = false;
      });
      return;
    }
    try {
      final config = await ref.read(readerTtsServiceProvider).loadAdminConfig();
      if (!mounted) return;
      _sidecarVoiceCtrl.text = config.sidecarVoice;
      _azureRegionCtrl.text = config.azureRegion;
      _azureKeyCtrl.clear();
      _azureVoiceCtrl.text = config.azureVoice;
      _openAiBaseUrlCtrl.text = config.openAiBaseUrl;
      _openAiKeyCtrl.clear();
      _openAiModelCtrl.text = config.openAiModel;
      _openAiVoiceCtrl.text = config.openAiVoice;
      setState(() {
        _loading = false;
        _loadError = null;
        _canManage = config.canManage && _isSuperAdmin();
        _dirty = false;
        _defaultProvider = config.defaultProvider;
        _sidecarEnabled = config.sidecarEnabled;
        _azureEnabled = config.azureEnabled;
        _openAiEnabled = config.openAiEnabled;
        _azureKeyConfigured = config.azureApiKeyConfigured;
        _clearAzureKey = false;
        _openAiKeyConfigured = config.openAiApiKeyConfigured;
        _clearOpenAiKey = false;
        if (config.defaultProvider != 'system' &&
            _kChannels.any((c) => c.id == config.defaultProvider)) {
          _editingChannel = config.defaultProvider;
        }
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _canManage = false;
        _loadError =
            describeUserFacingError(
              error,
              l10n: AppLocalizations.of(context),
            ).displayMessage;
      });
    }
  }

  Future<void> _save() async {
    if (_openAiEnabled && _openAiBaseUrlCtrl.text.trim().isEmpty) {
      _notify('开放 OpenAI 兼容渠道前请先填写服务基础地址', isError: true);
      setState(() => _editingChannel = 'openai');
      return;
    }
    if (_azureEnabled) {
      if (_azureRegionCtrl.text.trim().isEmpty) {
        _notify('开放微软 Azure Speech 渠道前请先填写区域编码（例如 eastasia）', isError: true);
        setState(() => _editingChannel = 'azure');
        return;
      }
      final hasAzureKey =
          _azureKeyCtrl.text.trim().isNotEmpty ||
          (_azureKeyConfigured && !_clearAzureKey);
      if (!hasAzureKey) {
        _notify('开放微软 Azure Speech 渠道前请先填写订阅密钥', isError: true);
        setState(() => _editingChannel = 'azure');
        return;
      }
    }
    // 校验默认推荐渠道不能指向已关闭的渠道。
    var resolvedDefault = _defaultProvider;
    if (resolvedDefault != 'system' && !_isChannelEnabled(resolvedDefault)) {
      resolvedDefault =
          _sidecarEnabled
              ? 'sidecar'
              : _azureEnabled
              ? 'azure'
              : _openAiEnabled
              ? 'openai'
              : 'system';
    }
    unawaited(_stopAudition());
    setState(() => _saving = true);
    try {
      await ref
          .read(readerTtsServiceProvider)
          .saveAdminConfig(
            defaultProvider: resolvedDefault,
            sidecarEnabled: _sidecarEnabled,
            sidecarVoice:
                _sidecarVoiceCtrl.text.trim().isEmpty
                    ? 'matcha_zh_en'
                    : _sidecarVoiceCtrl.text.trim(),
            azureEnabled: _azureEnabled,
            azureRegion:
                _azureRegionCtrl.text.trim().isEmpty
                    ? 'eastasia'
                    : _azureRegionCtrl.text.trim(),
            azureVoice:
                _azureVoiceCtrl.text.trim().isEmpty
                    ? 'zh-CN-XiaoxiaoNeural'
                    : _azureVoiceCtrl.text.trim(),
            azureApiKey: _azureKeyCtrl.text.trim(),
            clearAzureApiKey: _clearAzureKey,
            openAiEnabled: _openAiEnabled,
            openAiBaseUrl: _openAiBaseUrlCtrl.text.trim(),
            openAiModel:
                _openAiModelCtrl.text.trim().isEmpty
                    ? 'tts-1'
                    : _openAiModelCtrl.text.trim(),
            openAiVoice:
                _openAiVoiceCtrl.text.trim().isEmpty
                    ? 'zh-CN-XiaoxiaoNeural'
                    : _openAiVoiceCtrl.text.trim(),
            openAiApiKey: _openAiKeyCtrl.text.trim(),
            clearOpenAiApiKey: _clearOpenAiKey,
          );
      if (!mounted) return;
      _dirty = false;
      ref.invalidate(readerTtsConfigStatusProvider);
      ref.invalidate(adminConfigsProvider);
      widget.onConfigSaved?.call();
      await _loadConfig();
      if (!mounted) return;
      _notify('语音渠道配置已保存，全端阅读器将立即生效');
    } on Object catch (error) {
      if (!mounted) return;
      ref.invalidate(readerTtsConfigStatusProvider);
      ref.invalidate(adminConfigsProvider);
      _notify(
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testAudition(String channelId) async {
    if (channelId == 'azure' &&
        _clearAzureKey &&
        _azureKeyCtrl.text.trim().isEmpty) {
      _notify('已标记清除 Azure 密钥，请先输入新密钥后再试听', isError: true);
      return;
    }
    if (channelId == 'openai' &&
        _clearOpenAiKey &&
        _openAiKeyCtrl.text.trim().isEmpty) {
      _notify('已标记清除旧 API Key，请先保存配置后再进行无密钥试听', isError: true);
      return;
    }
    final epoch = ++_auditionEpoch;
    setState(() => _testing = true);
    try {
      final clip = await ref
          .read(readerTtsServiceProvider)
          .testAudition(
            provider: channelId,
            baseUrl:
                channelId == 'openai' ? _openAiBaseUrlCtrl.text.trim() : null,
            azureRegion:
                channelId == 'azure' ? _azureRegionCtrl.text.trim() : null,
            apiKey: switch (channelId) {
              'azure' => _azureKeyCtrl.text.trim(),
              'openai' => _openAiKeyCtrl.text.trim(),
              _ => null,
            },
            model: channelId == 'openai' ? _openAiModelCtrl.text.trim() : null,
            voice: switch (channelId) {
              'sidecar' => _sidecarVoiceCtrl.text.trim(),
              'azure' => _azureVoiceCtrl.text.trim(),
              'openai' => _openAiVoiceCtrl.text.trim(),
              _ => null,
            },
            speed: 1.0,
          );
      if (!mounted || epoch != _auditionEpoch) return;
      if (clip.bytes.isEmpty) {
        _notify('服务端未返回有效音频数据', isError: true);
        return;
      }
      final player = _auditionPlayer ??= createReaderTtsAudioClipPlayer();
      setState(() => _auditionPlaying = true);
      await player.playBytes(
        clip.bytes,
        contentType: clip.contentType,
        onCompleted: () {
          if (mounted && epoch == _auditionEpoch) {
            setState(() => _auditionPlaying = false);
          }
        },
      );
      if (!mounted || epoch != _auditionEpoch) return;
      _notify('试听音频已播放（${(clip.bytes.length / 1024).toStringAsFixed(1)} KB）');
    } on Object catch (error) {
      if (!mounted || epoch != _auditionEpoch) return;
      setState(() => _auditionPlaying = false);
      _notify(
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
        isError: true,
      );
    } finally {
      if (mounted && epoch == _auditionEpoch) {
        setState(() => _testing = false);
      }
    }
  }

  Future<void> _stopAudition() async {
    _auditionEpoch++;
    final player = _auditionPlayer;
    if (player != null) {
      await player.stop();
    }
    if (mounted) {
      setState(() {
        _auditionPlaying = false;
        _testing = false;
      });
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String keyName,
    bool obscure = false,
    Widget? trailing,
    ValueChanged<String>? onChanged,
  }) {
    void handleChanged(String value) {
      _dirty = true;
      onChanged?.call(value);
    }

    if (widget.isDesktop) {
      return DesktopTextField(
        keyName: keyName,
        controller: controller,
        label: label,
        hint: hint,
        obscure: obscure,
        onChanged: handleChanged,
        trailing: trailing,
      );
    }
    final hosted = MobileShellScope.isHosted(context);
    final scheme = Theme.of(context).colorScheme;
    final ink = hosted ? context.env.ink : scheme.onSurface;
    final muted = hosted ? context.env.inkMuted : scheme.onSurfaceVariant;
    final line =
        hosted
            ? context.env.line13
            : scheme.outlineVariant.withValues(alpha: 0.45);
    final accent = hosted ? context.env.accentInk : scheme.primary;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: line),
    );
    return TextField(
      key: ValueKey(keyName),
      controller: controller,
      obscureText: obscure,
      onChanged: handleChanged,
      style: TextStyle(color: ink, fontSize: AppTypography.bodyMedium),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: muted, fontSize: AppTypography.bodySmall),
        hintStyle: TextStyle(
          color: muted.withValues(alpha: 0.72),
          fontSize: AppTypography.bodySmall,
        ),
        filled: true,
        fillColor:
            hosted
                ? context.env.segmentBg
                : scheme.surfaceContainerLowest.withValues(alpha: 0.6),
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: accent.withValues(alpha: 0.75)),
        ),
        border: border,
        isDense: true,
        suffixIcon: trailing,
      ),
    );
  }

  Widget _buildVoiceChips({
    required List<(String, String)> voices,
    required TextEditingController controller,
  }) {
    final current = controller.text.trim();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (id, label) in voices)
          if (widget.isDesktop)
            DesktopButton(
              label: label,
              variant: DesktopButtonVariant.soft,
              subtle: true,
              active: current == id,
              onPressed:
                  () => setState(() {
                    controller.text = id;
                    _dirty = true;
                  }),
            )
          else
            ChoiceChip(
              label: Text(
                label,
                style: const TextStyle(fontSize: AppTypography.labelSmall),
              ),
              selected: current == id,
              onSelected:
                  (_) => setState(() {
                    controller.text = id;
                    _dirty = true;
                  }),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // 监听会话与全局配置变更：冷启动权限就绪或原表行编辑/回滚后自动双向同步，避免旧表单覆盖新值。
    ref.listen(authSessionProvider, (previous, next) {
      final wasSuper =
          previous?.asData?.value.user?.roles.contains('SUPER_ADMIN') == true ||
          previous?.asData?.value.user?.role == 'SUPER_ADMIN';
      final isSuper =
          next.asData?.value.user?.roles.contains('SUPER_ADMIN') == true ||
          next.asData?.value.user?.role == 'SUPER_ADMIN';
      if (!wasSuper && isSuper && !_loading) {
        unawaited(_loadConfig());
      }
    });
    ref.listen(adminConfigsProvider, (previous, next) {
      if (next.hasValue && !_saving && !_dirty && !_loading) {
        unawaited(_loadConfig());
      }
    });
    final statusAsync = ref.watch(readerTtsConfigStatusProvider);
    final status = statusAsync.asData?.value ?? const ReaderTtsConfigStatus();
    final skin = widget.isDesktop ? DesktopSkin.of(context) : null;
    final hosted = !widget.isDesktop && MobileShellScope.isHosted(context);
    final scheme = Theme.of(context).colorScheme;
    final ink = skin?.text ?? (hosted ? context.env.ink : scheme.onSurface);
    final muted =
        skin?.text3 ??
        (hosted ? context.env.inkMuted : scheme.onSurfaceVariant);
    final line =
        skin?.line ??
        (hosted
            ? context.env.line13
            : scheme.outlineVariant.withValues(alpha: 0.4));
    final accent =
        skin?.accent ?? (hosted ? context.env.accentInk : scheme.primary);

    final activeProviders = status.effectiveProviders;
    final activeBadgeText =
        activeProviders.isEmpty
            ? '仅设备系统语音'
            : '已开放：${activeProviders.map((p) => p.label).join(' · ')}';

    final editingMeta = _kChannels.firstWhere(
      (c) => c.id == _editingChannel,
      orElse: () => _kChannels.first,
    );
    final editingEnabled = _isChannelEnabled(_editingChannel);

    final defaultChoices = <(String, String)>[
      ('system', '设备系统语音'),
      if (_sidecarEnabled) ('sidecar', '本地离线'),
      if (_azureEnabled) ('azure', '微软 Azure'),
      if (_openAiEnabled) ('openai', 'OpenAI 兼容'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.isDesktop)
              const DesktopEyebrow('神经语音朗读（TTS）多渠道配置与试听')
            else
              Text(
                '神经语音朗读（TTS）多渠道配置',
                style: TextStyle(
                  color: ink,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color:
                    status.neuralEnabled
                        ? accent.withValues(alpha: 0.14)
                        : line.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color:
                      status.neuralEnabled
                          ? accent.withValues(alpha: 0.45)
                          : line,
                ),
              ),
              child: Text(
                activeBadgeText,
                style: TextStyle(
                  fontSize:
                      widget.isDesktop
                          ? DesktopType.sizeCaption
                          : AppTypography.labelMicro,
                  color: status.neuralEnabled ? accent : muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '各渠道独立开关、互不互斥：配置并开放后，读者可在阅读器「朗读音色」面板自由切换任意已开放渠道与个人音色（设备系统语音始终内置兜底）。',
          style: TextStyle(
            fontSize:
                widget.isDesktop
                    ? DesktopType.sizeSmall
                    : AppTypography.bodySmall,
            color: muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        if (_loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '正在读取神经语音渠道配置…',
              style: TextStyle(fontSize: AppTypography.bodySmall, color: muted),
            ),
          )
        else if (_loadError != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: line),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '读取配置失败：$_loadError',
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: muted,
                  ),
                ),
                if (widget.isDesktop)
                  DesktopButton(
                    label: '重试',
                    icon: Icons.refresh_rounded,
                    variant: DesktopButtonVariant.soft,
                    onPressed: () => unawaited(_loadConfig()),
                  )
                else
                  TextButton.icon(
                    onPressed: () => unawaited(_loadConfig()),
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: const Text('重试'),
                  ),
              ],
            ),
          )
        else if (!_canManage)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: line),
            ),
            child: Text(
              '$activeBadgeText；仅超级管理员可配置与开放服务端神经语音渠道。',
              style: TextStyle(fontSize: AppTypography.bodySmall, color: muted),
            ),
          )
        else ...[
          // 渠道配置页签栏（标注每个渠道独立的开启/关闭状态，绝非互斥单选）
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final channel in _kChannels)
                if (widget.isDesktop)
                  DesktopButton(
                    key: ValueKey('adminTtsChannelTab_${channel.id}'),
                    label:
                        '${channel.label} · ${_isChannelEnabled(channel.id) ? '已开启' : '未开启'}',
                    variant:
                        _editingChannel == channel.id
                            ? DesktopButtonVariant.primary
                            : DesktopButtonVariant.soft,
                    subtle: _editingChannel != channel.id,
                    active: _isChannelEnabled(channel.id),
                    onPressed: () {
                      unawaited(_stopAudition());
                      setState(() => _editingChannel = channel.id);
                    },
                  )
                else
                  ChoiceChip(
                    key: ValueKey('adminTtsChannelTab_${channel.id}'),
                    label: Text(
                      '${channel.shortLabel} · ${_isChannelEnabled(channel.id) ? '开' : '关'}',
                      style: const TextStyle(
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                    selected: _editingChannel == channel.id,
                    onSelected: (_) {
                      unawaited(_stopAudition());
                      setState(() => _editingChannel = channel.id);
                    },
                  ),
            ],
          ),
          const SizedBox(height: 10),

          // 当前选中渠道的独立开关与说明框
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color:
                  skin != null
                      ? skin.bg.withValues(alpha: 0.30)
                      : (hosted ? context.env.segmentBg : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: editingEnabled ? accent.withValues(alpha: 0.42) : line,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '开放「${editingMeta.label}」给全站读者',
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        editingMeta.subtitle,
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch.adaptive(
                  key: ValueKey('adminTtsChannelToggle_$_editingChannel'),
                  value: editingEnabled,
                  onChanged:
                      (value) => _setChannelEnabled(_editingChannel, value),
                ),
              ],
            ),
          ),

          // 各渠道具体配置表单
          if (_editingChannel == 'sidecar') ...[
            const SizedBox(height: 12),
            Text(
              '该渠道默认发音人（Matcha 极速档适合普通 CPU/NAS 零停顿；Kokoro 高精档适合高配 CPU 或 GPU）',
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: muted,
              ),
            ),
            const SizedBox(height: 8),
            _buildVoiceChips(
              voices: _kSidecarVoices,
              controller: _sidecarVoiceCtrl,
            ),
            const SizedBox(height: 10),
            _buildField(
              controller: _sidecarVoiceCtrl,
              label: '侧车默认音色编码',
              hint: 'matcha_zh_en / zf_xiaoxiao / zm_yunxi',
              keyName: 'adminTtsSidecarVoiceField',
            ),
          ] else if (_editingChannel == 'azure') ...[
            const SizedBox(height: 12),
            _buildVoiceChips(
              voices: _kAzureVoices,
              controller: _azureVoiceCtrl,
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final regionField = _buildField(
                  controller: _azureRegionCtrl,
                  label: 'Azure 区域编码（Region）',
                  hint: 'eastasia / southeastasia / eastus',
                  keyName: 'adminTtsAzureRegionField',
                );
                final voiceField = _buildField(
                  controller: _azureVoiceCtrl,
                  label: 'Azure 默认音色（Voice）',
                  hint: 'zh-CN-XiaoxiaoNeural',
                  keyName: 'adminTtsAzureVoiceField',
                );
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: regionField),
                      const SizedBox(width: 10),
                      Expanded(child: voiceField),
                    ],
                  );
                }
                return Column(
                  children: [
                    regionField,
                    const SizedBox(height: 10),
                    voiceField,
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            _buildField(
              controller: _azureKeyCtrl,
              label: 'Azure Speech 订阅密钥（Subscription Key）',
              hint:
                  _azureKeyConfigured && !_clearAzureKey
                      ? '已保存密钥（留空保持不变，输入新值可轮换）'
                      : '从 Azure Portal 语音资源「密钥和终结点」复制',
              keyName: 'adminTtsAzureKeyField',
              obscure: _obscureKey,
              onChanged: (v) {
                if (_clearAzureKey && v.isNotEmpty) {
                  setState(() => _clearAzureKey = false);
                }
              },
              trailing: _buildSecretTrailing(
                configured: _azureKeyConfigured && !_clearAzureKey,
                muted: muted,
                onClear: () {
                  _azureKeyCtrl.clear();
                  setState(() {
                    _clearAzureKey = true;
                    _dirty = true;
                  });
                },
              ),
            ),
          ] else if (_editingChannel == 'openai') ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in _kOpenAiPresets)
                  if (widget.isDesktop)
                    DesktopButton(
                      label: preset.label,
                      variant: DesktopButtonVariant.soft,
                      subtle: true,
                      onPressed:
                          () => setState(() {
                            _openAiBaseUrlCtrl.text = preset.baseUrl;
                            _openAiModelCtrl.text = preset.model;
                            _openAiVoiceCtrl.text = preset.voice;
                            _dirty = true;
                          }),
                    )
                  else
                    ActionChip(
                      label: Text(
                        preset.label,
                        style: const TextStyle(
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                      onPressed:
                          () => setState(() {
                            _openAiBaseUrlCtrl.text = preset.baseUrl;
                            _openAiModelCtrl.text = preset.model;
                            _openAiVoiceCtrl.text = preset.voice;
                            _dirty = true;
                          }),
                    ),
              ],
            ),
            const SizedBox(height: 10),
            _buildField(
              controller: _openAiBaseUrlCtrl,
              label: 'OpenAI 兼容服务基础地址',
              hint: 'https://api.siliconflow.cn 或 http://127.0.0.1:8880',
              keyName: 'adminTtsBaseUrlField',
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final modelField = _buildField(
                  controller: _openAiModelCtrl,
                  label: '模型名称（model）',
                  hint: 'FunAudioLLM/CosyVoice2-0.5B / gpt-4o-mini-tts',
                  keyName: 'adminTtsModelField',
                );
                final voiceField = _buildField(
                  controller: _openAiVoiceCtrl,
                  label: '默认音色（voice）',
                  hint: 'nova / alloy / 自定义音色',
                  keyName: 'adminTtsVoiceField',
                );
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: modelField),
                      const SizedBox(width: 10),
                      Expanded(child: voiceField),
                    ],
                  );
                }
                return Column(
                  children: [
                    modelField,
                    const SizedBox(height: 10),
                    voiceField,
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            _buildField(
              controller: _openAiKeyCtrl,
              label: '鉴权 API Key（可选）',
              hint:
                  _openAiKeyConfigured && !_clearOpenAiKey
                      ? '已保存密钥（留空保持不变，输入新值可轮换）'
                      : '本地自托管无鉴权服务可留空',
              keyName: 'adminTtsApiKeyField',
              obscure: _obscureKey,
              onChanged: (v) {
                if (_clearOpenAiKey && v.isNotEmpty) {
                  setState(() => _clearOpenAiKey = false);
                }
              },
              trailing: _buildSecretTrailing(
                configured: _openAiKeyConfigured && !_clearOpenAiKey,
                muted: muted,
                onClear: () {
                  _openAiKeyCtrl.clear();
                  setState(() {
                    _clearOpenAiKey = true;
                    _dirty = true;
                  });
                },
              ),
            ),
          ],

          // 默认推荐渠道（供尚未手动选过音色的读者开箱使用）
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '新用户默认推荐：',
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: muted,
                ),
              ),
              for (final (id, label) in defaultChoices)
                if (widget.isDesktop)
                  DesktopButton(
                    key: ValueKey('adminTtsDefault_$id'),
                    label: label,
                    variant: DesktopButtonVariant.soft,
                    subtle: true,
                    active: _defaultProvider == id,
                    onPressed:
                        () => setState(() {
                          _defaultProvider = id;
                          _dirty = true;
                        }),
                  )
                else
                  ChoiceChip(
                    key: ValueKey('adminTtsDefault_$id'),
                    label: Text(
                      label,
                      style: const TextStyle(
                        fontSize: AppTypography.labelMicro,
                      ),
                    ),
                    selected: _defaultProvider == id,
                    onSelected:
                        (_) => setState(() {
                          _defaultProvider = id;
                          _dirty = true;
                        }),
                  ),
            ],
          ),

          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (widget.isDesktop) ...[
                DesktopButton(
                  key: const ValueKey('adminTtsSaveButton'),
                  label: _saving ? '保存中…' : '保存渠道配置',
                  icon:
                      _saving
                          ? Icons.hourglass_top_rounded
                          : Icons.save_outlined,
                  variant: DesktopButtonVariant.primary,
                  busy: _saving,
                  onPressed: _saving ? null : () => unawaited(_save()),
                ),
                DesktopButton(
                  key: const ValueKey('adminTtsTestButton'),
                  label: _testing ? '合成试听中…' : '试听「${editingMeta.shortLabel}」',
                  icon:
                      _testing
                          ? Icons.graphic_eq_rounded
                          : Icons.volume_up_rounded,
                  variant: DesktopButtonVariant.soft,
                  busy: _testing,
                  onPressed:
                      _testing
                          ? null
                          : () => unawaited(_testAudition(_editingChannel)),
                ),
                if (_auditionPlaying)
                  DesktopButton(
                    key: const ValueKey('adminTtsStopAuditionButton'),
                    label: '停止试听',
                    icon: Icons.stop_rounded,
                    variant: DesktopButtonVariant.ghost,
                    onPressed: () => unawaited(_stopAudition()),
                  ),
              ] else ...[
                FilledButton.icon(
                  key: const ValueKey('adminTtsSaveButton'),
                  onPressed: _saving ? null : () => unawaited(_save()),
                  icon: Icon(
                    _saving ? Icons.hourglass_top_rounded : Icons.save_outlined,
                    size: 16,
                  ),
                  label: Text(_saving ? '保存中…' : '保存渠道配置'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('adminTtsTestButton'),
                  onPressed:
                      _testing
                          ? null
                          : () => unawaited(_testAudition(_editingChannel)),
                  icon: Icon(
                    _testing
                        ? Icons.graphic_eq_rounded
                        : Icons.volume_up_rounded,
                    size: 16,
                  ),
                  label: Text(
                    _testing ? '合成试听中…' : '试听${editingMeta.shortLabel}',
                  ),
                ),
                if (_auditionPlaying)
                  TextButton.icon(
                    key: const ValueKey('adminTtsStopAuditionButton'),
                    onPressed: () => unawaited(_stopAudition()),
                    icon: const Icon(Icons.stop_rounded, size: 16),
                    label: const Text('停止试听'),
                  ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSecretTrailing({
    required bool configured,
    required Color muted,
    required VoidCallback onClear,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (configured)
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
            ),
            onPressed: onClear,
            child: Text(
              '清除',
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: muted,
              ),
            ),
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          padding: EdgeInsets.zero,
          icon: Icon(
            _obscureKey
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
            color: muted,
          ),
          onPressed: () => setState(() => _obscureKey = !_obscureKey),
        ),
      ],
    );
  }
}
