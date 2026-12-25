part of 'desktop_surfaces.dart';

/// 样例 `.empty`（`polish.css:235-240`）：圆形光晕章 + 标题/说明分层 + soft 按钮动作 + 450ms 入场。
class DesktopEmpty extends StatelessWidget {
  const DesktopEmpty({
    required this.message,
    this.icon = DesktopIcons.info,
    this.description,
    this.actionLabel,
    this.onAction,
    this.large = false,
    this.small = false,
    this.darkStage = false,
    super.key,
  });

  final String message;
  final IconData icon;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 整页级空态（样例 `.empty.big`：`padding 90px 20px`）。
  final bool large;

  /// 面板内嵌空态（样例 `.empty-sm`：`padding 24px 16px`，图标 18 + 11）。
  final bool small;

  /// 沉浸暗舞台（如 Now Playing 歌词/队列空态）保持亮字高对比。
  final bool darkStage;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = darkStage ? null : DesktopCanvasTextTone.of(context);
    final accent = darkStage ? skin.brightAccent : tone!.accent;
    final compact = small && !large;
    final titleColor = darkStage ? skin.onStage : tone!.text;
    final bodyColor = darkStage ? skin.onStageWash(0.62) : tone!.text3;
    final shadows = tone?.textShadows;
    final padding =
        large
            ? const EdgeInsets.symmetric(vertical: 90, horizontal: 20)
            : compact
            ? const EdgeInsets.symmetric(vertical: 24, horizontal: 16)
            : const EdgeInsets.symmetric(vertical: 44, horizontal: 24);
    final iconSize = compact ? 18.0 : 24.0;
    final iconPadding = compact ? 11.0 : 16.0;
    return DesktopRise(
      duration: DesktopMotion.modal,
      child: Semantics(
        container: true,
        liveRegion: true,
        label: message,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: compact ? 6 : 10),
                child: Container(
                  padding: EdgeInsets.all(iconPadding),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.4, -0.5),
                      radius: 1.03,
                      colors: [
                        accent.withValues(alpha: 0.22),
                        accent.withValues(alpha: 0.08),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.06),
                        blurRadius: 0,
                        spreadRadius: 7,
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.22)),
                  ),
                  child: Icon(icon, size: iconSize, color: accent),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: DesktopType.medium(
                    titleColor,
                  ).copyWith(fontWeight: FontWeight.w600, shadows: shadows),
                ),
              ),
              if (description != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      description!,
                      textAlign: TextAlign.center,
                      style: DesktopType.dense(
                        bodyColor,
                      ).copyWith(height: 1.55, shadows: shadows),
                    ),
                  ),
                ),
              if (actionLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: DesktopButton(
                    label: actionLabel!,
                    variant:
                        darkStage
                            ? DesktopButtonVariant.glass
                            : DesktopButtonVariant.soft,
                    onPressed: onAction,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
