part of 'share_link_sheet.dart';

/// 分享面板的只读概览与编辑两段。
///
/// 扩展成员不算 State 实例成员，改状态一律走 _updateState，不直接调 setState。
extension _ShareLinkSheetSections on _ShareLinkSheetState {
  Widget _buildShareInfo(FileShareLink share) {
    final l10n = AppLocalizations.of(context);
    final hosted = !widget.embedded && MobileShellScope.isHosted(context);
    // 基址解析完成前先占位（复制按钮同时禁用）。
    final baseUrl = _shareBaseUrl;
    // 早期分享没落令牌密文，地址已不可回显：此时不给复制入口，
    // 否则复制出去的是打不开的链接（分享码为空拼出的 /s/ 地址必然 404）。
    final shareUrl =
        baseUrl == null || share.shareCode.isEmpty
            ? null
            : '$baseUrl/#/s/${share.shareCode}';
    final hasPassword = share.generatedPassword != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.06),
            // 移动壳层按原型卡片语言取 r15，工位形态保持直角。
            borderRadius: BorderRadius.circular(hosted ? 15 : 0),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      shareUrl ??
                          (share.shareCode.isEmpty
                              ? l10n.filesShareLinkUnrecoverable
                              : '…'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                      ),
                    ),
                  ),
                  Tooltip(
                    message: l10n.filesShareCopyLink,
                    child: Semantics(
                      button: true,
                      label: l10n.filesShareCopyLink,
                      child: InkWell(
                        onTap:
                            shareUrl == null
                                ? null
                                : () => _copyToClipboard(shareUrl),
                        borderRadius: BorderRadius.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.copy,
                            size: 16,
                            color: context.filesColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (hasPassword) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.key,
                      size: 13,
                      color: context.filesColors.onSurface,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l10n.filesSharePasswordLabel(share.generatedPassword!),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontWeight: FontWeight.w600,
                        color: context.filesColors.onSurface,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: l10n.filesShareCopyPassword,
                      child: Semantics(
                        button: true,
                        label: l10n.filesShareCopyPassword,
                        child: InkWell(
                          onTap:
                              () => _copyToClipboard(share.generatedPassword!),
                          borderRadius: BorderRadius.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              Icons.copy,
                              size: 13,
                              color: context.filesColors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  _buildStatusChip(
                    _statusText(share.status),
                    isActive: share.status.toUpperCase() == 'ACTIVE',
                    hosted: hosted,
                  ),
                  if (share.maxAccessCount != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${share.accessCount}/${share.maxAccessCount}',
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: context.filesColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (share.expiresAt != null) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.schedule,
                      size: 12,
                      color: context.filesColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      _formatCompactDate(share.expiresAt!),
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: context.filesColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        if ((hasPassword && shareUrl != null) ||
            (hosted && share.shareCode.isNotEmpty)) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (hasPassword && shareUrl != null)
                _buildCapsuleButton(
                  l10n.filesCopyLinkWithPassword,
                  Icons.copy,
                  // 按钮承诺"含密码"，只复制链接会把提取码丢在剪贴板外。
                  () => _copyToClipboard(
                    '$shareUrl\n${l10n.filesSharePasswordLabel(share.generatedPassword!)}',
                  ),
                ),
              if (hosted && share.shareCode.isNotEmpty)
                _buildCapsuleButton(
                  Localizations.localeOf(context).languageCode == 'zh'
                      ? '预览公开页'
                      : 'Preview public page',
                  Icons.open_in_new_rounded,
                  () {
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    unawaited(router.push('/s/${share.shareCode}'));
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// 已建分享的设置编辑区：只改有效期、访问次数上限与密码，令牌与地址不变。
  Widget _buildEditSection(
    FileShareLink share,
    AsyncValue<FileShareLink?> shareState,
  ) {
    final l10n = AppLocalizations.of(context);
    final busy = shareState.isLoading;
    final hosted = MobileShellScope.isHosted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Container(
          height: 1,
          color:
              hosted ? context.env.line09 : context.filesColors.outlineVariant,
        ),
        const SizedBox(height: 14),
        Text(
          l10n.filesShareEditSettings,
          style: TextStyle(
            fontSize: AppTypography.bodyMedium,
            fontWeight: FontWeight.w600,
            color: hosted ? context.env.ink : context.filesColors.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _maxAccessController,
          keyboardType: TextInputType.number,
          enabled: !busy,
          style:
              hosted
                  ? TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: context.env.ink,
                  )
                  : null,
          decoration:
              hosted
                  ? _hostedFieldDecoration(
                    context: context,
                    label: l10n.filesMaxAccessCount,
                    hint: l10n.filesNoLimit,
                  )
                  : InputDecoration(
                    labelText: l10n.filesMaxAccessCount,
                    hintText: l10n.filesNoLimit,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
        ),
        const SizedBox(height: 8),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            l10n.filesExpiryTime,
            style: hosted ? TextStyle(color: context.env.ink) : null,
          ),
          subtitle: Text(
            _expiresAt != null
                ? _formatDateTime(_expiresAt!)
                : l10n.filesNeverExpire,
            style: hosted ? TextStyle(color: context.env.inkMuted) : null,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_expiresAt != null)
                IconButton(
                  tooltip: l10n.coreClear,
                  icon: Icon(
                    Icons.clear,
                    size: 18,
                    color: hosted ? context.env.inkMuted : null,
                  ),
                  onPressed:
                      busy ? null : () => _updateState(() => _expiresAt = null),
                ),
              IconButton(
                tooltip: l10n.coreChooseDate,
                icon: Icon(
                  Icons.calendar_today,
                  size: 18,
                  color: hosted ? context.env.ink : null,
                ),
                onPressed: busy ? null : _pickExpiryDate,
              ),
            ],
          ),
        ),
        TextField(
          controller: _passwordController,
          enabled: !busy,
          obscureText: true,
          style:
              hosted
                  ? TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: context.env.ink,
                  )
                  : null,
          decoration:
              hosted
                  ? _hostedFieldDecoration(
                    context: context,
                    label: l10n.profileChangePassword,
                    hint: l10n.filesSharePasswordKeepHint,
                  )
                  : InputDecoration(
                    labelText: l10n.profileChangePassword,
                    hintText: l10n.filesSharePasswordKeepHint,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
        ),
        if (hosted)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.filesSharePasswordClear,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: context.env.ink,
                    ),
                  ),
                ),
                MobileEnvSwitch(
                  value: _clearPasswordRequested,
                  onChanged:
                      busy
                          ? null
                          : (value) => _updateState(
                            () => _clearPasswordRequested = value,
                          ),
                ),
              ],
            ),
          )
        else
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _clearPasswordRequested,
            onChanged:
                busy
                    ? null
                    : (value) => _updateState(
                      () => _clearPasswordRequested = value ?? false,
                    ),
            title: Text(l10n.filesSharePasswordClear),
          ),
        const SizedBox(height: 8),
        _buildSharePolicySection(hosted: hosted, enabled: !busy),
        if (shareState.hasError) ...[
          const SizedBox(height: 6),
          Text(
            shareState.hasError
                ? userFacingErrorText(
                  shareState.error!,
                  l10n: AppLocalizations.of(context),
                )
                : '',
            style: TextStyle(
              fontSize: AppTypography.bodySmall,
              color:
                  hosted ? context.env.statusDanger : context.filesColors.error,
            ),
          ),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : () => unawaited(_saveShareSettings(share)),
            style:
                hosted
                    ? FilledButton.styleFrom(
                      backgroundColor: context.env.accent,
                      foregroundColor: context.env.onAccent,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    )
                    : null,
            icon: const Icon(Icons.check, size: 18),
            label: Text(l10n.filesShareSaveSettings),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordSection() {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 工位/内嵌形态沿用布尔密码开关；托管形态走 _HostedCreateSection
        // 的 Access 三档，不会进到这里。
        if (hosted)
          _HostedToggleRow(
            icon: Icons.key_outlined,
            title: l10n.filesSetPassword,
            subtitle:
                _enablePassword
                    ? l10n.filesPasswordRequired
                    : l10n.filesNoPasswordAnyone,
            value: _enablePassword,
            onChanged: (v) => _updateState(() => _enablePassword = v),
          )
        else
          WorkstationToggle(
            value: _enablePassword,
            onChanged: (v) => _updateState(() => _enablePassword = v),
            label: l10n.filesSetPassword,
            subtitle:
                _enablePassword
                    ? l10n.filesPasswordRequired
                    : l10n.filesNoPasswordAnyone,
          ),
        if (_enablePassword) ...[
          const SizedBox(height: 8),
          // SegmentedButton 高度只有 40/32 两档可达（minimumSize 在段内
          // 不生效），取 compact 32 后在 36/44 输入框槽位内垂直居中，
          // 保证控件节奏与相邻字段一致。
          SizedBox(
            height: AppControlTokens.fieldHeight,
            child: Center(
              child: SegmentedButton<_PasswordMode>(
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                segments: [
                  ButtonSegment(
                    value: _PasswordMode.random,
                    label: Text(l10n.filesRandomGenerate),
                  ),
                  ButtonSegment(
                    value: _PasswordMode.custom,
                    label: Text(l10n.filesCustomPassword),
                  ),
                ],
                selected: {_passwordMode},
                onSelectionChanged:
                    (v) => _updateState(() => _passwordMode = v.first),
              ),
            ),
          ),
          if (_passwordMode == _PasswordMode.custom) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _passwordController,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.filesCustomPassword,
                hintText: l10n.filesEnterPassword,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ],
      ],
    );
  }
}
