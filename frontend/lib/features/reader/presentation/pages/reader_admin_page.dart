import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_import_queue_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_import_section.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_import_queue_cards.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_metadata_section.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_opds_and_duplicates_section.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';

/// 内容管理页（仅管理员）：导入、待导入文件、元数据管理与历史。
///
/// 页面骨架对非管理员渲染无权访问兜底视图，页签同样仅对管理员可见。
class ReaderAdminPage extends ConsumerWidget {
  const ReaderAdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final stateAsync = ref.watch(readerCenterControllerProvider);
    final importJobs = ref.watch(readerImportQueueProvider);
    final items = stateAsync.asData?.value.items ?? const <ReaderItem>[];
    final inProgressCount =
        items.where((item) {
          final percent = normalizeReaderProgressPercent(item.progressPercent);
          return percent > 0 && percent < 100;
        }).length;
    return ReaderPageScaffold(
      target: ReaderPageTarget.admin,
      hostedSurface: true,
      enablePopGuard: false,
      childOwnScroll: true,
      // 托管态已拆为独立二级页，仅留一层模块头，无壳层顶/底栏叠加。
      header:
          hosted
              ? MobileModuleHeader(
                title: l10n.readerAdminModuleTitle,
                subtitle: l10n.readerAdminModuleSubtitle,
                onBack:
                    () => exitDetailRoute(context, fallbackRoute: '/reader'),
              )
              : null,
      headerPadding: EdgeInsets.zero,
      onRefresh: () async {
        await ref.read(readerCenterControllerProvider.notifier).refresh();
      },
      child: InfiniteScrollTrigger(
        enabled:
            (stateAsync.asData?.value.itemsHasMore ?? false) &&
            !(stateAsync.asData?.value.itemsLoadingMore ?? false),
        onLoadMore:
            () =>
                ref
                    .read(readerCenterControllerProvider.notifier)
                    .loadMoreItems(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: ReaderPageScaffold.contentPaddingOf(context),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 768),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _AdminSectionHeader(labelKey: 'readerImports'),
                  const SizedBox(height: 16),
                  const ImportFromDeviceButton(),
                  if (importJobs.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    for (final job in importJobs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ImportJobRow(job: job),
                      ),
                  ],
                  const _AdminDivider(),
                  // ImportSection 自带「待导入文件」标题，此处不再重复
                  ImportSection(
                    onImported:
                        () =>
                            ref
                                .read(readerCenterControllerProvider.notifier)
                                .refresh(),
                  ),
                  const _AdminDivider(),
                  // MetadataSection 自带「元数据管理」标题与搜索，此处不再重复
                  MetadataSection(items: items),
                  const _AdminDivider(),
                  const ReaderOpdsTokensSection(),
                  const _AdminDivider(),
                  const ReaderDuplicatesSection(),
                  const _AdminDivider(),
                  _AdminSectionHeader(
                    labelKey: 'readerHistory',
                    count: inProgressCount,
                  ),
                  const SizedBox(height: 16),
                  const _RecentReading(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 区块间 1px 分隔线。
class _AdminDivider extends StatelessWidget {
  const _AdminDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Container(
        height: 1,
        color:
            MobileShellScope.isHosted(context)
                ? context.env.line13
                : context.readerColors.outlineVariant.withValues(alpha: 0.6),
      ),
    );
  }
}

/// 小节标签：大写等宽小字（样例 SectionHeader 模式）。
class _AdminSectionHeader extends StatelessWidget {
  const _AdminSectionHeader({required this.labelKey, this.count});

  final String labelKey;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final muted =
        hosted ? context.env.inkMuted : context.readerColors.onSurfaceVariant;
    final label = switch (labelKey) {
      'readerImports' => AppLocalizations.of(context).readerImports,
      'readerPendingImport' => AppLocalizations.of(context).readerPendingImport,
      'readerMetadataManagement' =>
        AppLocalizations.of(context).readerMetadataManagement,
      _ => AppLocalizations.of(context).readerHistory,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: muted,
            fontSize: 10,
            height: 1.2,
            letterSpacing: 2.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (count != null) ...[
          const SizedBox(width: 12),
          Text(
            '$count',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              height: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

/// 管理页"最近阅读"区：展示进行中条目（从条目列表本地过滤），点击进详情。
class _RecentReading extends ConsumerWidget {
  const _RecentReading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosted = MobileShellScope.isHosted(context);
    final rc = context.readerColors;
    final ink = hosted ? context.env.ink : rc.onSurface;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    final track = hosted ? context.env.line13 : rc.outlineVariant;
    final fill = hosted ? context.env.accentInk : rc.reading;
    final hover = hosted ? context.env.line07 : rc.surfaceContainerHigh;
    final items =
        ref.watch(readerCenterControllerProvider).asData?.value.items.where((
          item,
        ) {
          final percent = normalizeReaderProgressPercent(item.progressPercent);
          return percent > 0 && percent < 100;
        }).toList() ??
        const <ReaderItem>[];
    if (items.isEmpty) {
      return Text(
        AppLocalizations.of(context).adminHistoryEmpty,
        style: TextStyle(color: muted, fontSize: AppTypography.bodySmall),
      );
    }
    return Column(
      children: [
        for (final item in items) ...[
          () {
            final percent = normalizeReaderProgressPercent(
              item.progressPercent,
            );
            return InkWell(
              onTap: () => context.push('/reader/items/${item.id}'),
              hoverColor: hover,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: AppTypography.bodyMedium,
                              height: 1.3,
                              fontFamily: kReaderSerifFamily,
                            ),
                          ),
                          if (item.authorName?.isNotEmpty == true) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.authorName!,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.labelSmall,
                                height: 1.2,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Container(
                            height: 1,
                            color: track,
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: (percent / 100.0).clamp(0.0, 1.0),
                              child: Container(height: 1, color: fill),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${percent.round()}%',
                      style: TextStyle(
                        color: muted,
                        fontSize: AppTypography.bodySmall,
                        height: 1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }(),
        ],
      ],
    );
  }
}
