import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/application/file_node_providers.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/domain/reader_status_constants.dart';

/// 「管理书籍」面板（原型 `BookManageSheet`）：编辑详情 / 重新解析 / 文件信息。
///
/// 原型把详情页的管理动作收进这一片浮层，顶栏只留返回与编辑；
/// 文件信息子面板读真实文件节点，来源路径不写死。
class ReaderBookManageSheet extends ConsumerStatefulWidget {
  const ReaderBookManageSheet({
    required this.item,
    required this.pageCount,
    required this.canEdit,
    required this.canReparse,
    required this.onEditMetadata,
    required this.onReparse,
    this.onExtractLocalMetadata,
    this.onMatchMetadata,
    super.key,
  });

  final ReaderItem item;
  final int? pageCount;
  final bool canEdit;
  final bool canReparse;
  final VoidCallback onEditMetadata;
  final VoidCallback onReparse;
  final VoidCallback? onExtractLocalMetadata;
  final VoidCallback? onMatchMetadata;

  @override
  ConsumerState<ReaderBookManageSheet> createState() =>
      _ReaderBookManageSheetState();
}

class _ReaderBookManageSheetState extends ConsumerState<ReaderBookManageSheet> {
  bool _showFiles = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isTablet ? 560 : 520),
        child: MobileModalGlassShell(
          child: SafeArea(
            top: false,
            bottom: !isTablet,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(topMargin: 0, bottomMargin: 12),
                  if (_showFiles)
                    _ManageHead(
                      eyebrow: item.title,
                      title: l10n.readerDetailFilesTitle,
                      onBack: () => setState(() => _showFiles = false),
                    )
                  else
                    _ManageHead(
                      eyebrow: item.title,
                      title: l10n.readerDetailManageBook,
                    ),
                  if (_showFiles)
                    _FilesInfo(item: item, pageCount: widget.pageCount)
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: context.env.surfaceTint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.env.line09),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.canEdit) ...[
                            MobileFeatureListRow(
                              icon: OmniIcons.edit,
                              title: l10n.desktopBookEditMetadata,
                              detail: l10n.readerDetailManageEditState,
                              showChevron: true,
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onEditMetadata();
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 56,
                              color: context.env.line09,
                            ),
                            if (widget.onExtractLocalMetadata != null) ...[
                              MobileFeatureListRow(
                                icon: OmniIcons.refresh,
                                title: l10n.readerExtractLocalMetadata,
                                detail:
                                    l10n.readerDetailManageExtractLocalState,
                                showChevron: true,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  widget.onExtractLocalMetadata!();
                                },
                              ),
                              Divider(
                                height: 1,
                                indent: 56,
                                color: context.env.line09,
                              ),
                            ],
                            if (widget.onMatchMetadata != null) ...[
                              MobileFeatureListRow(
                                icon: OmniIcons.sparkle,
                                title: l10n.readerMatchMetadata,
                                detail: l10n.readerDetailManageMatchState,
                                showChevron: true,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  widget.onMatchMetadata!();
                                },
                              ),
                              Divider(
                                height: 1,
                                indent: 56,
                                color: context.env.line09,
                              ),
                            ],
                          ],
                          if (widget.canReparse) ...[
                            MobileFeatureListRow(
                              icon: OmniIcons.refresh,
                              title: l10n.desktopBookReparse,
                              detail: l10n.readerDetailManageReparseState,
                              showChevron: true,
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onReparse();
                              },
                            ),
                            Divider(
                              height: 1,
                              indent: 56,
                              color: context.env.line09,
                            ),
                          ],
                          MobileFeatureListRow(
                            icon: OmniIcons.folder,
                            title: l10n.readerDetailFilesTitle,
                            detail: l10n.readerDetailManageFilesState(
                              _formatLabel(l10n, item),
                              widget.pageCount ?? 0,
                            ),
                            showChevron: true,
                            onTap: () => setState(() => _showFiles = true),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _formatLabel(AppLocalizations l10n, ReaderItem item) {
    if (item.isComic) {
      return l10n.readerDetailComicArchiveFormat;
    }
    return item.itemType.toUpperCase();
  }
}

class _ManageHead extends StatelessWidget {
  const _ManageHead({required this.eyebrow, required this.title, this.onBack});

  final String eyebrow;
  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          if (onBack != null) ...[
            MobilePressable(
              semanticLabel:
                  MaterialLocalizations.of(context).backButtonTooltip,
              onTap: onBack,
              child: const SizedBox.square(
                dimension: 44,
                child: Center(
                  child: OmniIcon(icon: OmniIcons.chevronLeft, size: 18),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.accentInk,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.ink,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MobileGlassIconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            vector: OmniIcons.close,
            iconSize: 18,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// 文件信息（原型 `dl.mx-facts.mx-spec` 的单列形态）：格式 / 页数 / 来源 / 解析状态。
class _FilesInfo extends ConsumerWidget {
  const _FilesInfo({required this.item, required this.pageCount});

  final ReaderItem item;
  final int? pageCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final fileNodeId = item.fileNodeId;
    final node =
        fileNodeId == null || fileNodeId.isEmpty
            ? null
            : ref.watch(fileNodeByIdProvider(fileNodeId)).asData?.value;
    final source = node?.normalizedPath ?? node?.name ?? '—';
    final parsing = switch (item.importStatus) {
      ReaderImportStatus.ready => l10n.readerDetailParsingReadable,
      ReaderImportStatus.parsing => l10n.readerComicImportParsing,
      ReaderImportStatus.pending => l10n.readerComicImportPending,
      ReaderImportStatus.partialFailed => l10n.readerComicImportPartialFailed,
      ReaderImportStatus.failed => l10n.readerComicImportFailed,
      _ => '—',
    };
    final facts = <(String, String)>[
      (
        l10n.desktopBookFormat,
        item.isComic
            ? l10n.readerDetailComicArchiveFormat
            : item.itemType.toUpperCase(),
      ),
      (
        l10n.readerDetailFilePages,
        pageCount == null || pageCount! <= 0
            ? '—'
            : l10n.readerPageCount(pageCount!),
      ),
      (l10n.readerDetailFileSource, source),
      (l10n.desktopBookParsing, parsing),
    ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: env.line07,
        child: Column(
          children: [
            for (var index = 0; index < facts.length; index++)
              Container(
                width: double.infinity,
                color: env.surfaceTint,
                margin: EdgeInsets.only(top: index == 0 ? 0 : 1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        facts[index].$1.toUpperCase(),
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.labelSmall,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        facts[index].$2,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                        ),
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
