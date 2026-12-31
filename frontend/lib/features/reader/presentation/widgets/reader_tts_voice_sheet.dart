import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/reader/application/reader_tts_playback_controller.dart';
import 'package:omninest/features/reader/application/reader_tts_speed_controller.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 打开阅读器内个人朗读渠道与音色选择面板（自适应阅读器当前主题色板）。
///
/// 管理员在配置中心开放的所有神经语音渠道（本地离线 / 微软 Azure / OpenAI 兼容）
/// 与内置「设备系统语音」在此并列展示，读者可按个人偏好自由切换渠道与音色并独立持久化。
Future<void> showReaderTtsVoiceSheet({
  required BuildContext context,
  required ReaderTtsPlaybackController controller,
  required ReaderViewSettings? settings,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: _ReaderTtsVoiceSheetContent(
            controller: controller,
            settings: settings,
          ),
        ),
  );
}

class _ReaderTtsVoiceSheetContent extends ConsumerStatefulWidget {
  const _ReaderTtsVoiceSheetContent({
    required this.controller,
    required this.settings,
  });

  final ReaderTtsPlaybackController controller;
  final ReaderViewSettings? settings;

  @override
  ConsumerState<_ReaderTtsVoiceSheetContent> createState() =>
      _ReaderTtsVoiceSheetContentState();
}

class _ReaderTtsVoiceSheetContentState
    extends ConsumerState<_ReaderTtsVoiceSheetContent> {
  List<ReaderSystemVoiceOption> _systemVoices =
      const <ReaderSystemVoiceOption>[];
  bool _loadingSystemVoices = false;
  bool _systemVoicesRequested = false;
  bool _selecting = false;
  late String _browsingChannel;

  @override
  void initState() {
    super.initState();
    _browsingChannel = widget.controller.activeProvider;
    if (_browsingChannel == 'system') {
      _systemVoicesRequested = true;
      unawaited(_loadSystemVoices());
    }
  }

  Future<void> _loadSystemVoices() async {
    setState(() => _loadingSystemVoices = true);
    final voices = await widget.controller.listSystemVoices();
    if (!mounted) return;
    setState(() {
      _systemVoices = voices;
      _loadingSystemVoices = false;
    });
  }

  void _switchBrowsingChannel(String channelId) {
    if (_browsingChannel == channelId) return;
    setState(() => _browsingChannel = channelId);
    if (channelId == 'system' && !_systemVoicesRequested) {
      _systemVoicesRequested = true;
      unawaited(_loadSystemVoices());
    }
  }

  Future<void> _selectNeuralVoice(String providerId, String? voiceId) async {
    if (_selecting) return;
    _selecting = true;
    final store = ref.read(readerTtsPreferenceStoreProvider);
    try {
      await store.savePreferredProvider(providerId);
      await store.saveNeuralVoiceOverride(providerId, voiceId);
    } on Object {
      // 本地持久化失败不阻断即时切音色。
    }
    if (mounted) {
      Navigator.of(context).maybePop();
    }
    unawaited(
      widget.controller.setPreferredVoice(
        voiceId,
        provider: providerId,
        forNeural: true,
      ),
    );
  }

  Future<void> _selectSystemVoice(ReaderSystemVoiceOption? option) async {
    if (_selecting) return;
    _selecting = true;
    final store = ref.read(readerTtsPreferenceStoreProvider);
    try {
      await store.savePreferredProvider('system');
      await store.saveSystemVoice(name: option?.name, locale: option?.locale);
    } on Object {
      // 本地持久化失败不阻断即时切音色。
    }
    if (mounted) {
      Navigator.of(context).maybePop();
    }
    unawaited(
      widget.controller.setPreferredVoice(
        option?.name,
        provider: 'system',
        locale: option?.locale,
        forNeural: false,
      ),
    );
  }

  String _channelSubtitle(
    String channelId, {
    required bool isZh,
  }) => switch (channelId) {
    'sidecar' => isZh ? '本地 AI 侧车 · 双档离线语音' : 'Local AI Sidecar · Offline TTS',
    'azure' => isZh ? '微软 Azure 神经语音' : 'Microsoft Azure Neural',
    'openai' => isZh ? 'OpenAI 兼容神经语音' : 'OpenAI-Compatible Neural',
    _ => isZh ? '设备系统语音（离线内置）' : 'Device System TTS',
  };

  @override
  Widget build(BuildContext context) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final scheme = Theme.of(context).colorScheme;
    final s = widget.settings;
    final bg = s?.controlSurfaceColor ?? scheme.surfaceContainerHigh;
    final fg = s?.onSurfaceColor ?? scheme.onSurface;
    final muted = s?.onSurfaceVariantColor ?? scheme.onSurfaceVariant;
    final accent = s?.accentColor ?? scheme.primary;
    final line = s?.lineColor ?? scheme.outlineVariant.withValues(alpha: 0.45);
    final isDark =
        s?.isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final badgeFg = isDark ? accent : (Color.lerp(accent, fg, 0.25) ?? accent);

    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.72;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final providers = ctrl.availableProviders;
        // 若当前浏览的渠道已被管理员下线，自动切回当前生效渠道或系统语音。
        final effectiveChannel =
            _browsingChannel == 'system' ||
                    providers.any((p) => p.id == _browsingChannel)
                ? _browsingChannel
                : ctrl.activeProvider;
        if (effectiveChannel == 'system' && !_systemVoicesRequested) {
          _systemVoicesRequested = true;
          scheduleMicrotask(() {
            if (mounted) unawaited(_loadSystemVoices());
          });
        }

        ReaderTtsProviderOption? selectedProviderInfo;
        for (final p in providers) {
          if (p.id == effectiveChannel) {
            selectedProviderInfo = p;
            break;
          }
        }

        return SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 540,
                maxHeight: maxSheetHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Material(
                  key: const ValueKey('readerTtsVoiceSheet'),
                  color: bg,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: line),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.record_voice_over_rounded,
                              size: 18,
                              color: badgeFg,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isZh ? '朗读引擎与音色' : 'Reading Engine & Voice',
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: AppTypography.titleSmall,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _channelSubtitle(
                                      effectiveChannel,
                                      isZh: isZh,
                                    ),
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: AppTypography.labelMicro,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: isZh ? '关闭' : 'Close',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: muted,
                              ),
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ],
                        ),
                      ),
                      if (providers.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final p in providers) ...[
                                  _ChannelTabPill(
                                    key: ValueKey(
                                      'readerTtsChannelTab_${p.id}',
                                    ),
                                    label: p.label,
                                    selected: effectiveChannel == p.id,
                                    isActivePlayback:
                                        ctrl.activeProvider == p.id,
                                    fg: fg,
                                    muted: muted,
                                    accent: badgeFg,
                                    line: line,
                                    onTap: () => _switchBrowsingChannel(p.id),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                _ChannelTabPill(
                                  key: const ValueKey(
                                    'readerTtsChannelTab_system',
                                  ),
                                  label: isZh ? '设备系统' : 'System',
                                  selected: effectiveChannel == 'system',
                                  isActivePlayback:
                                      ctrl.activeProvider == 'system',
                                  fg: fg,
                                  muted: muted,
                                  accent: badgeFg,
                                  line: line,
                                  onTap: () => _switchBrowsingChannel('system'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      Divider(height: 1, color: line),
                      Flexible(
                        child:
                            selectedProviderInfo != null
                                ? _buildNeuralList(
                                  providerInfo: selectedProviderInfo,
                                  isZh: isZh,
                                  fg: fg,
                                  muted: muted,
                                  accent: badgeFg,
                                )
                                : _buildSystemList(
                                  isZh: isZh,
                                  fg: fg,
                                  muted: muted,
                                  accent: badgeFg,
                                ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNeuralList({
    required ReaderTtsProviderOption providerInfo,
    required bool isZh,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    final isCurrentProvider =
        widget.controller.activeProvider == providerInfo.id;
    final overrideId = widget.controller.neuralVoiceOverride;
    final followChannelDefault =
        isCurrentProvider && (overrideId == null || overrideId.isEmpty);

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        _VoiceRow(
          title: isZh ? '跟随该渠道默认音色' : 'Channel Default Voice',
          subtitle:
              providerInfo.defaultVoice.isNotEmpty
                  ? (isZh
                      ? '当前默认：${providerInfo.defaultVoice}'
                      : 'Default: ${providerInfo.defaultVoice}')
                  : (isZh ? '随配置中心默认发音人自动同步' : 'Use server default voice'),
          selected: followChannelDefault,
          fg: fg,
          muted: muted,
          accent: accent,
          onTap: () => unawaited(_selectNeuralVoice(providerInfo.id, null)),
        ),
        for (final voice in providerInfo.voices)
          _VoiceRow(
            title: voice.label,
            subtitle:
                voice.style.isNotEmpty
                    ? '${voice.style} · ${voice.language}'
                    : voice.language,
            selected:
                isCurrentProvider &&
                !followChannelDefault &&
                overrideId == voice.id,
            fg: fg,
            muted: muted,
            accent: accent,
            onTap:
                () => unawaited(_selectNeuralVoice(providerInfo.id, voice.id)),
          ),
      ],
    );
  }

  Widget _buildSystemList({
    required bool isZh,
    required Color fg,
    required Color muted,
    required Color accent,
  }) {
    final isCurrentSystem = widget.controller.activeProvider == 'system';
    final activeName =
        isCurrentSystem ? widget.controller.activeVoiceLabel : null;
    final displayVoices = _systemVoices.take(30).toList();
    if (activeName != null &&
        activeName.isNotEmpty &&
        !displayVoices.any((v) => v.name == activeName)) {
      for (final voice in _systemVoices.skip(30)) {
        if (voice.name == activeName) {
          displayVoices.insert(0, voice);
          break;
        }
      }
    }
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        _VoiceRow(
          title: isZh ? '跟随系统默认音色' : 'System Default Voice',
          subtitle:
              isZh ? '自动按当前章节语言选择设备默认发音人' : 'Auto select by chapter language',
          selected:
              isCurrentSystem && (activeName == null || activeName.isEmpty),
          fg: fg,
          muted: muted,
          accent: accent,
          onTap: () => unawaited(_selectSystemVoice(null)),
        ),
        if (_loadingSystemVoices)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Text(
              isZh ? '正在读取本机已安装音色…' : 'Loading installed voices…',
              style: TextStyle(color: muted, fontSize: AppTypography.bodySmall),
            ),
          )
        else if (_systemVoices.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Text(
              isZh
                  ? '当前设备未暴露可选系统音色。管理员可在「系统管理 → 配置中心」开放本地离线、微软 Azure 或 OpenAI 兼容神经语音渠道。'
                  : 'No selectable system voices found. Admins can enable Local Offline, Azure, or OpenAI-compatible TTS channels in Config Center.',
              style: TextStyle(
                color: muted,
                fontSize: AppTypography.bodySmall,
                height: 1.5,
              ),
            ),
          )
        else ...[
          for (final voice in displayVoices)
            _VoiceRow(
              title: voice.name,
              subtitle: voice.locale,
              selected: isCurrentSystem && activeName == voice.name,
              fg: fg,
              muted: muted,
              accent: accent,
              onTap: () => unawaited(_selectSystemVoice(voice)),
            ),
          if (widget.controller.availableProviders.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Text(
                isZh
                    ? '提示：管理员可在「系统管理 → 配置中心」同时开放本地离线、微软 Azure 或 OpenAI 兼容神经语音渠道供读者自由选用。'
                    : 'Tip: Admins can enable Local Offline, Azure, or OpenAI-compatible channels in Config Center.',
                style: TextStyle(
                  color: muted,
                  fontSize: AppTypography.labelMicro,
                  height: 1.45,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _ChannelTabPill extends StatelessWidget {
  const _ChannelTabPill({
    super.key,
    required this.label,
    required this.selected,
    required this.isActivePlayback,
    required this.fg,
    required this.muted,
    required this.accent,
    required this.line,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isActivePlayback;
  final Color fg;
  final Color muted;
  final Color accent;
  final Color line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color:
                selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? accent.withValues(alpha: 0.55) : line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isActivePlayback) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? accent : fg,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.fg,
    required this.muted,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final Color fg;
  final Color muted;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? accent : fg,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: muted,
                          fontSize: AppTypography.labelMicro,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (selected)
                Icon(Icons.check_rounded, size: 18, color: accent)
              else
                const SizedBox(width: 18),
            ],
          ),
        ),
      ),
    );
  }
}
