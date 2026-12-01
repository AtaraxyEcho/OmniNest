import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 动作排：主按钮（继续/开始阅读）+ 两个 50px 方钮 + 次级操作（从头阅读 / 标为已读未读）。
class BookDetailActionsBar extends StatelessWidget {
  const BookDetailActionsBar({
    required this.hasProgress,
    required this.isCompleted,
    required this.busy,
    required this.readStatusBusy,
    required this.bookshelfAdded,
    required this.onRead,
    required this.onStartFromBeginning,
    required this.onToggleReadStatus,
    required this.onToggleBookshelf,
    required this.onMetadata,
    this.hasProgressOverride,
    super.key,
  });

  final bool? hasProgressOverride;
  final bool hasProgress;
  final bool isCompleted;
  final bool busy;
  final bool readStatusBusy;
  final bool bookshelfAdded;

  /// 清单未就绪（仍在解析或解析失败）时为 null：按钮转灰，不给按下去没反应的入口。
  final VoidCallback? onRead;
  final VoidCallback? onStartFromBeginning;
  final VoidCallback onToggleReadStatus;
  final VoidCallback onToggleBookshelf;
  final VoidCallback onMetadata;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final readingStarted = hasProgressOverride ?? hasProgress;
    final startFromBeginningLabel = isZh ? '从头阅读' : 'Read from start';
    final readToggleLabel =
        isCompleted ? l10n.desktopBookMarkUnread : l10n.desktopBookMarkRead;

    return Container(
      padding: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.env.line13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: MobilePressable(
                  semanticLabel:
                      readingStarted
                          ? l10n.bookDetailContinue
                          : l10n.bookDetailStart,
                  onTap: onRead,
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: context.env.accent,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: context.env.accent.withValues(alpha: 0.32),
                          blurRadius: 14,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.book,
                          size: 18,
                          color: context.env.onAccent,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            readingStarted
                                ? l10n.bookDetailContinue
                                : l10n.bookDetailStart,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.env.onAccent,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SquareAction(
                icon: OmniIcons.heart,
                tooltip: l10n.readerNavBookshelf,
                active: bookshelfAdded,
                busy: busy,
                onTap: onToggleBookshelf,
              ),
              const SizedBox(width: 8),
              _SquareAction(
                icon: OmniIcons.settings,
                tooltip: l10n.bookDetailMetadata,
                onTap: onMetadata,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (readingStarted && onStartFromBeginning != null) ...[
                Expanded(
                  child: _SecondaryActionChip(
                    icon: Icons.replay_rounded,
                    label: startFromBeginningLabel,
                    onTap: onStartFromBeginning,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: _SecondaryActionChip(
                  icon:
                      isCompleted
                          ? Icons.undo_rounded
                          : Icons.check_circle_outline_rounded,
                  label: readToggleLabel,
                  busy: readStatusBusy,
                  onTap: readStatusBusy ? null : onToggleReadStatus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SecondaryActionChip extends StatelessWidget {
  const _SecondaryActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: context.env.line07,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.env.line09),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icon, size: 16, color: context.env.ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.busy = false,
  });

  final OmniIconsData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        onTap: busy ? null : onTap,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: context.env.line07,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.env.line09),
          ),
          child: Center(
            child:
                busy
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : OmniIcon(
                      icon: icon,
                      size: 19,
                      color: active ? context.env.accentInk : context.env.ink,
                    ),
          ),
        ),
      ),
    );
  }
}
