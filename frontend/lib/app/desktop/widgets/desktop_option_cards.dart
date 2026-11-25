import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';

/// 视觉单选卡片条目（标题 + 说明）。
class DesktopOptionCardItem<T> {
  const DesktopOptionCardItem({
    required this.value,
    required this.title,
    required this.hint,
  });

  final T value;
  final String title;
  final String hint;
}

/// 视觉单选卡片组（对齐 UI Design `opt-cards`）：用于替代空间受限的紧凑下拉框，
/// 统一复用实底底板加低透强调 tint，避免列表或弹窗内出现透明穿透杂影。
class DesktopOptionCardList<T> extends StatelessWidget {
  const DesktopOptionCardList({
    required this.items,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final List<DesktopOptionCardItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _DesktopOptionCardTile(
            title: items[i].title,
            hint: items[i].hint,
            selected: value == items[i].value,
            enabled: enabled,
            skin: skin,
            onTap: () => onChanged(items[i].value),
          ),
        ],
      ],
    );
  }
}

class _DesktopOptionCardTile extends StatelessWidget {
  const _DesktopOptionCardTile({
    required this.title,
    required this.hint,
    required this.selected,
    required this.enabled,
    required this.skin,
    required this.onTap,
  });

  final String title;
  final String hint;
  final bool selected;
  final bool enabled;
  final DesktopSkin skin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final baseBg = Color.alphaBlend(
      selected ? skin.accent.withValues(alpha: 0.10) : Colors.transparent,
      skin.panel,
    );
    return DesktopHover(
      enabled: enabled,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? onTap : null,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  hovered && !selected ? skin.raise2 : Colors.transparent,
                  baseBg,
                ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color:
                      selected
                          ? skin.accent.withValues(alpha: 0.65)
                          : hovered
                          ? skin.line2
                          : skin.line,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? skin.accent : skin.text3,
                        width: selected ? 4.5 : 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: DesktopType.denseStrong(
                            selected ? skin.text : skin.text2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(hint, style: DesktopType.caption(skin.text3)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
