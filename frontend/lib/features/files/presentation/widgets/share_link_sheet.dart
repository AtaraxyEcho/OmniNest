import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/features/files/application/share_link_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_status_kit.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/features/files/presentation/widgets/files_dialog.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

part 'share_link_sheet_mobile.dart';

/// 口令模式。
enum _PasswordMode { custom, random }

/// 分享访问范围（原型 `Files.tsx:272` 的 `Seg options={["Off","Anyone with link","Passcode"]}`）。
///
/// 把"关掉分享"和"要不要口令"收进同一个控件：用户不必先创建再撤销，
/// 也不会出现"没开密码却提示密码已设置"这类中间态。
enum _ShareAccess { off, anyone, passcode }

/// 分享有效期预设（原型 `.segmented`：Permanent / 7 days / 30 days）。
enum _ShareExpiryPreset {
  permanent(0),
  days1(1),
  days7(7),
  days30(30);

  const _ShareExpiryPreset(this.days);

  /// 距现在的天数；0 表示永久有效。
  final int days;
}

/// 分享链接创建/查看底部弹窗。
class ShareLinkSheet extends ConsumerStatefulWidget {
  const ShareLinkSheet({
    required this.file,
    this.existingShare,
    this.embedded = false,
    super.key,
  });

  final FileNode file;
  final FileShareLink? existingShare;

  /// true 时作为直角弹窗 Body 嵌入（桌面端），不再渲染抽屉把手与圆角。
  final bool embedded;

  static Future<void> show(
    BuildContext context, {
    required FileNode file,
    FileShareLink? existingShare,
  }) {
    final l10n = AppLocalizations.of(context);
    // 弹窗可能被遮罩、下滑或外层关闭键关闭；统一在打开时清空上一份分享状态，
    // 避免快速切换文件时短暂显示上一个文件的链接。
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(shareLinkControllerProvider.notifier).reset();
    // 面板经根导航器呈现，默认拿不到壳层暗皮肤与 Files 环境重绑；
    // 在调用点捕获宿主环境，面板子树内重放。
    final ambience = MobileSheetAmbience.capture(context);
    final desktop =
        MediaQuery.sizeOf(context).width >= 600 &&
        !MobileShellScope.isHosted(context);
    if (desktop) {
      return showFilesDialog<void>(
        context: context,
        builder:
            (_) => FilesDialogFrame(
              title: l10n.filesShare,
              headerLabel: file.isFolder ? 'FOLDER' : file.nodeType,
              width: 520,
              body: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ShareLinkSheet(
                  file: file,
                  existingShare: existingShare,
                  embedded: true,
                ),
              ),
            ),
      );
    }
    return showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: false,
      // 移动壳层由 showMobileModalSheet 自动升级为 MobileModalGlassShell。
      backgroundColor:
          ambience.hosted ? context.env.sheetSolid : Colors.transparent,
      shape:
          ambience.hosted
              ? RoundedRectangleBorder(
                borderRadius: mobileSheetBorderRadius(context),
              )
              : null,
      builder:
          (_) => MobileSheetSemantics(
            child: ambience.wrap(
              ShareLinkSheet(file: file, existingShare: existingShare),
            ),
          ),
    );
  }

  @override
  ConsumerState<ShareLinkSheet> createState() => _ShareLinkSheetState();
}

class _ShareLinkSheetState extends ConsumerState<ShareLinkSheet> {
  final _maxAccessController = TextEditingController();
  final _passwordController = TextEditingController();
  DateTime? _expiresAt;
  // 原型默认 7 天有效期而非永久（Files.tsx:266）。
  _ShareExpiryPreset? _expiryPreset = _ShareExpiryPreset.days7;
  bool _showOptions = false;
  // 托管（移动端）用三档；工位端沿用独立的布尔密码开关，
  // 避免把 Off 语义带进桌面「创建即公开」的既有流程。
  _ShareAccess _access = _ShareAccess.off;
  bool _enablePassword = false;
  _PasswordMode _passwordMode = _PasswordMode.random;
  bool _allowDownloads = true;
  bool _originalQuality = false;
  bool _includeLocation = false;

  /// 分享基址（服务器下发优先）；打开面板时解析一次。
  String? _shareBaseUrl;

  /// 编辑态：勾选后才对已建分享下发"清除密码"，不勾选且密码框为空即保持原值。
  bool _clearPasswordRequested = false;

  @override
  void initState() {
    super.initState();
    unawaited(_resolveShareBaseUrl());
    final existing = widget.existingShare;
    if (existing != null) {
      _expiryPreset = null;
      // 编辑表单以分享当前设置起算，未改动的那一项保存时必须写回原值而不是清空。
      // 访问范围按实际分享态反显：有口令即 Passcode，否则 Anyone；已撤销
      // 或被回收的链接回落 Off，避免把失效链接显示成"任何人可访问"。
      _access =
          existing.status.toUpperCase() == 'ACTIVE'
              ? ((existing.generatedPassword?.isNotEmpty ?? false)
                  ? _ShareAccess.passcode
                  : _ShareAccess.anyone)
              : _ShareAccess.off;
      _expiresAt = existing.expiresAt;
      _allowDownloads = existing.allowDownloads;
      _originalQuality = existing.originalQuality;
      _includeLocation = existing.includeLocation;
      if (existing.maxAccessCount != null) {
        _maxAccessController.text = '${existing.maxAccessCount}';
      }
    }
  }

  /// 跨 part 文件的状态更新入口：扩展成员不算 State 实例成员，不能直接调 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  Future<void> _resolveShareBaseUrl() async {
    try {
      final baseUrl = await ref.read(webShareBaseUrlResolverProvider).resolve();
      if (mounted) {
        setState(() => _shareBaseUrl = baseUrl);
      }
    } on Object {
      // 环境未配置（StateError 属 Error 而非 Exception，on Exception
      // 接不住）与读取失败都由分享创建流程暴露，这里保持占位。
    }
  }

  @override
  void dispose() {
    _maxAccessController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shareState = ref.watch(shareLinkControllerProvider);
    // 优先使用控制器返回的最新分享态，避免编辑保存后仍被初始 widget.existingShare 遮盖。
    final existing =
        (shareState.hasValue ? shareState.value : null) ?? widget.existingShare;
    final hosted = !widget.embedded && MobileShellScope.isHosted(context);

    return Container(
      decoration: BoxDecoration(
        // 托管贴底面板由 sheet 路由绘制实底圆角表面，内层保持透明避免
        // 再叠一层半透明玻璃底。
        color:
            hosted ? Colors.transparent : context.filesColors.surfaceContainer,
        // 桌面嵌入弹窗形态由外层弹窗壳描边，内层再加边框会形成双线；
        // 仅贴底抽屉形态保留顶部分隔线。
        border:
            widget.embedded
                ? null
                : Border(
                  top: BorderSide(
                    color:
                        hosted
                            ? context.env.line13
                            : context.filesColors.outlineVariant,
                  ),
                ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            20 + (widget.embedded ? 0.0 : MediaQuery.paddingOf(context).bottom),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.embedded) ...[
                _buildHandle(),
                const SizedBox(height: 14),
              ],
              _buildHeader(),
              const SizedBox(height: 16),
              if (existing != null) ...[
                _buildShareInfo(existing),
                // 已建分享必须能改设置：否则改一次有效期只能撤销重发，
                // 已经发出去的地址会直接失效。
                _buildEditSection(existing, shareState),
              ] else ...[
                _buildCreateSection(shareState, hosted: hosted),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHandle() {
    // 原型 `.sheet-handle`：手机 40×5 r3，平板居中弹窗隐藏；工位形态沿用主题描边色。
    final hosted = MobileShellScope.isHosted(context);
    if (hosted) {
      return const MobileSheetDragHandle(topMargin: 0, bottomMargin: 0);
    }
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(0),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Icon(
          widget.file.isFolder
              ? Icons.folder_rounded
              : Icons.insert_drive_file_outlined,
          color: context.filesColors.primary,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            widget.file.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTypography.titleMedium,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        // 弹窗嵌入形态由弹窗壳统一提供 X；贴底抽屉保留自带关闭钮。
        if (!widget.embedded)
          IconButton(
            tooltip: AppLocalizations.of(context).coreClose,
            icon: const Icon(Icons.close, size: 20),
            onPressed: () {
              ref.read(shareLinkControllerProvider.notifier).reset();
              Navigator.of(context).pop();
            },
          ),
      ],
    );
  }

  Widget _buildCreateSection(
    AsyncValue<FileShareLink?> shareState, {
    required bool hosted,
  }) {
    final l10n = AppLocalizations.of(context);
    final errorMessage =
        shareState.hasError
            ? userFacingErrorText(shareState.error!, l10n: l10n)
            : null;
    if (hosted) {
      return _HostedCreateSection(
        access: _access,
        onAccessChanged: (value) => setState(() => _access = value),
        passwordMode: _passwordMode,
        onPasswordModeChanged: (mode) => setState(() => _passwordMode = mode),
        passwordController: _passwordController,
        expiryPreset: _hostedExpiryPreset,
        onExpiryPresetChanged:
            (preset) => setState(() {
              _expiryPreset = preset;
              _expiresAt = null;
            }),
        optionsExpanded: _showOptions,
        onToggleOptions: () => setState(() => _showOptions = !_showOptions),
        maxAccessController: _maxAccessController,
        allowDownloads: _allowDownloads,
        onAllowDownloadsChanged:
            (value) => setState(() => _allowDownloads = value),
        originalQuality: _originalQuality,
        onOriginalQualityChanged:
            (value) => setState(() => _originalQuality = value),
        includeLocation: _includeLocation,
        onIncludeLocationChanged:
            (value) => setState(() => _includeLocation = value),
        showMediaOptions: _supportsMediaShareOptions,
        busy: shareState.isLoading,
        onSubmit: _createShareLink,
        errorMessage: errorMessage,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPasswordSection(),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => setState(() => _showOptions = !_showOptions),
          child: Row(
            children: [
              Icon(
                _showOptions ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: context.filesColors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                l10n.filesAdvancedOptions,
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color: context.filesColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (_showOptions) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _maxAccessController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.filesMaxAccessCount,
              hintText: l10n.filesNoLimit,
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.filesExpiryTime),
            subtitle: Text(
              _expiresAt != null
                  ? _formatDateTime(_expiresAt!)
                  : l10n.filesNeverExpire,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_expiresAt != null)
                  IconButton(
                    tooltip: AppLocalizations.of(context).coreClear,
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed:
                        () => setState(() {
                          _expiryPreset = null;
                          _expiresAt = null;
                        }),
                  ),
                IconButton(
                  tooltip: AppLocalizations.of(context).coreChooseDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  onPressed: _pickExpiryDate,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        _buildSharePolicySection(hosted: false),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: shareState.isLoading ? null : _createShareLink,
            icon:
                shareState.isLoading
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.link),
            label: Text(l10n.filesCreateShareLink),
          ),
        ),
        if (shareState.hasError) ...[
          const SizedBox(height: 8),
          Text(
            '${l10n.filesCreateFailed}：$errorMessage',
            style: TextStyle(
              color: context.filesColors.error,
              fontSize: AppTypography.bodyMedium,
            ),
          ),
        ],
      ],
    );
  }

  bool get _supportsMediaShareOptions {
    if (widget.file.isFolder) {
      return false;
    }
    final mimeType = widget.file.mimeType?.toLowerCase() ?? '';
    return mimeType.startsWith('image/') || mimeType.startsWith('video/');
  }

  Widget _buildSharePolicySection({required bool hosted, bool enabled = true}) {
    final l10n = AppLocalizations.of(context);
    final mediaOptions = _supportsMediaShareOptions;
    Widget policyRow({
      required IconData icon,
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool> onChanged,
    }) {
      if (hosted || MobileShellScope.isHosted(context)) {
        return _HostedToggleRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          value: value,
          onChanged: (next) {
            if (enabled) onChanged(next);
          },
        );
      }
      return WorkstationToggle(
        value: value,
        onChanged: (next) {
          if (enabled) onChanged(next);
        },
        label: title,
        subtitle: subtitle,
      );
    }

    return Column(
      children: [
        policyRow(
          icon: Icons.download_outlined,
          title: l10n.filesAllowDownloads,
          subtitle: l10n.filesAllowDownloadsSubtitle,
          value: _allowDownloads,
          onChanged: (value) => setState(() => _allowDownloads = value),
        ),
        if (mediaOptions) ...[
          const SizedBox(height: 4),
          policyRow(
            icon: Icons.high_quality_outlined,
            title: l10n.filesOriginalQuality,
            subtitle: l10n.filesOriginalQualitySubtitle,
            value: _originalQuality,
            onChanged: (value) => setState(() => _originalQuality = value),
          ),
          const SizedBox(height: 4),
          policyRow(
            icon: Icons.location_on_outlined,
            title: l10n.filesIncludeLocation,
            subtitle: l10n.filesIncludeLocationSubtitle,
            value: _includeLocation,
            onChanged: (value) => setState(() => _includeLocation = value),
          ),
        ],
      ],
    );
  }

  Future<void> _saveShareSettings(FileShareLink share) async {
    final l10n = AppLocalizations.of(context);
    final maxText = _maxAccessController.text.trim();
    final maxAccess = int.tryParse(maxText);
    if (maxText.isNotEmpty && (maxAccess == null || maxAccess < 0)) {
      showOmniFeedback(context, l10n.filesMaxAccessCount);
      return;
    }
    final typedPassword = _passwordController.text.trim();
    final updated = await ref
        .read(shareLinkControllerProvider.notifier)
        .updateShareLink(
          shareId: share.id,
          // 三种意图必须分开：勾清除才下发空串，填了新值才下发替换，
          // 其余情况传 null 保持原密码（服务端把 null 当作"不改"）。
          password:
              _clearPasswordRequested
                  ? ''
                  : (typedPassword.isEmpty ? null : typedPassword),
          // 有效期与次数上限按界面实况整条下发：起算值已在 initState 预填。
          expiresAt:
              _expiresAt == null ? '' : _expiresAt!.toUtc().toIso8601String(),
          maxAccessCount: maxAccess ?? 0,
          allowDownloads: _allowDownloads,
          originalQuality: _originalQuality,
          includeLocation: _includeLocation,
        );
    if (!mounted) {
      return;
    }
    if (updated != null) {
      setState(() {
        _clearPasswordRequested = false;
        _passwordController.clear();
      });
      showOmniFeedback(context, l10n.filesShareSettingsSaved);
    }
  }

  Widget _buildStatusChip(
    String label, {
    required bool isActive,
    bool hosted = false,
  }) {
    // 移动壳层用原型状态丸（7px 大写 + 色调底），工位保留直角小胶囊。
    if (hosted) {
      return MobileStatusPill(
        label: label,
        tone: isActive ? MobileStatusTone.calm : MobileStatusTone.danger,
      );
    }
    final color =
        isActive ? context.filesColors.primary : context.filesColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.zero,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.labelSmall,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildCapsuleButton(String label, IconData icon, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: const TextStyle(fontSize: AppTypography.bodyMedium),
      ),
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Future<void> _createShareLink() async {
    final l10n = AppLocalizations.of(context);
    final maxAccess =
        _maxAccessController.text.isNotEmpty
            ? int.tryParse(_maxAccessController.text)
            : null;

    final hosted = !widget.embedded && MobileShellScope.isHosted(context);
    final passwordEnabled =
        hosted ? _access == _ShareAccess.passcode : _enablePassword;
    String? password;
    bool generatePassword = false;
    if (passwordEnabled) {
      if (_passwordMode == _PasswordMode.custom) {
        password = _passwordController.text.trim();
        if (password.isEmpty) {
          showOmniFeedback(context, l10n.filesEnterCustomPassword);
          return;
        }
      } else {
        generatePassword = true;
      }
    }

    await ref
        .read(shareLinkControllerProvider.notifier)
        .createShareLink(
          resourceId: widget.file.id,
          resourceType: widget.file.isFolder ? 'FOLDER' : 'FILE',
          password: password,
          generatePassword: generatePassword,
          expiresAt: _resolvedExpiresAt(hosted: hosted),
          maxAccessCount: maxAccess,
          allowDownloads: _allowDownloads,
          originalQuality: _originalQuality,
          includeLocation: _includeLocation,
        );
  }

  /// 有效期取值：移动托管态由预设分段决定，桌面态沿用日期选择器。
  DateTime? _resolvedExpiresAt({required bool hosted}) {
    if (!hosted) {
      return _expiresAt;
    }
    final preset = _expiryPreset;
    if (preset == null) {
      return _expiresAt;
    }
    return preset.days == 0
        ? null
        : DateTime.now().add(Duration(days: preset.days));
  }

  /// 分段选中档：未显式选择时按已设置的到期时间回推。
  _ShareExpiryPreset get _hostedExpiryPreset {
    final preset = _expiryPreset;
    if (preset != null) {
      return preset;
    }
    final expiresAt = _expiresAt;
    if (expiresAt == null) {
      return _ShareExpiryPreset.permanent;
    }
    return expiresAt.difference(DateTime.now()).inDays >= 21
        ? _ShareExpiryPreset.days30
        : _ShareExpiryPreset.days7;
  }

  Future<void> _copyToClipboard(String text) async {
    final l10n = AppLocalizations.of(context);
    final copied = await copyTextToClipboard(text);
    if (!mounted) {
      return;
    }
    showOmniFeedback(
      context,
      copied ? l10n.filesCopiedClipboard : l10n.clipboardCopyFailed,
      severity:
          copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
    );
  }

  Future<void> _pickExpiryDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      if (time != null && mounted) {
        setState(() {
          _expiryPreset = null;
          _expiresAt = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
        });
      }
    }
  }

  Future<void> _revokeShare(FileShareLink share) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFilesConfirmDialog(
      context,
      title: l10n.filesRevokeShareConfirm,
      message: l10n.filesRevokeShareMessage(share.resourceName),
      confirmLabel: l10n.filesOpRevoke,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await ref
          .read(shareLinkControllerProvider.notifier)
          .revokeShare(share.id);
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        l10n.filesShareRevoked,
        severity: OmniFeedbackSeverity.success,
      );
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        userFacingErrorText(error, l10n: l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  String _statusText(String status) {
    final l10n = AppLocalizations.of(context);
    return switch (status.toUpperCase()) {
      'ACTIVE' => l10n.filesShareActive,
      'REVOKED' => l10n.filesShareRevoked,
      'EXPIRED' => l10n.filesShareExpired,
      'EXHAUSTED' => l10n.filesShareExhausted,
      _ => status,
    };
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatCompactDate(DateTime dt) {
    return '${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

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
        if (share.status.toUpperCase() == 'ACTIVE') ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: busy ? null : () => unawaited(_revokeShare(share)),
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    hosted
                        ? context.env.statusDanger
                        : context.filesColors.error,
                side: BorderSide(
                  color: (hosted
                          ? context.env.statusDanger
                          : context.filesColors.error)
                      .withValues(alpha: 0.45),
                ),
                minimumSize: hosted ? const Size.fromHeight(44) : null,
                shape:
                    hosted
                        ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        )
                        : null,
              ),
              icon: const Icon(Icons.link_off_rounded, size: 18),
              label: Text(l10n.filesRevokeShare),
            ),
          ),
        ],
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
