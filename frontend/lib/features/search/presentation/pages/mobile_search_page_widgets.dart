part of 'mobile_search_page.dart';

/// 眉标（10px / 1.65 / 58% 墨色）。
class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.env.eyebrowInk,
        // ignore: font_size_whitelist
        fontSize: 10,
        letterSpacing: 1.65,
        height: 1.45,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// 结果页顶部常驻 Scope 横向胶囊筛选条。
class _ScopePillBar extends StatelessWidget {
  const _ScopePillBar({required this.selected, required this.onScopeSelected});

  final ScopedSearchId? selected;
  final ValueChanged<ScopedSearchId?> onScopeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final scopes = <(ScopedSearchId?, String)>[
      (null, l10n.videoRedesignFilterAll),
      for (final entry in <(ScopedSearchId, String)>[
        (ScopedSearchId.video, l10n.portalDockMovies),
        (ScopedSearchId.photo, l10n.portalDockPhotos),
        (ScopedSearchId.music, l10n.mobileNavMusic),
        (ScopedSearchId.file, l10n.searchGroupFile),
        (ScopedSearchId.book, l10n.searchGroupBook),
      ])
        if (ScopedSearchRegistry.lookup(entry.$1) != null) entry,
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
        itemCount: scopes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (scope, label) = scopes[index];
          final active = scope == selected;
          return Semantics(
            button: true,
            selected: active,
            label: label,
            child: InkWell(
              onTap: () => onScopeSelected(scope),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      active
                          ? env.accentInk.withValues(alpha: 0.14)
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color:
                        active
                            ? env.accentInk.withValues(alpha: 0.42)
                            : env.line09,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: active ? env.accentInk : env.inkMuted,
                    // ignore: font_size_whitelist
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 头部：返回钮 + 48 高 r16 输入胶囊。
class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.focusNode,
    required this.onClose,
    required this.onChanged,
    required this.onSubmitted,
    required this.onCleared,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClose;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onCleared;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 90,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 7),
        child: Center(
          child: Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onClose,
                icon: OmniIcon(
                  icon: OmniIcons.arrow,
                  size: 21,
                  color: context.env.ink,
                ),
                style: IconButton.styleFrom(
                  foregroundColor: context.env.ink,
                  minimumSize: const Size.square(48),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(
                    color: context.env.line07,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.env.line10),
                  ),
                  child: Row(
                    children: [
                      OmniIcon(
                        icon: OmniIcons.search,
                        size: 19,
                        color: context.env.inkMuted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          keyboardType: TextInputType.webSearch,
                          textInputAction: TextInputAction.search,
                          inputFormatters: <TextInputFormatter>[
                            LengthLimitingTextInputFormatter(
                              ScopedSearchLimits.maxQueryLength,
                            ),
                          ],
                          style: TextStyle(
                            color: context.env.ink,
                            // ignore: font_size_whitelist
                            fontSize: 14,
                          ),
                          onChanged: onChanged,
                          onSubmitted: onSubmitted,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isCollapsed: true,
                            hintStyle: TextStyle(
                              color: context.env.ink40,
                              // ignore: font_size_whitelist
                              fontSize: 14,
                            ),
                            hintText: l10n.searchMobilePlaceholder,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, _) {
                          if (value.text.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return IconButton(
                            tooltip: l10n.coreClear,
                            onPressed: onCleared,
                            icon: OmniIcon(
                              icon: OmniIcons.close,
                              size: 18,
                              color: context.env.inkMuted,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 最近搜索行（51 高 / 发丝线 / 右上箭头）。
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.item, required this.onTap});

  final String item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 51),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Row(
          children: [
            OmniIcon(
              icon: OmniIcons.search,
              size: 18,
              color: context.env.inkMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  // ignore: font_size_whitelist
                  fontSize: 12,
                ),
              ),
            ),
            Transform.rotate(
              angle: math.pi / 4,
              child: OmniIcon(
                icon: OmniIcons.arrow,
                size: 17,
                color: context.env.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 命令行：36 r11 图标盒 + 标题 + chevron。
class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.env.accentInk.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: 18,
                  color: context.env.accentInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  // ignore: font_size_whitelist
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 17,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// 结果行（69 高 / 42 r13 图标盒 / 发丝线）。
class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({required this.result, required this.onTap});

  final ScopedSearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon = switch (result.scope) {
      ScopedSearchId.video => Icons.movie_outlined,
      ScopedSearchId.music => Icons.music_note_outlined,
      ScopedSearchId.book => Icons.menu_book_outlined,
      ScopedSearchId.photo => Icons.image_outlined,
      ScopedSearchId.file => Icons.folder_outlined,
    };
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 69),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line13)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: context.env.accentInk.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 19, color: context.env.accentInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      // ignore: font_size_whitelist
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (result.subtitle?.isNotEmpty ?? false)
                    Text(
                      result.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkMuted,
                        // ignore: font_size_whitelist
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 18,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// 档位标签：与范围格共用同一批既有文案，不新增 ARB 键。
String _scopeLabelOf(AppLocalizations l10n, ScopedSearchId scope) {
  return switch (scope) {
    ScopedSearchId.video => l10n.portalDockMovies,
    ScopedSearchId.photo => l10n.portalDockPhotos,
    ScopedSearchId.music => l10n.mobileNavMusic,
    ScopedSearchId.book => l10n.searchGroupBook,
    ScopedSearchId.file => l10n.searchGroupFile,
  };
}

/// 单档未能返回的行内提示：只降级该档，其它档结果照常显示。
class _UnavailableScopeRow extends StatelessWidget {
  const _UnavailableScopeRow({required this.label, required this.message});

  final String label;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          OmniIcon(
            icon: OmniIcons.cloud,
            size: 16,
            color: context.env.inkMuted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '$label · $message',
              style: TextStyle(
                color: context.env.inkMuted,
                // ignore: font_size_whitelist
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 范围九宫格（3 列 / 84 高 / 17 圆角）；点击切档并保留已输入的查询词。
class _ScopeGrid extends StatelessWidget {
  const _ScopeGrid({required this.selected, required this.onScopeSelected});

  final ScopedSearchId? selected;
  final ValueChanged<ScopedSearchId?> onScopeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cells = <(ScopedSearchId?, String, OmniIconsData)>[
      for (final entry in <(ScopedSearchId, String, OmniIconsData)>[
        (ScopedSearchId.video, l10n.portalDockMovies, OmniIcons.film),
        (ScopedSearchId.photo, l10n.portalDockPhotos, OmniIcons.image),
        (ScopedSearchId.music, l10n.mobileNavMusic, OmniIcons.music),
        (ScopedSearchId.book, l10n.searchGroupBook, OmniIcons.book),
        (ScopedSearchId.file, l10n.searchGroupFile, OmniIcons.folder),
      ])
        if (ScopedSearchRegistry.lookup(entry.$1) != null) entry,
      (null, l10n.videoRedesignFilterAll, OmniIcons.sparkle),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 6 : 3;
        final rows = (cells.length / columns).ceil();
        final height = rows * 84.0 + (rows - 1) * 9.0;
        return SizedBox(
          height: height,
          child: GridView.count(
            crossAxisCount: columns,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            childAspectRatio: 1.55,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (scope, label, icon) in cells)
                InkWell(
                  onTap: () => onScopeSelected(scope),
                  borderRadius: BorderRadius.circular(17),
                  child: Container(
                    decoration: BoxDecoration(
                      color:
                          scope == selected
                              ? context.env.accentInk.withValues(alpha: 0.10)
                              : context.env.surfaceTint,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(
                        color:
                            scope == selected
                                ? context.env.accentInk.withValues(alpha: 0.38)
                                : context.env.line09,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OmniIcon(
                          icon: icon,
                          size: 22,
                          color: context.env.accentInk,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          label,
                          style: TextStyle(
                            color: context.env.inkMuted,
                            // ignore: font_size_whitelist
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: context.env.surfaceTint,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}
