part of 'share_link_sheet.dart';

/// 分享面板的移动壳层形态：原型 `ShareLinksSheet` 的 `.notif-group-label`
/// 眉标 + `.notif-toggle-row` 开关行 + `.field-input` 字段 + `.segmented`
/// 分段 + `.accent-square-btn` 主行动。
///
/// 分享访问策略与有效期、口令一起提交到服务端，确保不同客户端读取同一设置。
class _HostedCreateSection extends StatelessWidget {
  const _HostedCreateSection({
    required this.access,
    required this.onAccessChanged,
    required this.passwordMode,
    required this.onPasswordModeChanged,
    required this.passwordController,
    required this.expiryPreset,
    required this.onExpiryPresetChanged,
    required this.optionsExpanded,
    required this.onToggleOptions,
    required this.maxAccessController,
    required this.allowDownloads,
    required this.onAllowDownloadsChanged,
    required this.originalQuality,
    required this.onOriginalQualityChanged,
    required this.includeLocation,
    required this.onIncludeLocationChanged,
    required this.showMediaOptions,
    required this.busy,
    required this.onSubmit,
    required this.errorMessage,
  });

  final _ShareAccess access;
  final ValueChanged<_ShareAccess> onAccessChanged;
  final _PasswordMode passwordMode;
  final ValueChanged<_PasswordMode> onPasswordModeChanged;
  final TextEditingController passwordController;
  final _ShareExpiryPreset expiryPreset;
  final ValueChanged<_ShareExpiryPreset> onExpiryPresetChanged;
  final bool optionsExpanded;
  final VoidCallback onToggleOptions;
  final TextEditingController maxAccessController;
  final bool allowDownloads;
  final ValueChanged<bool> onAllowDownloadsChanged;
  final bool originalQuality;
  final ValueChanged<bool> onOriginalQualityChanged;
  final bool includeLocation;
  final ValueChanged<bool> onIncludeLocationChanged;
  final bool showMediaOptions;
  final bool busy;
  final VoidCallback onSubmit;

  /// 创建失败摘要；为空时不渲染错误行。
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 原型 `Files.tsx:272` 的 Access 三档：Off / Anyone with link /
        // Passcode。「关掉分享」与「加不加口令」是同一个控件的三个答案，
        // 不再用"先创建、再撤销"和独立的密码开关表达。
        _HostedGroupLabel(label: l10n.filesShareAccess),
        Align(
          alignment: Alignment.centerLeft,
          child: MobileSegmentedControl<_ShareAccess>(
            values: _ShareAccess.values,
            selected: access,
            labelBuilder:
                (value) => switch (value) {
                  _ShareAccess.off => l10n.filesShareAccessOff,
                  _ShareAccess.anyone => l10n.filesShareAccessAnyone,
                  _ShareAccess.passcode => l10n.filesShareAccessPasscode,
                },
            onSelected: onAccessChanged,
          ),
        ),
        if (access == _ShareAccess.passcode) ...[
          _HostedGroupLabel(label: l10n.filesShareExtract),
          Align(
            alignment: Alignment.centerLeft,
            child: MobileSegmentedControl<_PasswordMode>(
              values: const [_PasswordMode.random, _PasswordMode.custom],
              selected: passwordMode,
              labelBuilder:
                  (mode) => switch (mode) {
                    _PasswordMode.random => l10n.filesRandomGenerate,
                    _PasswordMode.custom => l10n.filesCustomPassword,
                  },
              onSelected: onPasswordModeChanged,
            ),
          ),
          if (passwordMode == _PasswordMode.custom) ...[
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              style: TextStyle(
                fontSize: 13, // ignore: font_size_whitelist
                color: context.env.ink,
              ),
              decoration: _hostedFieldDecoration(
                context: context,
                label: l10n.filesCustomPassword,
                hint: l10n.filesEnterPassword,
              ),
            ),
          ],
        ],
        // Off 档只要"不分享"：有效期/上限/下载等策略在关闭态没有意义，
        // 一并收起（原型 `Files.tsx:273` 同样用 `access !== "Off"` 门控整段）。
        if (access != _ShareAccess.off) ...[
          _HostedGroupLabel(label: l10n.filesExpiryTime),
          Align(
            alignment: Alignment.centerLeft,
            child: MobileSegmentedControl<_ShareExpiryPreset>(
              values: _ShareExpiryPreset.values,
              selected: expiryPreset,
              labelBuilder:
                  (preset) => switch (preset) {
                    _ShareExpiryPreset.permanent => l10n.filesSharePermanent,
                    _ShareExpiryPreset.days1 => l10n.filesShareExpiryDays(1),
                    _ShareExpiryPreset.days7 => l10n.filesShareExpiryDays(7),
                    _ShareExpiryPreset.days30 => l10n.filesShareExpiryDays(30),
                  },
              onSelected: onExpiryPresetChanged,
            ),
          ),
          _HostedOptionsToggle(
            expanded: optionsExpanded,
            onTap: onToggleOptions,
          ),
          if (optionsExpanded) ...[
            const SizedBox(height: 10),
            // 原型访问次数预设胶囊：不限 / 5 / 20 / 100；监听控制器确保点选或手输即时刷新高亮。
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: maxAccessController,
              builder: (context, value, _) {
                final currentText = value.text.trim();
                final env = context.env;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in <(String, String)>[
                      ('', l10n.filesNoLimit),
                      ('5', '5'),
                      ('20', '20'),
                      ('100', '100'),
                    ])
                      Builder(
                        builder: (context) {
                          final active = currentText == preset.$1;
                          return InkWell(
                            onTap: () {
                              maxAccessController.text = preset.$1;
                              maxAccessController
                                  .selection = TextSelection.collapsed(
                                offset: preset.$1.length,
                              );
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: active ? env.accent : env.surfaceTint,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: active ? env.accent : env.line10,
                                ),
                              ),
                              child: Text(
                                preset.$2,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight:
                                      active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                  color: active ? env.onAccent : env.ink,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: maxAccessController,
              keyboardType: TextInputType.number,
              style: TextStyle(
                fontSize: 13, // ignore: font_size_whitelist
                color: context.env.ink,
              ),
              decoration: _hostedFieldDecoration(
                context: context,
                label: l10n.filesMaxAccessCount,
                hint: l10n.filesNoLimit,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _HostedToggleRow(
            icon: Icons.download_outlined,
            title: l10n.filesAllowDownloads,
            subtitle: l10n.filesAllowDownloadsSubtitle,
            value: allowDownloads,
            onChanged: onAllowDownloadsChanged,
          ),
          if (showMediaOptions) ...[
            _HostedToggleRow(
              icon: Icons.high_quality_outlined,
              title: l10n.filesOriginalQuality,
              subtitle: l10n.filesOriginalQualitySubtitle,
              value: originalQuality,
              onChanged: onOriginalQualityChanged,
            ),
            _HostedToggleRow(
              icon: Icons.location_on_outlined,
              title: l10n.filesIncludeLocation,
              subtitle: l10n.filesIncludeLocationSubtitle,
              value: includeLocation,
              onChanged: onIncludeLocationChanged,
            ),
          ],
        ],
        const SizedBox(height: 16),
        // Off 档没有可提交的内容：按钮置灰而不是隐藏，避免面板高度跳动，
        // 也明确告诉用户"选了 Off 就不会产生链接"。
        _HostedAccentButton(
          icon: OmniIcons.plus,
          label: l10n.filesCreateShareLink,
          busy: busy,
          onPressed: (busy || access == _ShareAccess.off) ? null : onSubmit,
        ),
        if (errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            '${l10n.filesCreateFailed}：$errorMessage',
            style: TextStyle(
              // 失败摘要含后端返回的中文句子，按句子档取，不用样例的 9px 短标签。
              fontSize: AppTypography.labelSmall,
              height: 1.5,
              color: context.env.statusDanger,
            ),
          ),
        ],
      ],
    );
  }
}

/// 原型 `.field-input`：46 高、r14，低透明实底 + 发丝描边；取环境配色表而非写死白值。
InputDecoration _hostedFieldDecoration({
  required BuildContext context,
  required String label,
  String? hint,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(14)),
    borderSide: BorderSide(color: context.env.line10),
    gapPadding: 0,
  );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: context.env.line07,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    labelStyle: TextStyle(
      fontSize: AppTypography.labelMicro,
      color: context.env.inkMuted,
    ),
    hintStyle: TextStyle(
      fontSize: AppTypography.bodySmall,
      color: context.env.white46,
    ),
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: context.env.accentInk, width: 1.5),
    ),
    border: border,
  );
}

/// 原型 `.notif-group-label`：弱化大写眉标（字号按稿保留，容器自撑）。
class _HostedGroupLabel extends StatelessWidget {
  const _HostedGroupLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: AppTypography.labelMicro,
          height: 1.45,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w700,
          color: context.env.groupLabelInk,
        ),
      ),
    );
  }
}

/// 原型 `.notif-toggle-row.as-link`：42 图标舱 + 标题/说明 + 环境开关；
/// 与稿子一致，仅开关本体接收点击。
class _HostedToggleRow extends StatelessWidget {
  const _HostedToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.env.accentInk.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 18, color: context.env.accentInk),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    height: 1.35,
                    color: context.env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MobileEnvSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// 高级选项展开钮：仅承载后端真实存在的最大访问次数。
class _HostedOptionsToggle extends StatelessWidget {
  const _HostedOptionsToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 18,
              color: context.env.inkMuted,
            ),
            const SizedBox(width: 4),
            Text(
              l10n.filesAdvancedOptions,
              style: TextStyle(
                fontSize: 10, // ignore: font_size_whitelist
                color: context.env.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 原型 `.accent-square-btn.sheet-cta`：整宽酸绿主行动钮（46 高 r14）。
class _HostedAccentButton extends StatelessWidget {
  const _HostedAccentButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      onTap: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              onPressed == null
                  ? context.env.accent.withValues(alpha: 0.4)
                  : context.env.accent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.env.onAccent,
                ),
              )
            else
              OmniIcon(icon: icon, size: 17, color: context.env.onAccent),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 11, // ignore: font_size_whitelist
                fontWeight: FontWeight.w700,
                color: context.env.onAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
