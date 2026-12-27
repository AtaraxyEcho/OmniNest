import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/app_switch.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/features/music/presentation/player/music_visual_color_picker.dart';

/// 编辑视觉面板的分区：桌面沉浸、移动端背景与移动端歌词样式。
///
/// 分区按"参数真实作用于哪个端"划分：桌面组只含桌面沉浸播放页消费的
/// 参数，移动端背景组与歌词组只含移动端播放页消费的参数；宿主按需注入，
/// 面板上不允许出现当前端调了没有反应的控件。
enum MusicVisualEditorSection { desktop, mobileBackground, mobileLyrics }

/// 编辑视觉窗口的面板：桌面沉浸与移动端歌词样式两个分区。
///
/// 独立成库（文件名沿用历史命名）以便直接做 Widget 测试：面板只依赖
/// 传入的视觉设置与回调，不依赖沉浸舞台的 Provider 与路由状态。
/// 改动即时经 [onChanged] 预览，[onSave] 落库，[onClose] 放弃预览。
class MusicVisualEditorPanel extends StatefulWidget {
  const MusicVisualEditorPanel({
    super.key,
    required this.palette,
    required this.source,
    required this.onChanged,
    required this.onSave,
    required this.onClose,
    this.lyricScrollMode = true,
    this.onLyricScrollModeChanged,
    this.sections = const <MusicVisualEditorSection>{
      MusicVisualEditorSection.desktop,
      MusicVisualEditorSection.mobileLyrics,
    },
  });

  final MusicImmersivePalette palette;
  final PortalMusicVisualizerSettings source;

  /// 歌词区域形态（设备级偏好，写回本机存储而非跨端视觉设置）：
  /// true 为滚动歌词，false 为多行歌词。
  final bool lyricScrollMode;
  final ValueChanged<bool>? onLyricScrollModeChanged;
  final ValueChanged<PortalMusicVisualizerSettings> onChanged;
  final ValueChanged<PortalMusicVisualizerSettings> onSave;
  final VoidCallback onClose;

  /// 展示哪些分区（桌面沉浸页传 desktop，移动端播放页传 mobileLyrics）。
  final Set<MusicVisualEditorSection> sections;

  @override
  State<MusicVisualEditorPanel> createState() => _MusicVisualEditorPanelState();
}

class _MusicVisualEditorPanelState extends State<MusicVisualEditorPanel> {
  late PortalMusicVisualizerSettings _draft;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _draft = widget.source;
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 面板 UI 配色：外层已固定注入深色 Theme，此处从深色上下文派生，
  /// 不沿用沉浸播放的固定深色调色板。
  MusicImmersivePalette _editorPalette(BuildContext context) {
    return MusicImmersivePalette.fromColorScheme(Theme.of(context).colorScheme);
  }

  /// 歌词区域形态：宿主传入的设备级偏好映射为两种形态之一。
  PortalLyricLayoutMode get _layoutMode =>
      widget.lyricScrollMode
          ? PortalLyricLayoutMode.scroll
          : PortalLyricLayoutMode.multiline;

  @override
  Widget build(BuildContext context) {
    // 面板统一复用深色主题样式：黑玻璃底色与内嵌表单件（开关、滑条、
    // 下拉、按钮）都在深色 Theme 下渲染，浅色主题不再保留实底分支，
    // 与深色主题观感完全一致。
    return Theme(
      data: musicVisualEditorDarkTheme,
      child: Builder(builder: _buildPanel),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final disablesBlur = LowPerfScope.disablesBlur(context);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: disablesBlur ? 0.96 : 0.82),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.portalMusicVisualizerEdit,
                    style: TextStyle(
                      color: _editorPalette(context).text,
                      fontSize: AppTypography.titleLarge,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.portalMusicVisualizerResetDefault,
                  onPressed: _resetToDefault,
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    color: _editorPalette(context).text,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: widget.onClose,
                  icon: Icon(
                    Icons.close_rounded,
                    color: _editorPalette(context).text,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  if (widget.sections.contains(
                    MusicVisualEditorSection.desktop,
                  ))
                    _VisualEditorSection(
                      palette: _editorPalette(context),
                      title: l10n.musicVisualizerGroupDesktop,
                      children: [
                        _VisualSwitch(
                          palette: _editorPalette(context),
                          label: l10n.portalMusicVisualizerLyrics,
                          value: _draft.lyrics.enabled,
                          scopeLabel: l10n.musicVisualizerScopeAll,
                          onChanged:
                              (value) => _update(
                                _draft.copyWith(
                                  lyrics: _draft.lyrics.copyWith(
                                    enabled: value,
                                  ),
                                ),
                              ),
                        ),
                        if (_draft.lyrics.enabled) ...[
                          // 桌面布局三预设：面向用户的方向以**歌词区域**描述
                          // （枚举 `left`/`right` 指卡组侧，两者互为镜像），
                          // 选项顺序也按歌词所在侧排列。
                          _VisualControlGap(
                            scopeLabel: l10n.musicVisualizerScopeDesktop,
                            child: AppDropdown<PortalMusicLayout>(
                              label: l10n.musicVisualizerLayout,
                              value: _draft.lyrics.layout,
                              items: [
                                for (final entry in _lyricLayoutOrder)
                                  AppDropdownItem(
                                    value: entry,
                                    label: _lyricLayoutLabel(l10n, entry),
                                  ),
                              ],
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        layout: value ?? _draft.lyrics.layout,
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                          // 居中布局即多行歌词固定窗口、两侧为滚动歌词，
                          // 形态由布局唯一决定，不再单独暴露形态下拉。
                          // 译文行开关：两种形态共用，关闭后译文行不渲染。
                          _VisualSwitch(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerLyricTranslation,
                            value: _draft.lyrics.translationEnabled,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      translationEnabled: value,
                                    ),
                                  ),
                                ),
                          ),
                          // 逐字填充仅在两侧布局的滚动歌词生效；桌面
                          // 居中布局是固定四行窗口，无逐字位，开关随组合隐藏。
                          if (widget.lyricScrollMode &&
                              _draft.lyrics.layout != PortalMusicLayout.center)
                            _VisualSwitch(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricKaraokeFill,
                              value: _draft.lyrics.wordFillEnabled,
                              scopeLabel: l10n.musicVisualizerScopeAll,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        wordFillEnabled: value,
                                      ),
                                    ),
                                  ),
                            ),
                          // 在读行底衬背景（样例黑色高亮带）开关。
                          _VisualSwitch(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerActiveBackground,
                            value: _draft.lyrics.activeLineBackgroundEnabled,
                            scopeLabel: l10n.musicVisualizerScopeDesktop,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      activeLineBackgroundEnabled: value,
                                    ),
                                  ),
                                ),
                          ),
                          // 在读行下方时间标签（样例 lyric-meta 胶囊）：
                          // 居中固定窗口不放这一行，开关随组合隐藏。
                          if (_draft.lyrics.layout != PortalMusicLayout.center)
                            _VisualSwitch(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricTimeTag,
                              value: _draft.lyrics.timeTagEnabled,
                              scopeLabel: l10n.musicVisualizerScopeDesktop,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        timeTagEnabled: value,
                                      ),
                                    ),
                                  ),
                            ),
                          // 在读/未读字号（px）：未显式设定前取该布局的
                          // 样例基准；译文等派生尺寸按同比缩放。
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerActiveFontScale,
                            value: _desktopActiveFontPx(),
                            min: kMusicDesktopActiveFontMinPx.toDouble(),
                            max: kMusicDesktopActiveFontMaxPx.toDouble(),
                            divisions:
                                kMusicDesktopActiveFontMaxPx -
                                kMusicDesktopActiveFontMinPx,
                            displayAsInteger: true,
                            valueSuffix: ' px',
                            scopeLabel: l10n.musicVisualizerScopeDesktop,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      activeFontSizePx: value.round(),
                                    ),
                                  ),
                                ),
                          ),
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerInactiveFontScale,
                            value: _desktopInactiveFontPx(),
                            min: kMusicDesktopInactiveFontMinPx.toDouble(),
                            max: kMusicDesktopInactiveFontMaxPx.toDouble(),
                            divisions:
                                kMusicDesktopInactiveFontMaxPx -
                                kMusicDesktopInactiveFontMinPx,
                            displayAsInteger: true,
                            valueSuffix: ' px',
                            scopeLabel: l10n.musicVisualizerScopeDesktop,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      inactiveFontSizePx: value.round(),
                                    ),
                                  ),
                                ),
                          ),
                          // 桌面行距：同一设置值也作用于移动端滚动歌词，
                          // 故徽标为通用而非桌面专属。
                          _buildLineSpacingSlider(
                            context,
                            l10n,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                          ),
                          // 非当前句强度：桌面按它缩放样例透明度阶梯，
                          // 与移动端共用同一设置值。
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.portalMusicVisualizerInactiveOpacity,
                            value: _draft.lyrics.inactiveOpacity,
                            min: 0.25,
                            max: 1,
                            divisions: 15,
                            valuePercent: true,
                            displayAsInteger: true,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      inactiveOpacity: value,
                                    ),
                                  ),
                                ),
                          ),
                          // 歌词颜色在桌面复刻形态同样生效：改色后覆盖
                          // 样例常量，恢复默认（纯白）回落样例色。
                          MusicVisualPaintField(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerLyricCurrentColor,
                            value: _draft.lyrics.currentPaint,
                            defaultValue:
                                PortalLyricVisualSettings.defaults.currentPaint,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (paint) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      currentPaint: paint,
                                    ),
                                  ),
                                ),
                          ),
                          MusicVisualPaintField(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerLyricInactiveColor,
                            value: _draft.lyrics.inactivePaint,
                            defaultValue:
                                PortalLyricVisualSettings
                                    .defaults
                                    .inactivePaint,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (paint) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      inactivePaint: paint,
                                    ),
                                  ),
                                ),
                          ),
                          // 歌词时间轴校准滑杆已移除：校准入口统一收敛
                          // 到居右布局歌词列顶部的 ±0.2s 按钮与行菜单。
                        ],
                        // 堆叠卡片开关：与歌词相互独立，控制封面卡组
                        // 及其下方音频参数胶囊的显隐。
                        _VisualSwitch(
                          palette: _editorPalette(context),
                          label: l10n.musicVisualizerDeckToggle,
                          value: _draft.deckEnabled,
                          scopeLabel: l10n.musicVisualizerScopeDesktop,
                          onChanged:
                              (value) =>
                                  _update(_draft.copyWith(deckEnabled: value)),
                        ),
                        // 播放器显隐与歌词开关相互独立，不嵌进歌词启用块。
                        _VisualSwitch(
                          palette: _editorPalette(context),
                          label: l10n.musicVisualizerPlayerVisible,
                          value: _draft.player.enabled,
                          scopeLabel: l10n.musicVisualizerScopeDesktop,
                          onChanged:
                              (value) => _update(
                                _draft.copyWith(
                                  player: _draft.player.copyWith(
                                    enabled: value,
                                  ),
                                ),
                              ),
                        ),
                        _VisualSwitch(
                          palette: _editorPalette(context),
                          label: l10n.portalMusicVisualizerProgressControl,
                          value: _draft.player.progressEnabled,
                          scopeLabel: l10n.musicVisualizerScopeDesktop,
                          onChanged:
                              (value) => _update(
                                _draft.copyWith(
                                  player: _draft.player.copyWith(
                                    progressEnabled: value,
                                  ),
                                ),
                              ),
                        ),
                        _VisualSwitch(
                          palette: _editorPalette(context),
                          label: l10n.portalMusicVisualizerVolume,
                          value: _draft.player.volumeEnabled,
                          scopeLabel: l10n.musicVisualizerScopeDesktop,
                          onChanged:
                              (value) => _update(
                                _draft.copyWith(
                                  player: _draft.player.copyWith(
                                    volumeEnabled: value,
                                  ),
                                ),
                              ),
                        ),
                      ],
                    ),
                  if (widget.sections.contains(
                    MusicVisualEditorSection.mobileBackground,
                  ))
                    _VisualEditorSection(
                      palette: _editorPalette(context),
                      title: l10n.musicVisualizerGroupMobileBackground,
                      children: [
                        _MobileBackdropLivePreview(
                          style: _draft.mobileBackdropStyle,
                          darkness: _draft.mobileBackdropDarkness,
                          previewLine: l10n.desktopNpPreviewLine1,
                          secondaryLine: l10n.desktopNpPreviewLine2,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry
                                in <(PortalMobileBackdropStyle, String)>[
                                  (
                                    PortalMobileBackdropStyle.ambient,
                                    l10n.musicBackdropAmbientGlow,
                                  ),
                                  (
                                    PortalMobileBackdropStyle.gradient,
                                    l10n.musicBackdropAlbumGradient,
                                  ),
                                  (
                                    PortalMobileBackdropStyle.blurCover,
                                    l10n.musicBackdropBlurCover,
                                  ),
                                  (
                                    PortalMobileBackdropStyle.library,
                                    l10n.musicBackdropWallpaperLibrary,
                                  ),
                                  (
                                    PortalMobileBackdropStyle.plain,
                                    l10n.musicBackdropPlain,
                                  ),
                                ]) ...[
                              SizedBox(
                                width: 108,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: GestureDetector(
                                    onTap:
                                        () => _update(
                                          _draft.copyWith(
                                            mobileBackdropStyle: entry.$1,
                                          ),
                                        ),
                                    child: AnimatedContainer(
                                      duration: MotionToken.reduced(
                                        context,
                                        MotionToken.fast,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _draft.mobileBackdropStyle ==
                                                    entry.$1
                                                ? _editorPalette(
                                                  context,
                                                ).accent.withValues(alpha: 0.18)
                                                : _editorPalette(context)
                                                    .surface
                                                    .withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color:
                                              _draft.mobileBackdropStyle ==
                                                      entry.$1
                                                  ? _editorPalette(
                                                    context,
                                                  ).accent
                                                  : MobileEnvPalette
                                                      .dark
                                                      .line12,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        entry.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color:
                                              _draft.mobileBackdropStyle ==
                                                      entry.$1
                                                  ? _editorPalette(
                                                    context,
                                                  ).accent
                                                  : MobileEnvPalette.dark.ink,
                                          fontSize: AppTypography.labelSmall,
                                          fontWeight:
                                              _draft.mobileBackdropStyle ==
                                                      entry.$1
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_draft.mobileBackdropStyle ==
                            PortalMobileBackdropStyle.blurCover)
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.musicBackdropBlurRadius,
                            value: _draft.mobileBackdropBlur,
                            min: 0,
                            max: 60,
                            divisions: 60,
                            displayAsInteger: true,
                            valueSuffix: ' px',
                            scopeLabel: l10n.musicVisualizerScopeMobile,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(mobileBackdropBlur: value),
                                ),
                          ),
                        _VisualSlider(
                          palette: _editorPalette(context),
                          label: l10n.musicBackdropDarkness,
                          value: _draft.mobileBackdropDarkness,
                          min: 0.10,
                          max: 0.85,
                          divisions: 15,
                          valuePercent: true,
                          displayAsInteger: true,
                          scopeLabel: l10n.musicVisualizerScopeMobile,
                          onChanged:
                              (value) => _update(
                                _draft.copyWith(mobileBackdropDarkness: value),
                              ),
                        ),
                      ],
                    ),
                  if (widget.sections.contains(
                    MusicVisualEditorSection.mobileLyrics,
                  ))
                    _VisualEditorSection(
                      palette: _editorPalette(context),
                      title: l10n.musicVisualizerGroupMobileLyrics,
                      children: [
                        // 歌词开关与形态下拉是两端共用设置：桌面组存在时
                        // 由桌面组承载，避免同一控件在面板上出现两次。
                        if (!widget.sections.contains(
                          MusicVisualEditorSection.desktop,
                        )) ...[
                          _VisualSwitch(
                            palette: _editorPalette(context),
                            label: l10n.portalMusicVisualizerLyrics,
                            value: _draft.lyrics.enabled,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      enabled: value,
                                    ),
                                  ),
                                ),
                          ),
                          _VisualControlGap(
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            child: AppDropdown<PortalLyricLayoutMode>(
                              label: l10n.musicVisualizerLyricMode,
                              value: _layoutMode,
                              items: [
                                AppDropdownItem(
                                  value: PortalLyricLayoutMode.scroll,
                                  label: l10n.musicVisualizerLyricModeScroll,
                                ),
                                AppDropdownItem(
                                  value: PortalLyricLayoutMode.multiline,
                                  label: l10n.musicVisualizerLyricModeMultiline,
                                ),
                              ],
                              onChanged:
                                  (value) =>
                                      widget.onLyricScrollModeChanged?.call(
                                        (value ?? _layoutMode) ==
                                            PortalLyricLayoutMode.scroll,
                                      ),
                            ),
                          ),
                        ],
                        if (_draft.lyrics.enabled) ...[
                          // 字号以 px 表达（主流方案）：12–32px 整段歌词共用。
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.musicVisualizerLyricFontSize,
                            value: _draft.lyrics.fontSizePx.toDouble(),
                            min: 12,
                            max: 32,
                            divisions: 20,
                            displayAsInteger: true,
                            valueSuffix: ' px',
                            scopeLabel: l10n.musicVisualizerScopeMobile,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      fontSizePx: value.round(),
                                    ),
                                  ),
                                ),
                          ),
                          if (widget.lyricScrollMode) ...[
                            // 逐字填充仅在滚动形态生效（移动端入口；
                            // 桌面组存在时由桌面组承载，避免重复控件）。
                            if (!widget.sections.contains(
                              MusicVisualEditorSection.desktop,
                            ))
                              _VisualSwitch(
                                palette: _editorPalette(context),
                                label: l10n.musicVisualizerLyricKaraokeFill,
                                value: _draft.lyrics.wordFillEnabled,
                                scopeLabel: l10n.musicVisualizerScopeMobile,
                                onChanged:
                                    (value) => _update(
                                      _draft.copyWith(
                                        lyrics: _draft.lyrics.copyWith(
                                          wordFillEnabled: value,
                                        ),
                                      ),
                                    ),
                              ),
                            // 原型 Lyrics 标签页的 Glow 开关：只作用于当前句发光。
                            _VisualSwitch(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricGlow,
                              value: _draft.lyrics.glowEnabled,
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        glowEnabled: value,
                                      ),
                                    ),
                                  ),
                            ),
                            _VisualSlider(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricFocusAnchor,
                              value: _draft.lyrics.focusAnchor,
                              min: 0.35,
                              max: 0.65,
                              divisions: 12,
                              valuePercent: true,
                              displayAsInteger: true,
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        focusAnchor: value,
                                      ),
                                    ),
                                  ),
                            ),
                            _VisualSwitch(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricFocusBand,
                              value: _draft.lyrics.focusBandEnabled,
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        focusBandEnabled: value,
                                      ),
                                    ),
                                  ),
                            ),
                            _buildLineSpacingSlider(
                              context,
                              l10n,
                              scopeLabel: l10n.musicVisualizerScopeAll,
                            ),
                          ],
                          // 多行歌词专属：可见行数 → 行距 → 在读行放大 →
                          // 在读行呼吸（滚动歌词的在读行不放大，靠逐字填充表达）。
                          if (!widget.lyricScrollMode) ...[
                            _VisualSlider(
                              palette: _editorPalette(context),
                              label: l10n.portalMusicVisualizerVisibleLines,
                              value: _draft.lyrics.visibleLines.toDouble(),
                              min: 1,
                              max: 9,
                              divisions: 8,
                              displayAsInteger: true,
                              valueSuffix: l10n.musicVisualizerUnitLines,
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        visibleLines: value.round(),
                                      ),
                                    ),
                                  ),
                            ),
                            _buildLineSpacingSlider(
                              context,
                              l10n,
                              scopeLabel: l10n.musicVisualizerScopeAll,
                            ),
                            // 在读行字号（px）：多行形态可大于整段字号。
                            _VisualSlider(
                              palette: _editorPalette(context),
                              label: l10n.portalMusicVisualizerCurrentFont,
                              value: _draft.lyrics.currentFontSizePx.toDouble(),
                              min: 16,
                              max: 48,
                              divisions: 32,
                              displayAsInteger: true,
                              valueSuffix: ' px',
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        currentFontSizePx: value.round(),
                                      ),
                                    ),
                                  ),
                            ),
                            _VisualSwitch(
                              palette: _editorPalette(context),
                              label: l10n.musicVisualizerLyricBreathing,
                              value: _draft.lyrics.breathingEnabled,
                              scopeLabel: l10n.musicVisualizerScopeMobile,
                              onChanged:
                                  (value) => _update(
                                    _draft.copyWith(
                                      lyrics: _draft.lyrics.copyWith(
                                        breathingEnabled: value,
                                      ),
                                    ),
                                  ),
                            ),
                          ],
                          _VisualSlider(
                            palette: _editorPalette(context),
                            label: l10n.portalMusicVisualizerInactiveOpacity,
                            value: _draft.lyrics.inactiveOpacity,
                            min: 0.25,
                            max: 1,
                            divisions: 15,
                            valuePercent: true,
                            displayAsInteger: true,
                            scopeLabel: l10n.musicVisualizerScopeAll,
                            onChanged:
                                (value) => _update(
                                  _draft.copyWith(
                                    lyrics: _draft.lyrics.copyWith(
                                      inactiveOpacity: value,
                                    ),
                                  ),
                                ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: widget.onClose,
                  child: Text(
                    MaterialLocalizations.of(context).cancelButtonLabel,
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => widget.onSave(_draft),
                  child: Text(l10n.portalMusicVisualizerSave),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child:
          disablesBlur
              ? panel
              : BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: panel,
              ),
    );
  }

  /// 歌词行距滑杆：两种形态都可用，因此按形态分别插在各自动参数块内
  ///（多行歌词要求它紧跟在"可见行数"下方）。
  Widget _buildLineSpacingSlider(
    BuildContext context,
    AppLocalizations l10n, {
    String? scopeLabel,
  }) {
    return _VisualSlider(
      palette: _editorPalette(context),
      label: l10n.musicVisualizerLyricLineSpacing,
      value: _draft.lyrics.lineSpacing,
      min: 0.75,
      max: 1.65,
      divisions: 18,
      valueSuffix: '×',
      scopeLabel: scopeLabel,
      onChanged:
          (value) => _update(
            _draft.copyWith(lyrics: _draft.lyrics.copyWith(lineSpacing: value)),
          ),
    );
  }

  void _update(PortalMusicVisualizerSettings next) {
    setState(() => _draft = next);
    widget.onChanged(next);
  }

  /// 布局下拉的展示顺序：按歌词所在侧（左→中→右）排列。
  static const List<PortalMusicLayout> _lyricLayoutOrder = <PortalMusicLayout>[
    PortalMusicLayout.right,
    PortalMusicLayout.center,
    PortalMusicLayout.left,
  ];

  /// 布局文案以歌词所在侧命名，枚举值以卡组侧命名，因此两侧布局互为镜像。
  static String _lyricLayoutLabel(
    AppLocalizations l10n,
    PortalMusicLayout layout,
  ) {
    return switch (layout) {
      PortalMusicLayout.left => l10n.musicVisualizerLayoutLyricsRight,
      PortalMusicLayout.center => l10n.musicVisualizerLayoutLyricsCenter,
      PortalMusicLayout.right => l10n.musicVisualizerLayoutLyricsLeft,
    };
  }

  /// 桌面字号滑块的当前值：用户未显式设定前，显示当前布局的样例基准字号，
  /// 避免滑块从 1.0 之类的倍率起步、与渲染观感对不上。
  double _desktopActiveFontPx() {
    final base = musicLyricBaseFontSizes(_draft.lyrics.layout).$1;
    return (_draft.lyrics.activeFontSizePx ?? base).toDouble();
  }

  double _desktopInactiveFontPx() {
    final base = musicLyricBaseFontSizes(_draft.lyrics.layout).$2;
    return (_draft.lyrics.inactiveFontSizePx ?? base).toDouble();
  }

  void _resetToDefault() {
    _update(PortalMusicVisualizerSettings.defaults);
  }
}

/// 原型 `.np-prev` 移动端外观实时预览卡：即时反馈背景模式、暗度与歌词对比效果。
class _MobileBackdropLivePreview extends StatelessWidget {
  const _MobileBackdropLivePreview({
    required this.style,
    required this.darkness,
    required this.previewLine,
    required this.secondaryLine,
  });

  final PortalMobileBackdropStyle style;
  final double darkness;
  final String previewLine;
  final String secondaryLine;

  @override
  Widget build(BuildContext context) {
    final dark = MobileEnvPalette.dark;
    final gradientColors = switch (style) {
      PortalMobileBackdropStyle.ambient => [
        dark.accent.withValues(alpha: 0.28),
        dark.stageSolid,
      ],
      PortalMobileBackdropStyle.gradient => [
        dark.accentInk.withValues(alpha: 0.32),
        dark.sheetSolid,
        dark.stageSolid,
      ],
      PortalMobileBackdropStyle.blurCover => [
        dark.accent.withValues(alpha: 0.22),
        dark.sheetSolid,
      ],
      PortalMobileBackdropStyle.library => [
        dark.accent.withValues(alpha: 0.16),
        dark.sheetSolid,
        dark.stageSolid,
      ],
      PortalMobileBackdropStyle.plain => [dark.stageSolid, dark.stageSolid],
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 104,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradientColors,
                ),
              ),
            ),
            ColoredBox(
              color: Colors.black.withValues(
                alpha: (darkness * 0.75).clamp(0.08, 0.72),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    previewLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      // polarity-stable
                      color: Colors.white,
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: AppTypography.titleLarge,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    secondaryLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      // polarity-stable
                      color: Colors.white.withValues(alpha: 0.48),
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: AppTypography.titleSmall,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisualEditorSection extends StatelessWidget {
  const _VisualEditorSection({
    required this.palette,
    required this.title,
    required this.children,
  });

  final MusicImmersivePalette palette;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              title,
              style: TextStyle(
                color: palette.text.withValues(alpha: 0.82),
                fontSize: AppTypography.bodyLarge,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Material(
            color: Colors.white.withValues(alpha: 0.045),
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}

class _VisualSwitch extends StatelessWidget {
  const _VisualSwitch({
    required this.palette,
    required this.label,
    required this.value,
    required this.onChanged,
    this.scopeLabel,
  });

  final MusicImmersivePalette palette;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// 生效范围徽标文案（桌面/移动端/通用），为空时不渲染徽标。
  final String? scopeLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      enabled: true,
      // 测试与调用方定位开关行的稳定锚点。
      key: ValueKey<String>('visual-switch-$label'),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(color: palette.text),
                        ),
                      ),
                      if (scopeLabel != null)
                        MusicVisualScopeBadge(
                          palette: palette,
                          label: scopeLabel!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // 与全局开关同一套胶囊几何；颜色取面板 glass 色板，
                // 让开关在强制深色窗口里仍读作同一族控件。
                AppSwitchTrack(
                  value: value,
                  trackOn: palette.accent.withValues(alpha: 0.82),
                  trackOff: Colors.white.withValues(alpha: 0.10),
                  thumbOn: palette.text,
                  thumbOff: palette.muted,
                  borderColor:
                      value
                          ? palette.accent
                          : palette.muted.withValues(alpha: 0.32),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 下拉控件之间的统一间距：与滑杆的纵向留白对齐。
class _VisualControlGap extends StatelessWidget {
  const _VisualControlGap({required this.child, this.scopeLabel});

  final Widget child;

  /// 生效范围徽标文案：渲染在控件上缘右侧，与下拉自带的标签同行对齐。
  final String? scopeLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (scopeLabel != null)
            Align(
              alignment: Alignment.centerRight,
              child: MusicVisualScopeBadge(
                palette: MusicImmersivePalette.fromColorScheme(
                  Theme.of(context).colorScheme,
                ),
                label: scopeLabel!,
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _VisualSlider extends StatelessWidget {
  const _VisualSlider({
    required this.palette,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.displayAsInteger = false,
    this.valueSuffix = '',
    this.valuePercent = false,
    this.scopeLabel,
  });

  final MusicImmersivePalette palette;
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final bool displayAsInteger;

  /// 数值单位后缀（如 ` px`、`×`、`%`）。
  final String valueSuffix;

  /// 按百分比显示（0–1 的设置值 × 100）。
  final bool valuePercent;
  final ValueChanged<double> onChanged;

  /// 生效范围徽标文案（桌面/移动端/通用），为空时不渲染徽标。
  final String? scopeLabel;

  @override
  Widget build(BuildContext context) {
    final scaled = valuePercent ? value * 100 : value;
    final number =
        displayAsInteger
            ? scaled.round().toString()
            : scaled.toStringAsFixed(2);
    // 百分比自带 % 单位，调用方无需重复传后缀。
    final suffix = valuePercent ? '%$valueSuffix' : valueSuffix;
    final display = '$number$suffix';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: TextStyle(color: palette.text)),
              ),
              if (scopeLabel != null) ...[
                const SizedBox(width: 6),
                MusicVisualScopeBadge(palette: palette, label: scopeLabel!),
              ],
              Text(
                display,
                style: TextStyle(
                  color: palette.text.withValues(alpha: 0.86),
                  fontSize: AppTypography.bodySmall,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          AppSlider(
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            semanticLabel: label,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
