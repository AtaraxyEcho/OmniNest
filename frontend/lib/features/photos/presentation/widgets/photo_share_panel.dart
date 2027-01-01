import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/platform/photo_share_channel.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_share_dialog.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 照片分享侧栏：分享眉题 + 预览卡 + 链接 + 分享渠道 + 链接设置。
///
/// 面板只编辑一条链接，地址在链接存续期间保持不变：改有效期、密码或可见范围
/// 走 PATCH 原地写回，不再"撤销 + 重建"，否则已经发出去的地址会当场失效。
/// 尚未创建链接时，设置只作为创建参数暂存。渠道按平台取用：移动端「微信」按钮
/// 走 [photoShareChannel] 系统分享（不可用降级复制），桌面/Web 展示二维码扫码
/// 进手机；复制全平台可用。
class PhotoSharePanel extends ConsumerStatefulWidget {
  const PhotoSharePanel({
    required this.visible,
    required this.photo,
    this.onDone,
    this.desktopStyle = false,
    super.key,
  });

  final bool visible;
  final PhotoItem photo;

  /// 用户点击 Done 或关闭侧栏时回调，由宿主收敛 visible 状态。
  final VoidCallback? onDone;

  /// 桌面查看器使用原型抽屉样式；移动端与幻灯片入口保持原样。
  final bool desktopStyle;

  @override
  ConsumerState<PhotoSharePanel> createState() => _PhotoSharePanelState();
}

class _PhotoSharePanelState extends ConsumerState<PhotoSharePanel> {
  bool _creating = false;
  String? _error;
  bool _copied = false;
  bool _includeLocation = true;
  bool _originalQuality = true;

  /// 分享设置：有效期档位（1d/7d/30d/never）与待写入的访问密码。
  /// 已有链接时改动即时写回；尚未创建链接时只作为创建参数暂存。
  String _expiryOption = '30d';

  /// 待写入的明文口令，只在"还没有链接、等待创建"时留存；写回成功后立即清空。
  String? _password;

  /// 链接是否受口令保护。口令只存哈希、读不回明文，界面因此只能显示状态，
  /// 不能把"未知"当成"未设置"。
  bool _passwordProtected = false;

  Timer? _copyResetTimer;

  /// 面板编辑的唯一链接及其地址。
  ///
  /// 后端允许同一照片存在多条链接，但"有效期"必须是这根链接的属性而不是
  /// 切换编辑对象——否则改一次档位就换一条 URL，等于让已经发出去的地址失效。
  /// 其余链接只在"管理已有链接"里呈现与撤销。
  PhotoShareLink? _share;
  String? _shareUrl;

  /// 设置改动正在写回后端，期间禁用设置控件避免并发覆盖。
  bool _saving = false;

  /// 除当前编辑对象外仍有效的链接数，用于提示用户去管理入口查看。
  int _otherShareCount = 0;

  /// 创建或写回进行中：期间所有可提交入口统一禁用。
  bool get _busy => _creating || _saving;

  @override
  void initState() {
    super.initState();
    if (widget.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_loadShareState());
        }
      });
    }
  }

  @override
  void didUpdateWidget(PhotoSharePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final photoChanged = widget.photo.id != oldWidget.photo.id;
    final becameVisible = widget.visible && !oldWidget.visible;
    if (photoChanged) {
      _resetState();
    }
    // 同时变为可见且切换照片时只发一次加载，避免两个分支各起一个并发请求。
    if (becameVisible || (photoChanged && widget.visible)) {
      unawaited(_loadShareState());
    }
  }

  @override
  void dispose() {
    _copyResetTimer?.cancel();
    super.dispose();
  }

  /// 切换照片时丢弃上一张照片的编辑对象与暂存设置。
  ///
  /// 由 didUpdateWidget 调用，处于 build 阶段，不得触发 setState。
  void _resetState() {
    _share = null;
    _shareUrl = null;
    _password = null;
    _passwordProtected = false;
    _otherShareCount = 0;
    _expiryOption = '30d';
    _includeLocation = true;
    _originalQuality = true;
    _error = null;
    _copied = false;
  }

  /// 打开/切换照片时加载分享状态。
  ///
  /// 打开面板不创建链接：已有仍有效的链接直接复用展示（令牌由后端解密回传，
  /// 可长期复制同一地址），没有链接时由用户点击创建。
  Future<void> _loadShareState() async {
    final photoId = widget.photo.id;
    setState(() {
      _creating = false;
      _saving = false;
      _error = null;
    });
    List<PhotoShareLink> shares;
    try {
      shares = await ref
          .read(photoCenterControllerProvider.notifier)
          .listPhotoShares(photoId);
    } on Exception {
      if (!mounted || photoId != widget.photo.id) return;
      setState(
        () => _error = AppLocalizations.of(context).photosShareLinkFailed,
      );
      return;
    }
    if (!mounted || photoId != widget.photo.id) return;
    final live =
        shares
            .where((share) => !share.isExpired && !share.isExhausted)
            .toList();
    final share = _pickEditableShare(live);
    setState(() {
      _share = share;
      _shareUrl = null;
      _otherShareCount = share == null ? live.length : live.length - 1;
      if (share != null) {
        _password = null;
        _passwordProtected = share.passwordProtected;
        _expiryOption = _expiryOptionFor(share.expiresAt);
        _includeLocation = share.includeLocation;
        _originalQuality = share.originalQuality;
      }
    });
    final token = share?.token;
    if (token == null || token.isEmpty) return;
    final shareUrl = await _buildShareUrl(token);
    if (!mounted || photoId != widget.photo.id) return;
    setState(() => _shareUrl = shareUrl);
  }

  /// 从仍有效的链接里挑面板编辑对象：带明文令牌的最新一条。
  ///
  /// 后端未回传令牌的历史链接无法展示地址，不作为编辑对象，只计入"另有"。
  PhotoShareLink? _pickEditableShare(List<PhotoShareLink> live) {
    PhotoShareLink? newest;
    for (final share in live) {
      if (share.token.isEmpty) continue;
      final created = share.createdAt;
      final newestCreated = newest?.createdAt;
      if (newest == null ||
          (created != null &&
              newestCreated != null &&
              created.isAfter(newestCreated))) {
        newest = share;
      }
    }
    return newest;
  }

  /// 由链接的过期时刻反推档位，把已有链接映射回有效期选择器。
  ///
  /// 档位是相对时长、落库是绝对时刻，只能按剩余时长归到最近的一档；
  /// 改档时会写入新的绝对时刻，因此不会累积跨档歧义。
  String _expiryOptionFor(DateTime? expiresAt) {
    if (expiresAt == null) return 'never';
    final remaining = expiresAt.difference(DateTime.now());
    if (remaining <= const Duration(days: 1)) return '1d';
    if (remaining <= const Duration(days: 7)) return '7d';
    return '30d';
  }

  /// 按当前设置创建链接。已有链接时设置改动直接写回，不进入此方法。
  Future<void> _createShare() async {
    final photoId = widget.photo.id;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final link = await ref
          .read(photoCenterControllerProvider.notifier)
          .createPhotoShare(
            photoId,
            password: _password,
            expiresAt: resolveShareExpiry(_expiryOption),
            includeLocation: _includeLocation,
            originalQuality: _originalQuality,
          );
      if (!mounted || photoId != widget.photo.id) return;
      final shareUrl = await _buildShareUrl(link.token);
      if (!mounted || photoId != widget.photo.id) return;
      setState(() {
        _share = link;
        _shareUrl = shareUrl;
        _password = null;
        _passwordProtected = link.passwordProtected;
        _creating = false;
      });
    } on Exception catch (error) {
      if (!mounted || photoId != widget.photo.id) return;
      setState(() {
        _creating = false;
        _error = describeShareError(error);
      });
    }
  }

  /// 把当前设置原地写回已有链接：令牌不变，已发出的地址改完仍可用。
  ///
  /// `password` 只在用户本次改了口令时传值（空串表示清除），其余情况传 null
  /// 保持原密码——服务端只存哈希，回读不到明文，跟着全量提交会抹掉提取码。
  /// 访问次数上限面板不编辑，按链接现值回填，避免被"整体替换"清零。
  /// 写回失败时把设置回滚到服务端状态，否则界面会显示一个并未生效的档位。
  Future<void> _applySettings({String? password}) async {
    final share = _share;
    if (share == null) return;
    final photoId = widget.photo.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final link = await ref
          .read(photoCenterControllerProvider.notifier)
          .updatePhotoShare(
            share.id,
            password: password,
            expiresAt: resolveShareExpiry(_expiryOption),
            maxAccessCount: share.maxAccessCount,
            includeLocation: _includeLocation,
            originalQuality: _originalQuality,
          );
      if (!mounted || photoId != widget.photo.id) return;
      setState(() {
        _share = link;
        _password = null;
        _passwordProtected = link.passwordProtected;
        _saving = false;
      });
    } on Exception catch (error) {
      if (!mounted || photoId != widget.photo.id) return;
      setState(() {
        _saving = false;
        _error = describeUpdateError(error);
        _syncSettingsFromShare();
      });
    }
  }

  void _syncSettingsFromShare() {
    final share = _share;
    if (share == null) return;
    _expiryOption = _expiryOptionFor(share.expiresAt);
    _includeLocation = share.includeLocation;
    _originalQuality = share.originalQuality;
    _password = null;
    _passwordProtected = share.passwordProtected;
  }

  /// 撤销当前链接。撤销后重新加载：另一条仍有效的链接会顶上编辑位。
  Future<void> _removeShare() async {
    final share = _share;
    if (share == null) return;
    final photoId = widget.photo.id;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .revokeAlbumShare(share.id);
    } on Exception catch (error) {
      if (!mounted || photoId != widget.photo.id) return;
      setState(() {
        _saving = false;
        _error = describeUpdateError(error);
      });
      return;
    }
    if (!mounted || photoId != widget.photo.id) return;
    await _loadShareState();
  }

  Future<void> _copyToClipboard({String? url}) async {
    final target = url ?? _shareUrl;
    if (target == null || target.isEmpty) return;
    final copied = await copyTextToClipboard(target);
    if (!mounted) return;
    if (!copied) {
      showOmniFeedback(
        context,
        AppLocalizations.of(context).clipboardCopyFailed,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    setState(() => _copied = true);
    _copyResetTimer?.cancel();
    _copyResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  /// 口令开关：已有链接时立即写回（关闭提交空串表示清除），
  /// 还没有链接时只暂存待创建的值。
  Future<void> _togglePassword(bool enable, AppLocalizations l10n) async {
    if (!enable) {
      if (!_passwordProtected) return;
      if (_share == null) {
        setState(() {
          _password = null;
          _passwordProtected = false;
        });
        return;
      }
      await _applySettings(password: '');
      return;
    }
    final password = await showFramePromptDialog(
      context,
      title: l10n.photosSharePasswordOption,
      hint: l10n.photosSharePasswordHint,
      obscureText: true,
      confirmLabel: l10n.coreConfirm,
    );
    if (!mounted || password == null || password.isEmpty) return;
    if (_share == null) {
      setState(() {
        _password = password;
        _passwordProtected = true;
      });
      return;
    }
    await _applySettings(password: password);
  }

  String describeShareError(Object error) {
    return AppLocalizations.of(context).photosShareLinkFailed;
  }

  /// 原地写回/撤销失败的文案：不能复用"创建失败"，否则用户以为链接没建成，
  /// 实际是设置没生效、旧地址仍然可用。
  String describeUpdateError(Object error) {
    return AppLocalizations.of(context).photosShareUpdateFailed;
  }

  /// 分享页为独立静态页（share.html，原生 JS 调公开 API），
  /// 不依赖 Flutter SPA 部署；链接用路径形态携带令牌，避免地址栏暴露查询参数。
  /// 指向 API 地址会命中受保护接口返回 401。
  /// 单照分享链接为 SPA hash 路由（/shared/photos/item/:token），基址取
  /// 服务器下发的对外 Web 地址；未配置时回退浏览器地址或 API origin
  ///（仅本机可用）。旧路径形态 /share/{token} 仅开发期后端托管页可用，
  /// 生产 nginx 与 SPA 路由均无该路径，已废弃。
  Future<String> _buildShareUrl(String token) async {
    final webBase = await ref.read(webShareBaseUrlResolverProvider).resolve();
    return '$webBase/#/shared/photos/item/$token';
  }

  /// 将状态变更封装为回调，供扩展中的构建方法触发重建。
  void _update(VoidCallback fn) {
    setState(fn);
  }

  DesktopSkin? get _shareSkin =>
      widget.desktopStyle ? DesktopSkin.of(context) : null;

  Color get _shareSecondaryText =>
      _shareSkin?.text2 ?? Colors.white.withValues(alpha: 0.75);

  Color get _shareMutedText =>
      _shareSkin?.text3 ?? Colors.white.withValues(alpha: 0.30);

  TextStyle _shareEyebrowStyle() =>
      widget.desktopStyle
          ? DesktopType.eyebrow(_shareMutedText)
          : TextStyle(
            color: _shareMutedText,
            fontSize: AppTypography.labelSmall,
            letterSpacing: 0.14,
          );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final location = widget.photo.locationDisplay(preferZh: preferZh);
    return PhotoPanelHost(
      visible: widget.visible,
      onClose: () => widget.onDone?.call(),
      width: widget.desktopStyle ? photoSharePanelWidth : photoInfoPanelWidth,
      desktopStyle: widget.desktopStyle,
      child: Container(
        decoration: photoPanelContainerDecoration(
          context,
          desktopStyle: widget.desktopStyle,
        ),
        child:
            widget.desktopStyle
                ? _buildDesktopPanel(l10n, location)
                : _buildMobilePanel(l10n, location),
      ),
    );
  }

  Widget _buildDesktopPanel(AppLocalizations l10n, String? location) {
    final skin = DesktopSkin.of(context);
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 18, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.photosShareEyebrow,
                        style: _shareEyebrowStyle(),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.photo.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.displaySm(skin.text),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                DesktopIconButton(
                  icon: Icons.close_rounded,
                  onPressed: widget.onDone,
                  tooltip: l10n.coreClose,
                  size: 28,
                  iconSize: 16,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: skin.line),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              child: _buildShareSections(l10n, location),
            ),
          ),
          Divider(height: 1, color: skin.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: DesktopButton(
              label: l10n.photosShareDone,
              onPressed: widget.onDone,
              variant: DesktopButtonVariant.soft,
              fullWidth: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobilePanel(AppLocalizations l10n, String? location) {
    final size = MediaQuery.sizeOf(context);
    final tabletModal = isMobileTabletModal(context);
    final hosted = MobileShellScope.isHosted(context);
    final tabletSideDrawer =
        hosted &&
        ResponsiveBreakpoints.isTabletViewport(size) &&
        isPhotoTabletSideDrawerLayout(size);

    final header = Padding(
      padding: EdgeInsets.fromLTRB(
        tabletSideDrawer ? 20 : 24,
        tabletSideDrawer ? 18 : 22,
        hosted ? 58 : 24,
        14,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hosted
                      ? l10n.photosShareEyebrow.toUpperCase()
                      : l10n.photosShareEyebrow,
                  style:
                      hosted
                          ? TextStyle(
                            color: context.env.accent,
                            fontSize: AppTypography.labelNano,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w700,
                          )
                          : _shareEyebrowStyle(),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.photo.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    color: Colors.white,
                    fontSize: AppTypography.titleLarge,
                    height: 1.18,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (!hosted) ...[
            const SizedBox(width: 12),
            MobileGlassIconButton(
              tooltip: l10n.coreClose,
              vector: OmniIcons.close,
              iconSize: 18,
              onPressed: widget.onDone ?? () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );

    final scrollBody = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        tabletSideDrawer ? 18 : 24,
        16,
        tabletSideDrawer ? 18 : 24,
        24,
      ),
      child: _buildShareSections(l10n, location),
    );

    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1, color: PhotosChromeColors.tabletDrawerDivider),
        Padding(
          padding: EdgeInsets.fromLTRB(
            tabletSideDrawer ? 18 : 24,
            12,
            tabletSideDrawer ? 18 : 24,
            16,
          ),
          child: SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: widget.onDone,
              style: TextButton.styleFrom(
                backgroundColor: PhotosChromeColors.tabletDrawerCardFill,
                foregroundColor: PhotosChromeColors.whiteEB,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(
                    color: PhotosChromeColors.tabletDrawerCardBorder,
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 11),
              ),
              child: Text(
                l10n.photosShareDone,
                style: const TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return SafeArea(
      top: false,
      bottom: !tabletModal && !tabletSideDrawer,
      child: Column(
        mainAxisSize: tabletSideDrawer ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const Divider(
            height: 1,
            color: PhotosChromeColors.tabletDrawerDivider,
          ),
          if (tabletSideDrawer)
            Expanded(child: scrollBody)
          else
            Flexible(child: scrollBody),
          footer,
        ],
      ),
    );
  }

  Widget _buildShareSections(AppLocalizations l10n, String? location) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildPreviewCard(location),
        const SizedBox(height: 24),
        _buildLinkSection(l10n),
        const SizedBox(height: 24),
        _buildShareToGrid(l10n),
        const SizedBox(height: 24),
        _buildSettings(l10n, location),
      ],
    );
  }

  Future<void> _openManageDialog() async {
    final photoId = widget.photo.id;
    final controller = ref.read(photoCenterControllerProvider.notifier);
    List<PhotoShareLink> shares = [];
    try {
      shares = await controller.listPhotoShares(photoId);
    } on Exception {
      // 管理入口加载失败时按空列表打开，可在对话框内重试撤销等操作
    }
    if (!mounted || photoId != widget.photo.id) return;
    final result = await showPhotoShareDialog(
      context,
      title: AppLocalizations.of(context).photosSharePhoto,
      shares: shares,
      onRevoke:
          (shareId) => ref
              .read(photoCenterControllerProvider.notifier)
              .revokeAlbumShare(shareId),
      onRevokeAll:
          () => ref
              .read(photoCenterControllerProvider.notifier)
              .revokeAllPhotoShares(photoId),
      shareUrlOf: (share) => _buildShareUrl(share.token),
    );
    if (!mounted || photoId != widget.photo.id) return;
    if (result == null) {
      // 对话框内可能已撤销或清空链接：重新加载，编辑位由剩余链接顶上。
      await _loadShareState();
      return;
    }
    // 在管理对话框里新建了链接（密码留空 = 显式创建无密码链接）：
    // 创建后重新加载，新链接按"最新一条"接管编辑位并自动复制地址。
    final (password, expiryOption) = result;
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .createPhotoShare(
            widget.photo.id,
            password: password.isEmpty ? null : password,
            expiresAt: resolveShareExpiry(expiryOption),
            includeLocation: _includeLocation,
            originalQuality: _originalQuality,
          );
    } on Exception {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _error = AppLocalizations.of(context).photosShareLinkFailed;
      });
      return;
    }
    if (!mounted) return;
    await _loadShareState();
    await _copyToClipboard();
  }

  Future<void> _shareViaSystem(AppLocalizations l10n) async {
    final url = _shareUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    final result = await photoShareChannel.shareLink(
      title: widget.photo.title,
      url: url,
    );
    if (!mounted) {
      return;
    }
    switch (result) {
      case PhotoShareChannelSuccess():
        return;
      case PhotoShareChannelUnsupported(:final reason):
        devLog('系统分享不可用，降级复制链接：$reason');
        await _copyToClipboard();
        if (!mounted) {
          return;
        }
        showOmniFeedback(
          context,
          l10n.photosShareWeChatCopiedFallback,
          severity: OmniFeedbackSeverity.success,
        );
      case PhotoShareChannelFailure(:final message):
        showOmniFeedback(context, message);
    }
  }

  void _showQrCode(AppLocalizations l10n) {
    final url = _shareUrl;
    if (!mounted) {
      return;
    }
    if (MobileShellScope.isHosted(context)) {
      _showHostedQrSheet(l10n, url);
      return;
    }
    showWorkstationDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(l10n.photosShareToQr),
            content:
                url == null || url.isEmpty
                    ? Text(l10n.photosShareLinkFailed)
                    // 固定宽度：QrImageView 内部 LayoutBuilder 不支持
                    // AlertDialog 的固有尺寸测量。
                    : SizedBox(
                      width: 260,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            color: Colors.white,
                            child: QrImageView(data: url, size: 192),
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            url,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontSize: AppTypography.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.coreConfirm),
              ),
            ],
          ),
    );
  }
}

/// 分享面板的分区 UI 构建方法。
extension _PhotoSharePanelBuilders on _PhotoSharePanelState {
  Widget _buildPreviewCard(String? location) {
    final cover = widget.photo.coverUrl;
    // 预览卡仅 130 高、宽度受面板约束：按实际显示宽度解码，
    // 避免小尺寸卡片触发全分辨率封面解码。
    final size = MediaQuery.sizeOf(context);
    final cardWidth =
        size.width < photoPanelCompactBreakpoint
            ? size.width
            : (widget.desktopStyle
                ? photoSharePanelWidth
                : photoInfoPanelWidth);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 130,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color:
                  widget.desktopStyle
                      ? _shareSkin!.raise
                      : Colors.white.withValues(alpha: 0.05),
            ),
            if (cover != null && cover.isNotEmpty)
              CachedNetworkImage(
                imageUrl: cover,
                cacheKey: widget.photo.coverCacheKey,
                memCacheWidth: thumbnailDecodeWidth(
                  cardWidth,
                  MediaQuery.devicePixelRatioOf(context),
                ),
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                errorWidget: (context, url, error) => const SizedBox.shrink(),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment(0, -0.4),
                  colors: [
                    Colors.black.withValues(alpha: 0.5),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            if (location != null)
              Positioned(
                left: 12,
                bottom: 8,
                child: Text(
                  location,
                  style: TextStyle(
                    color: _shareSecondaryText.withValues(alpha: 0.72),
                    fontSize:
                        widget.desktopStyle
                            ? DesktopType.sizeCaption
                            : AppTypography.labelSmall,
                    letterSpacing: 0.05,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.photosShareLinkEyebrow, style: _shareEyebrowStyle()),
        const SizedBox(height: 8),
        _buildLinkField(l10n),
        _buildSummaryRow(l10n),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize:
                  widget.desktopStyle
                      ? DesktopType.sizeCaptionPlus
                      : AppTypography.labelSmall,
            ),
          ),
        ],
        // 第二条及以后的链接只在摘要里计数，管理入口负责列出与撤销：
        // 面板始终只编辑一条，避免同一件事出现第二个编辑对象。
        if (_otherShareCount > 0) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _busy ? null : _openManageDialog,
              icon: Icon(
                Icons.tune_rounded,
                size: 16,
                color: _shareSecondaryText,
              ),
              label: Text(
                l10n.photosShareManage,
                style: TextStyle(
                  color: _shareSecondaryText,
                  fontSize:
                      widget.desktopStyle
                          ? DesktopType.sizeSmall
                          : AppTypography.labelSmall,
                  letterSpacing: 0.04,
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color:
                        widget.desktopStyle
                            ? _shareSkin!.line2
                            : Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 链接字段：地址在左、动作作为框内后缀，中间一条分隔线。
  ///
  /// 动作贴着它操作的对象，且"有链接/未创建"两态共用同一高度，面板上下
  /// 各区块因此不会在创建前后跳动。
  Widget _buildLinkField(AppLocalizations l10n) {
    final url = _shareUrl;
    final hasLink = _share != null && url != null;
    final copied = _copied && hasLink;
    return Container(
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color:
            widget.desktopStyle
                ? _shareSkin!.raise
                : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              widget.desktopStyle
                  ? _shareSkin!.line2
                  : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                url ?? l10n.photosShareNoLinkYet,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: hasLink ? _shareSecondaryText : _shareMutedText,
                  fontSize:
                      widget.desktopStyle
                          ? DesktopType.sizeSmall
                          : AppTypography.bodySmall,
                ),
              ),
            ),
          ),
          if (hasLink)
            Container(
              width: 1,
              height: 40,
              color:
                  widget.desktopStyle
                      ? _shareSkin!.line
                      : Colors.white.withValues(alpha: 0.08),
            ),
          TextButton(
            onPressed:
                _busy
                    ? null
                    : () => unawaited(
                      hasLink ? _copyToClipboard(url: url) : _createShare(),
                    ),
            style: TextButton.styleFrom(
              backgroundColor:
                  copied
                      ? (widget.desktopStyle
                          ? _shareSkin!.accentWash(0.16)
                          : SeverityColors.goodSoft)
                      : (widget.desktopStyle
                          ? _shareSkin!.raise2
                          : Colors.white.withValues(alpha: 0.06)),
              foregroundColor:
                  copied
                      ? (widget.desktopStyle
                          ? _shareSkin!.accent
                          : SeverityColors.good)
                      : _shareSecondaryText,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.zero,
              ),
              minimumSize: const Size(64, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              hasLink
                  ? (copied ? l10n.photosShareCopied : l10n.photosShareCopy)
                  : (_creating
                      ? l10n.photosShareCreating
                      : l10n.photosCreateLink),
              style: TextStyle(
                fontSize:
                    widget.desktopStyle
                        ? DesktopType.sizeSmall
                        : AppTypography.bodySmall,
                letterSpacing: 0.04,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 链接状态摘要行：有效期 · 提取码 · 访问量（还有其他链接时附计数），
  /// 右端放撤销。摘要让"这条链接现在是什么状态"不必打开管理就能读到。
  Widget _buildSummaryRow(AppLocalizations l10n) {
    final share = _share;
    if (share == null) {
      return const SizedBox.shrink();
    }
    final segments = <String>[
      _expirySummary(l10n, share),
      if (_passwordProtected) l10n.photosShareSummaryPassword,
      l10n.photosShareAccessCount(share.accessCount),
      if (_otherShareCount > 0)
        l10n.photosShareOtherLinksHint(_otherShareCount),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              segments.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _shareMutedText,
                fontSize:
                    widget.desktopStyle
                        ? DesktopType.sizeCaption
                        : AppTypography.labelSmall,
              ),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => unawaited(_removeShare()),
            style: TextButton.styleFrom(
              foregroundColor: _shareMutedText,
              minimumSize: const Size(0, 20),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              l10n.coreDelete,
              style: TextStyle(
                fontSize:
                    widget.desktopStyle
                        ? DesktopType.sizeCaption
                        : AppTypography.labelSmall,
                letterSpacing: 0.04,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 有效期摘要文案，与"管理已有链接"对话框保持同一措辞。
  String _expirySummary(AppLocalizations l10n, PhotoShareLink share) {
    if (share.isExpired) {
      return l10n.photosShareLinkExpired;
    }
    final expiresAt = share.expiresAt;
    if (expiresAt == null) {
      return l10n.photosShareLinkNoExpiry;
    }
    final month = expiresAt.month.toString().padLeft(2, '0');
    final day = expiresAt.day.toString().padLeft(2, '0');
    return l10n.photosShareLinkExpiresOn('${expiresAt.year}-$month-$day');
  }

  Widget _buildShareToGrid(AppLocalizations l10n) {
    // 移动端：系统分享入口（可选微信）+ 复制；桌面/Web：二维码 + 复制。
    final showSystemShare = photoShareChannel.supportsSystemShare;
    final targets = <(Color, IconData, String, VoidCallback)>[
      if (showSystemShare)
        (
          ShareBrandColors.wechat,
          Icons.chat_bubble_rounded,
          l10n.photosShareToWeChat,
          () => unawaited(_shareViaSystem(l10n)),
        ),
      (
        ShareBrandColors.systemBlue,
        Icons.link_rounded,
        l10n.photosShareCopy,
        () => unawaited(_copyToClipboard()),
      ),
      if (!showSystemShare)
        (
          ShareBrandColors.systemGray,
          Icons.qr_code_2_rounded,
          l10n.photosShareToQr,
          () => _showQrCode(l10n),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.photosShareToEyebrow, style: _shareEyebrowStyle()),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < targets.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _buildShareTarget(
                  targets[i].$1,
                  targets[i].$2,
                  targets[i].$3,
                  targets[i].$4,
                  enabled: _shareUrl != null,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildShareTarget(
    Color color,
    IconData icon,
    String label,
    VoidCallback onTap, {
    required bool enabled,
  }) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color:
                widget.desktopStyle
                    ? _shareSkin!.raise
                    : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  widget.desktopStyle
                      ? _shareSkin!.line
                      : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: enabled ? color : color.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: _shareMutedText,
                  fontSize:
                      widget.desktopStyle
                          ? DesktopType.sizeCaption
                          : AppTypography.labelSmall,
                  letterSpacing: 0.04,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 链接设置：任一改动都即时写回已有链接，尚未创建时作为创建参数暂存。
  Widget _buildSettings(AppLocalizations l10n, String? location) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.photosShareSettingsEyebrow, style: _shareEyebrowStyle()),
        const SizedBox(height: 12),
        _ShareExpiryChips(
          value: _expiryOption,
          enabled: !_busy,
          desktopStyle: widget.desktopStyle,
          onSelected: (value) {
            if (value == _expiryOption) return;
            _update(() => _expiryOption = value);
            unawaited(_applySettings());
          },
        ),
        const SizedBox(height: 8),
        _ShareToggleRow(
          label: l10n.photosSharePasswordOption,
          sublabel:
              _passwordProtected
                  ? l10n.photosSharePasswordOn
                  : l10n.photosSharePasswordNone,
          value: _passwordProtected,
          enabled: !_busy,
          desktopStyle: widget.desktopStyle,
          onChanged: (on) => unawaited(_togglePassword(on, l10n)),
        ),
        const SizedBox(height: 8),
        _ShareToggleRow(
          label: l10n.photosShareOptionLocation,
          sublabel: location ?? '—',
          value: _includeLocation,
          enabled: !_busy,
          desktopStyle: widget.desktopStyle,
          onChanged: (v) {
            if (v == _includeLocation) return;
            _update(() {
              _includeLocation = v;
              // 原图与实况视频内嵌 EXIF 坐标：关闭位置时不得再下发原图。
              if (!v) {
                _originalQuality = false;
              }
            });
            unawaited(_applySettings());
          },
        ),
        if (!_includeLocation)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 2),
            child: Text(
              l10n.photosShareLocationHidesOriginal,
              style: TextStyle(
                color: _shareSecondaryText,
                fontSize:
                    widget.desktopStyle
                        ? DesktopType.sizeCaptionPlus
                        : AppTypography.labelSmall,
                height: 1.3,
              ),
            ),
          ),
        const SizedBox(height: 8),
        _ShareToggleRow(
          label: l10n.photosShareOptionOriginal,
          sublabel: l10n.photosShareOptionOriginalFull,
          value: _originalQuality,
          enabled: !_busy && _includeLocation,
          desktopStyle: widget.desktopStyle,
          onChanged: (v) {
            if (v == _originalQuality) return;
            _update(() => _originalQuality = v);
            unawaited(_applySettings());
          },
        ),
      ],
    );
  }

  void _showHostedQrSheet(AppLocalizations l10n, String? url) {
    final ambience = MobileSheetAmbience.capture(context);
    showMobileModalSheet<void>(
      context: context,
      backgroundColor: context.env.sheetSolid,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (_) => MobileSheetSemantics(
            child: ambience.wrap(
              Builder(
                builder: (ctx) {
                  final env = ctx.env;
                  return SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const MobileSheetDragHandle(
                            topMargin: 0,
                            bottomMargin: 8,
                          ),
                          MobileSheetTitleBar(
                            title: l10n.photosShareToQr,
                            padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                          ),
                          if (url == null || url.isEmpty)
                            Text(
                              l10n.photosShareLinkFailed,
                              style: TextStyle(color: env.inkMuted),
                            )
                          else ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                // polarity-stable: 二维码扫描底必须纯白以保证识别率。
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: QrImageView(data: url, size: 192),
                            ),
                            const SizedBox(height: 12),
                            SelectableText(
                              url,
                              style: TextStyle(
                                color: env.inkMuted,
                                fontSize: AppTypography.bodySmall,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: Text(l10n.coreConfirm),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
    );
  }
}

/// 分享设置的行控件。
///
/// 有效期档位用胶囊单选：四档是有限且全部的取值，平铺出来一眼看得到边界，
/// 不需要下拉再展开一次。
class _ShareExpiryChips extends StatelessWidget {
  const _ShareExpiryChips({
    required this.value,
    required this.enabled,
    required this.onSelected,
    this.desktopStyle = false,
  });

  final String value;
  final bool enabled;
  final ValueChanged<String> onSelected;
  final bool desktopStyle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = <(String, String)>[
      ('1d', l10n.photosShareExpiry1d),
      ('7d', l10n.photosShareExpiry7d),
      ('30d', l10n.photosShareExpiry30d),
      ('never', l10n.photosShareExpiryNever),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.photosShareExpiryOption,
          style:
              desktopStyle
                  ? DesktopType.body(DesktopSkin.of(context).text)
                  : TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.bodySmall,
                  ),
        ),
        const SizedBox(height: 8),
        // 用 Wrap 而非等分 Row：英文档名长短不一，等分宽度会让最长一档被截断。
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in entries)
              _ShareExpiryChip(
                label: entry.$2,
                selected: entry.$1 == value,
                enabled: enabled,
                desktopStyle: desktopStyle,
                onTap: () => onSelected(entry.$1),
              ),
          ],
        ),
      ],
    );
  }
}

class _ShareExpiryChip extends StatelessWidget {
  const _ShareExpiryChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.desktopStyle = false,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final bool desktopStyle;

  @override
  Widget build(BuildContext context) {
    final skin = desktopStyle ? DesktopSkin.of(context) : null;
    final env = context.env;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color:
            selected
                ? (desktopStyle
                    ? skin!.accentWash(0.14)
                    : env.accent.withValues(alpha: 0.16))
                : (desktopStyle ? skin!.raise : env.surfaceTint),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color:
                selected
                    ? (desktopStyle
                        ? skin!.accent.withValues(alpha: 0.72)
                        : env.accent.withValues(alpha: 0.65))
                    : (desktopStyle ? skin!.line : env.line10),
          ),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                color:
                    !enabled
                        ? (desktopStyle ? skin!.text3 : env.inkFaint)
                        : selected
                        ? (desktopStyle ? skin!.accent : env.accentInk)
                        : (desktopStyle ? skin!.text2 : env.inkMuted),
                fontSize:
                    desktopStyle
                        ? DesktopType.sizeCaption
                        : AppTypography.labelSmall,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 胶囊滑块表达开关状态；桌面开态取当前主题强调色，移动端保留原语义色。
class _ShareToggleRow extends StatelessWidget {
  const _ShareToggleRow({
    required this.label,
    required this.sublabel,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.desktopStyle = false,
  });

  final String label;
  final String sublabel;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;
  final bool desktopStyle;

  @override
  Widget build(BuildContext context) {
    final skin = desktopStyle ? DesktopSkin.of(context) : null;
    return Semantics(
      button: true,
      toggled: value,
      label: label,
      child: GestureDetector(
        onTap: enabled ? () => onChanged(!value) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          alwaysIncludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color:
                  desktopStyle
                      ? skin!.raise
                      : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    desktopStyle
                        ? skin!.line
                        : Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color:
                              desktopStyle
                                  ? skin!.text
                                  : Colors.white.withValues(alpha: 0.75),
                          fontSize:
                              desktopStyle
                                  ? DesktopType.sizeBody
                                  : AppTypography.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        sublabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color:
                              desktopStyle
                                  ? skin!.text3
                                  : Colors.white.withValues(alpha: 0.30),
                          fontSize:
                              desktopStyle
                                  ? DesktopType.sizeCaption
                                  : AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: MotionToken.reduced(
                    context,
                    const Duration(milliseconds: 250),
                  ),
                  width: 36,
                  height: 22,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color:
                        value
                            ? (desktopStyle
                                ? skin!.accentWash(0.20)
                                : SeverityColors.goodFaint)
                            : (desktopStyle
                                ? skin!.raise3
                                : Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: AnimatedAlign(
                    duration: MotionToken.reduced(
                      context,
                      const Duration(milliseconds: 250),
                    ),
                    curve: Curves.easeOutCubic,
                    alignment:
                        value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 18,
                      height: 18,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color:
                            desktopStyle && !skin!.isDark
                                ? skin.panelSolid
                                : Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: PhotosChromeColors.shadow66,
                            blurRadius: 3,
                          ),
                        ],
                      ),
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
