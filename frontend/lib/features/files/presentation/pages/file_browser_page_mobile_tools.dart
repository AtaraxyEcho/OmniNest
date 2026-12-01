part of 'file_browser_page.dart';

/// 原型 `.tool-shortcuts`：首页工作区工具入口（外部存储 / 导入任务 /
/// 上传队列），点击进入对应分区列表态。
///
/// 副题只取已加载的真实数据；分区数据要打开该分区才拉取，未加载时
/// 回退到分区说明文案，不编造计数。
class _HomeToolShortcuts extends StatelessWidget {
  const _HomeToolShortcuts({required this.state, required this.onOpenSection});

  final FileBrowserState state;
  final ValueChanged<FileManagerSection> onOpenSection;

  static bool _isOnlineAccount(ExternalStorageAccount account) {
    return switch (account.status.toUpperCase()) {
      'CONNECTED' || 'ONLINE' || 'ACTIVE' => true,
      _ => false,
    };
  }

  static bool _isRunningStatus(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'FAILED' || 'ERROR' || 'CANCELLED' || 'CANCELED' => false,
      _ => true,
    };
  }

  String _externalSubtitle(AppLocalizations l10n) {
    final accounts = state.externalAccounts;
    if (accounts.isEmpty) {
      return l10n.filesExternalStorageDesc;
    }
    final online = accounts.where(_isOnlineAccount).length;
    return l10n.filesHomeShortcutMountsOnline(online, accounts.length);
  }

  String _importSubtitle(AppLocalizations l10n) {
    final active =
        state.importTasks.where((task) => _isRunningStatus(task.status)).length;
    return active > 0
        ? l10n.filesHomeShortcutTasksActive(active)
        : l10n.filesImportTasksDesc;
  }

  String _uploadSubtitle(AppLocalizations l10n) {
    var remaining = 0;
    for (final task in state.localUploadTasks) {
      if (!FileBrowserState.isTerminalUploadStatus(task.status)) {
        remaining += (task.sizeBytes - task.uploadedBytes).clamp(
          0,
          task.sizeBytes,
        );
      }
    }
    for (final item in state.uploadQueue) {
      if (!FileBrowserState.isTerminalUploadStatus(item.status)) {
        remaining += (item.sizeBytes * (1 - item.progress)).round();
      }
    }
    return remaining > 0
        ? l10n.filesHomeShortcutUploadRemaining(formatFileSize(remaining))
        : l10n.filesUploadQueueDesc;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = <(FileManagerSection, OmniIconsData, String)>[
      (
        FileManagerSection.externalStorage,
        OmniIcons.device,
        _externalSubtitle(l10n),
      ),
      (
        FileManagerSection.importTasks,
        OmniIcons.download,
        _importSubtitle(l10n),
      ),
      (FileManagerSection.uploadQueue, OmniIcons.queue, _uploadSubtitle(l10n)),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) const SizedBox(height: 7),
            _HomeToolShortcutRow(
              icon: entries[index].$2,
              title: entries[index].$1.labelOf(l10n),
              detail: entries[index].$3,
              onTap: () => onOpenSection(entries[index].$1),
            ),
          ],
        ],
      ),
    );
  }
}

/// 单行工具入口（原型 `.tool-shortcuts > button`：58 高 r15 卡面 +
/// 酸绿首图标 + 名称/说明 + 弱化箭头）。
class _HomeToolShortcutRow extends StatelessWidget {
  const _HomeToolShortcutRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: context.env.surfaceTint,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: context.env.line07),
        ),
        child: Row(
          children: [
            OmniIcon(icon: icon, size: 18, color: context.env.accentInk),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11, // ignore: font_size_whitelist
                      fontWeight: FontWeight.w700,
                      color: context.env.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9, // ignore: font_size_whitelist
                      color: context.env.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 16,
              color: context.env.ink40,
            ),
          ],
        ),
      ),
    );
  }
}

/// 目录原地展开态的内联返回上级栏：一级目录回空间根，更深层回上级。
class _InlineGoUpBar extends StatelessWidget {
  const _InlineGoUpBar({required this.state, required this.controller});

  final FileBrowserState state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final crumbs = state.breadcrumbs;
    final atFirstLevel = crumbs.length == 1;
    final label =
        atFirstLevel
            ? (state.spaceType == 'SHARED'
                ? l10n.filesSharedSpace
                : l10n.filesHomeTabMyFiles)
            : crumbs[crumbs.length - 2].name;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.env.line07)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            unawaited(
              atFirstLevel
                  ? controller.goToRoot()
                  : controller.goToBreadcrumb(crumbs.length - 2),
            );
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Icon(
                  Icons.expand_less_rounded,
                  size: 20,
                  color: context.env.accentInk,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.videoBackToParentNode,
                  style: TextStyle(
                    fontSize: 11, // ignore: font_size_whitelist
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10, // ignore: font_size_whitelist
                      color: context.env.inkFaint,
                    ),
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

/// 更多分区抽屉行（环境皮肤：36r11 图标盒 + 标题 + chevron + 发丝线）。
class _MoreSheetRow extends StatelessWidget {
  const _MoreSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.env.accentInk.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: context.env.accentInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12, // ignore: font_size_whitelist
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: context.env.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeToolbarTab extends StatelessWidget {
  const _HomeToolbarTab(
    this.label, {
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      child: SizedBox(
        height: 48,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: active ? context.env.ink : context.env.inkMuted,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: MotionToken.reduced(
                context,
                const Duration(milliseconds: 190),
              ),
              width: active ? 28 : 0,
              height: 2,
              color: active ? context.env.accentInk : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
  });
  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final foreground = active ? context.env.accentInk : context.env.inkMuted;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: OmniIcon(icon: icon, size: 19, color: foreground),
      style: IconButton.styleFrom(
        foregroundColor: foreground,
        minimumSize: const Size.square(48),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _HomeToolsLabel extends StatelessWidget {
  const _HomeToolsLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 0, 2),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: AppTypography.labelNano,
          height: 1.45,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w700,
          color: context.env.groupLabelInk,
        ),
      ),
    );
  }
}

/// 计数行动作胶囊：逃生控件使用 48dp，其余沿用 35dp 次级触控档。
class _HostedPillAction extends StatelessWidget {
  const _HostedPillAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.minHeight = 35,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: context.env.line09),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: context.env.ink),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.labelNano,
                  color: context.env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
