part of 'music_mobile_now_playing.dart';

class _MobileCoverBackdrop extends StatelessWidget {
  const _MobileCoverBackdrop({
    required this.hue,
    required this.coverUrl,
    required this.title,
    required this.style,
    this.preset,
    this.selectedBackdrop,
    required this.blur,
    required this.darkness,
    required this.settings,
  });

  final int? hue;
  final String? coverUrl;
  final String? title;
  final PortalMobileBackdropStyle style;
  final String? preset;
  final AppBackdropAsset? selectedBackdrop;
  final double blur;
  final double darkness;
  final PortalMusicVisualizerSettings settings;

  @override
  Widget build(BuildContext context) {
    final hueColor = trackHueColor(hue, context.env.accent);
    final baseStage = MobileEnvPalette.dark.stageSolid;
    final presetColors = kMusicBackdropPresetColors[preset];
    final hasCover = coverUrl != null && coverUrl!.trim().isNotEmpty;
    // 原型只有 aurora 与 cover 两种背景沿用 `.player-backdrop` 基座的
    // `blur(8px) saturate(.7) + scale(1.08)`；gradient / library / off 的 base
    // 用 inline `filter: none` 覆盖，inline 优先于 `.np-blur` 规则，因此永不模糊。
    final keepsBackdropBase =
        style == PortalMobileBackdropStyle.ambient ||
        style == PortalMobileBackdropStyle.blurCover;
    // 对齐原型 NowPlaying.tsx:61, 86 + nowplaying.css:11：全屏支持完整 0–40px 模糊（不锁死 12px），
    // 且壁纸库背景同样响应用户模糊滑块。
    final userBlur = blur.clamp(0.0, 40.0).toDouble();
    final baseSigma = keepsBackdropBase && userBlur <= 0 ? 8.0 : userBlur;
    final baseSaturate = keepsBackdropBase && userBlur <= 0;

    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 必须先铺满 100% 不透明基底，阻断非不透明模态路由下的底部首页透底。
          ColoredBox(color: baseStage),
          if (style == PortalMobileBackdropStyle.blurCover && hasCover)
            _BackdropBaseLayer(
              sigma: baseSigma,
              saturate: baseSaturate,
              child: MusicDeckArtwork(
                title: title ?? '',
                imageUrl: coverUrl,
                borderRadius: 0,
              ),
            )
          else if (style == PortalMobileBackdropStyle.blurCover)
            const SizedBox.expand()
          else if (style == PortalMobileBackdropStyle.library &&
              selectedBackdrop != null)
            _BackdropBaseLayer(
              sigma: userBlur,
              saturate: false,
              child: BackdropTilePreview(
                backdrop: selectedBackdrop!,
                maxDecodeWidth: 1920,
              ),
            )
          else if (style == PortalMobileBackdropStyle.library)
            const SizedBox.expand()
          else if (style == PortalMobileBackdropStyle.plain)
            const SizedBox.expand()
          else if (style == PortalMobileBackdropStyle.ambient)
            // 原型默认背景：基座风景底图（8px 模糊 + 饱和度 .7 + scale 1.08），
            // 其上再叠 aurora 光晕。风景图用项目内资源，不引外网。
            _BackdropBaseLayer(
              sigma: baseSigma,
              saturate: baseSaturate,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/quiet-landscape.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.expand(),
                  ),
                  // 原型基座 background 的首层：linear-gradient(shade .2 → .9)，
                  // 播放页恒为深色 shade（9,13,12），浅色主题下也不变。
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.fromRGBO(9, 13, 12, 0.2),
                          Color.fromRGBO(9, 13, 12, 0.9),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Positioned.fill(
              child: Builder(
                builder: (context) {
                  final customGradient =
                      style == PortalMobileBackdropStyle.gradient &&
                      !settings.mobileGradientFollowCover;
                  final rad =
                      (settings.mobileGradientAngle - 90.0) * math.pi / 180.0;
                  final dx = math.cos(rad);
                  final dy = math.sin(rad);
                  final begin =
                      style == PortalMobileBackdropStyle.gradient
                          ? Alignment(-dx, -dy)
                          : Alignment.topCenter;
                  final end =
                      style == PortalMobileBackdropStyle.gradient
                          ? Alignment(dx, dy)
                          : Alignment.bottomCenter;
                  final followCoverGradient =
                      style == PortalMobileBackdropStyle.gradient &&
                      settings.mobileGradientFollowCover;
                  final colors =
                      customGradient
                          ? [
                            Color(settings.mobileGradientTopColor),
                            Color(settings.mobileGradientBottomColor),
                          ]
                          : (!followCoverGradient && presetColors != null)
                          ? [Color(presetColors.$1), Color(presetColors.$2)]
                          : [
                            Color.alphaBlend(
                              hueColor.withValues(
                                alpha:
                                    style == PortalMobileBackdropStyle.gradient
                                        ? 0.42
                                        : 0.22,
                              ),
                              baseStage,
                            ),
                            Color.alphaBlend(
                              hueColor.withValues(
                                alpha:
                                    style == PortalMobileBackdropStyle.gradient
                                        ? 0.14
                                        : 0.04,
                              ),
                              baseStage,
                            ),
                          ];
                  return AnimatedContainer(
                    duration: MotionToken.reduced(context, MotionToken.normal),
                    curve: MotionToken.curve,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: begin,
                        end: end,
                        colors: colors,
                        stops: const [0.15, 1],
                      ),
                    ),
                  );
                },
              ),
            ),
          // 原型 cover 背景：封面之上压 rgba(0,0,0,.25) → rgba(0,0,0,.75) 渐变罩。
          if (style == PortalMobileBackdropStyle.blurCover && hasCover)
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        MusicChromeColors.coverScrimStart,
                        MusicChromeColors.coverScrimEnd,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (darkness > 0)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(
                  alpha: darkness.clamp(0.0, 0.85),
                ),
              ),
            ),
          // 原型 .player-overlay::before：顶部与底部双向暗晕。
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(0, 0, 0, 0.28),
                      Colors.transparent,
                      Colors.transparent,
                      Color.fromRGBO(0, 0, 0, 0.50),
                      Color.fromRGBO(0, 0, 0, 0.66),
                    ],
                    stops: [0, 0.22, 0.40, 0.78, 1],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 原型 `.player-backdrop` 基座的饱和度 0.7 矩阵（CSS `saturate(.7)`）。
const List<double> _kBackdropDesaturate = <double>[
  0.76378, 0.21456, 0.02166, 0, 0, //
  0.06378, 0.91456, 0.02166, 0, 0, //
  0.06378, 0.21456, 0.72166, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// 原型 `.player-backdrop` 基座：四周外扩 35px、放大 1.08、模糊并按需去饱和。
///
/// `inset: -35px` 为模糊边缘留余量，`scale(1.08)` 抵消模糊造成的边缘变暗；
/// 默认滤镜是 `blur(8px) saturate(.7)`，用户开启模糊时整条 filter 被替换为单一
/// blur（`saturate` 一并丢失），故 [saturate] 随 [sigma] 来源变化。
class _BackdropBaseLayer extends StatelessWidget {
  const _BackdropBaseLayer({
    required this.sigma,
    required this.saturate,
    required this.child,
  });

  final double sigma;
  final bool saturate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final disablesBlur = LowPerfScope.disablesBlur(context);
    final scaled = Transform.scale(scale: 1.08, child: child);
    // CSS `filter: blur(8px) saturate(.7)` 是同一条滤镜链；低性能或实底降级时关闭模糊以保帧率。
    final Widget toned =
        saturate && !disablesBlur
            ? ColorFiltered(
              colorFilter: const ColorFilter.matrix(_kBackdropDesaturate),
              child: scaled,
            )
            : scaled;
    final Widget layered =
        sigma > 0 && !disablesBlur
            ? ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: toned,
            )
            : toned;
    return Positioned(
      left: -35,
      top: -35,
      right: -35,
      bottom: -35,
      child: RepaintBoundary(child: layered),
    );
  }
}

/// 装饰性极光漂移开关；交互测试重写为 false 以便 pumpAndSettle 收敛。
final musicAuroraDriftEnabledProvider = Provider<bool>((ref) => true);

/// 播放页 aurora 光晕（原型 player-aurora 的双径向紫青光，45px 模糊，缓慢漂移）。
class _MobileAuroraLayer extends ConsumerStatefulWidget {
  const _MobileAuroraLayer({required this.intensity});

  final double intensity;

  @override
  ConsumerState<_MobileAuroraLayer> createState() => _MobileAuroraLayerState();
}

class _MobileAuroraLayerState extends ConsumerState<_MobileAuroraLayer>
    with SingleTickerProviderStateMixin {
  AnimationController? _drift;

  @override
  void initState() {
    super.initState();
    if (ref.read(musicAuroraDriftEnabledProvider)) {
      _drift = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 18),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final drift = _drift;
    if (drift == null) return;
    final shouldPause =
        LowPerfScope.isLowPerf(context) || MotionToken.prefersReduced(context);
    if (shouldPause) {
      if (drift.isAnimating) drift.stop();
    } else if (!drift.isAnimating) {
      drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _drift?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vp = MediaQuery.sizeOf(context);
    final auroraHeight = math.max(420.0, vp.height * 0.72);
    return Positioned(
      left: -vp.width * 0.2,
      right: -vp.width * 0.2,
      bottom: -vp.height * 0.22,
      height: auroraHeight,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _drift ?? const AlwaysStoppedAnimation<double>(0),
            builder: (context, child) {
              final phase = (_drift?.value ?? 0) * math.pi * 2;
              final drift =
                  MotionToken.prefersReduced(context)
                      ? Offset.zero
                      : Offset(math.sin(phase) * 12, math.cos(phase) * 8);
              return Transform.translate(offset: drift, child: child);
            },
            // RepaintBoundary 置于平移子层内部，使 45σ 模糊只光栅化一次、漂移时纯平移合成。
            child: RepaintBoundary(
              child: Opacity(
                opacity: widget.intensity.clamp(0.0, 1.0),
                alwaysIncludeSemantics: true,
                child: SizedBox(
                  height: auroraHeight,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 45, sigmaY: 45),
                    child: Stack(
                      children: [
                        Positioned(
                          left: -80,
                          right: 80,
                          top: 60,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment.center,
                                radius: 0.55,
                                colors: [
                                  MusicAmbienceColors.rose,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 80,
                          right: -80,
                          top: 100,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment.center,
                                radius: 0.5,
                                colors: [
                                  MusicAmbienceColors.teal,
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 播放页 `⋯` 面板的 2×3 玻璃动作瓷砖（对齐原型 Now Playing 动作网格）。
/// 原型 `.np-acts > button`：左对齐卡面 —— 40×40 图标舱 + 13/600 标题 +
/// 11px 副标题；r18、`tint 6%` 底、`tint 8%` 细描边、min-height 108。
class _NowPlayingGridTile extends StatelessWidget {
  const _NowPlayingGridTile({
    required this.vector,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final OmniIconsData vector;
  final String label;

  /// 副标题：说明这一项会打开什么，避免只有一件事的抽屉全靠猜。
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: env.line09),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 108),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: env.ink.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: OmniIcon(icon: vector, size: 18, color: env.accentInk),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.ink,
                    // ignore: font_size_whitelist
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
