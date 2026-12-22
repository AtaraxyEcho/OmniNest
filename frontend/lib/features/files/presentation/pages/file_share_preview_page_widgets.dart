part of 'file_share_preview_page.dart';

class _SharePhotoBackdrop extends StatelessWidget {
  const _SharePhotoBackdrop({required this.child});

  final Widget child;
  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  env.stage.withValues(alpha: 0.28),
                  env.stage.withValues(alpha: 0.92),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 密码输入提示。
class _PasswordPrompt extends StatefulWidget {
  const _PasswordPrompt({
    required this.onSubmit,
    this.initialPassword,
    this.errorText,
  });

  final ValueChanged<String> onSubmit;
  final String? initialPassword;

  /// 提取码被拒绝时的提示文案，为空表示首次要求输入。
  final String? errorText;

  @override
  State<_PasswordPrompt> createState() => _PasswordPromptState();
}

class _PasswordPromptState extends State<_PasswordPrompt> {
  late final TextEditingController _controller;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPassword);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobileLike = MediaQuery.sizeOf(context).width < 1200;
    final env = context.env;
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color:
              isMobileLike
                  ? env.sheetSolid
                  : context.filesColors.surfaceContainerHighest,
          borderRadius:
              isMobileLike ? BorderRadius.circular(24) : BorderRadius.zero,
          border: isMobileLike ? Border.all(color: env.line10) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMobileLike)
              const MobileLoginBrandMark(size: 48)
            else
              Icon(
                Icons.lock_outline_rounded,
                color: context.filesColors.primary,
                size: 48,
              ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).filesPasswordAccess,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: isMobileLike ? AppTypography.serifFamily : null,
                fontFamilyFallback:
                    isMobileLike ? AppTypography.serifFamilyFallback : null,
                color: isMobileLike ? env.ink : context.filesColors.onSurface,
                fontSize:
                    isMobileLike
                        ? AppTypography.headlineSection
                        : AppTypography.titleMedium,
                fontWeight: isMobileLike ? FontWeight.w400 : FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).filesEnterSharePassword,
              style: TextStyle(
                color: context.filesColors.onSurfaceVariant,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              obscureText: _obscure,
              autofocus: widget.initialPassword == null,
              style: TextStyle(color: context.filesColors.onSurface),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).filesEnterPassword,
                errorText:
                    widget.errorText == null
                        ? null
                        : AppLocalizations.of(context).messageForErrorCode(
                          widget.errorText!,
                          fallback: widget.errorText,
                        ),
                hintStyle: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
                prefixIcon: const Icon(Icons.key_rounded, size: 18),
                suffixIcon: IconButton(
                  tooltip:
                      _obscure
                          ? AppLocalizations.of(context).coreShowPassword
                          : AppLocalizations.of(context).coreHidePassword,
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.zero),
              ),
              onSubmitted: (v) {
                if (v.isNotEmpty) widget.onSubmit(v);
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final text = _controller.text.trim();
                  if (text.isNotEmpty) widget.onSubmit(text);
                },
                child: Text(AppLocalizations.of(context).filesAccess),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 保存到"我的文件"的主操作按钮；文件态与文件夹态共用一份，
/// 避免同一页面出现两处内联转圈。
class _SaveToMyFilesButton extends StatelessWidget {
  const _SaveToMyFilesButton({
    required this.saving,
    required this.onAccept,
    this.label,
  });

  final bool saving;
  final VoidCallback onAccept;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: saving ? null : onAccept,
        icon:
            saving
                ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : const Icon(Icons.save_alt),
        label: Text(label ?? AppLocalizations.of(context).filesSaveToMyFiles),
      ),
    );
  }
}

/// 预览卡片内容。
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    required this.saving,
    required this.onAccept,
    required this.onDownload,
  });

  final SharePreviewSuccess preview;
  final bool saving;
  final VoidCallback onAccept;

  /// 免登录直接下载：没有系统账号的外部访客也能拿到文件。
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final env = compact ? context.env : null;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: BoxConstraints(maxWidth: compact ? 420 : 436),
        padding: EdgeInsets.all(compact ? 24 : 32),
        // 手机端对齐原型 ShareScreen（r24 柔和卡片 + 衬线标题），桌面端保留工位极简描边。
        decoration: BoxDecoration(
          color:
              compact
                  ? (solidSurface ? env!.surfaceGlass : env!.sheetSolid)
                  : context.filesColors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(compact ? 24 : 0),
          border: Border.all(
            color: compact ? env!.line12 : context.filesColors.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 文件图标
            Container(
              width: compact ? 64 : 72,
              height: compact ? 64 : 72,
              decoration: BoxDecoration(
                color:
                    compact
                        ? env!.settingIconBg
                        : Theme.of(
                          context,
                        ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(compact ? 18 : 0),
              ),
              child: Icon(
                _fileIcon(preview.mimeType, preview.resourceType),
                size: compact ? 30 : 36,
                color:
                    compact
                        ? (env!.brightness == Brightness.light
                            ? env.accentInk
                            : env.accent)
                        : context.filesColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            // 文件名
            Text(
              preview.fileName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: compact ? AppTypography.serifFamily : null,
                fontFamilyFallback:
                    compact ? AppTypography.serifFamilyFallback : null,
                fontSize:
                    compact
                        ? AppTypography.headlineSmall
                        : AppTypography.titleLarge,
                fontWeight: compact ? FontWeight.w400 : FontWeight.w700,
                color: compact ? env!.ink : context.filesColors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            // 文件信息
            Text(
              _formatSize(preview.sizeBytes),
              style: TextStyle(
                fontSize: AppTypography.bodyLarge,
                color:
                    compact
                        ? env!.inkMuted
                        : context.filesColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            if (preview.allowDownloads) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: saving ? null : onDownload,
                  style:
                      compact
                          ? OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: env!.ink,
                            side: BorderSide(color: env.line15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          )
                          : null,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(AppLocalizations.of(context).filesDownload),
                ),
              ),
              const SizedBox(height: 12),
              _SaveToMyFilesButton(saving: saving, onAccept: onAccept),
            ] else
              Text(
                AppLocalizations.of(context).filesDownloadsDisabled,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color:
                      compact
                          ? env!.inkMuted
                          : context.filesColors.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Powered by OmniNest',
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color:
                    compact
                        ? env!.inkFaint
                        : Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _fileIcon(String? mimeType, String resourceType) {
    if (resourceType == 'FOLDER') return Icons.folder_rounded;
    if (mimeType == null) return Icons.insert_drive_file_outlined;
    if (mimeType.startsWith('image/')) return Icons.image_outlined;
    if (mimeType.startsWith('video/')) return Icons.movie_outlined;
    if (mimeType.startsWith('audio/')) return Icons.music_note_outlined;
    if (mimeType.contains('pdf')) return Icons.picture_as_pdf_outlined;
    if (mimeType.contains('zip') || mimeType.contains('archive')) {
      return Icons.archive_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  String _formatSize(int bytes) => formatFileSize(bytes);
}

/// 访客进入分享子树的路径节点，只保留标识与目录名。
class _ShareFolderCrumb {
  const _ShareFolderCrumb(this.id, this.name);

  final String id;
  final String name;
}
