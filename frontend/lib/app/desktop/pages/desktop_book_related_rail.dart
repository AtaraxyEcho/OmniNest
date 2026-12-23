import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 相关书架（样例 `More on your shelf`）：同内容类型的另外 5 本。
class DesktopBookRelatedRail extends ConsumerWidget {
  const DesktopBookRelatedRail({required this.item, super.key});

  final ReaderItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final dashboard = ref.watch(readerDashboardProvider);
    final items =
        dashboard.asData?.value.recentItems
            .where(
              (entry) =>
                  entry.id != item.id && entry.contentKind == item.contentKind,
            )
            .take(5)
            .toList() ??
        const <ReaderItem>[];
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.desktopBookRelated,
          style: DesktopType.sectionTitle(
            tone.text,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 14),
        DesktopHorizontalDragScope(
          child: SizedBox(
            height: 230,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder:
                  (context, index) => _RelatedCard(
                    item: items[index],
                    onTap:
                        () => desktopPush(
                          context,
                          DesktopRoutes.bookDetail(items[index].id),
                        ),
                  ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RelatedCard extends StatelessWidget {
  const _RelatedCard({required this.item, required this.onTap});

  final ReaderItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    return SizedBox(
      width: 132,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.pane),
                    curve: DesktopMotion.spring,
                    transformAlignment: Alignment.bottomCenter,
                    transform:
                        hovered
                            ? (Matrix4.identity()
                              ..translateByDouble(0.0, -8.0, 0.0, 1.0)
                              ..rotateZ(-0.018))
                            : Matrix4.identity(),
                    child: SizedBox(
                      width: 132,
                      height: 188,
                      child: DesktopReaderBookCover(
                        itemId: item.id,
                        title: item.title,
                        author: item.authorName ?? '',
                        coverUrl: item.coverUrl,
                        isComic: item.isDisplayedAsComic,
                        readerType: item.readerType,
                        volumeNumber: item.volumeNumber,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.dense(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  Text(
                    item.authorName ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.nano(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
