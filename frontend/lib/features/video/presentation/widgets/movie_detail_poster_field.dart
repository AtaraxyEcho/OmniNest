import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';

/// 本地选中的影视海报快照（供影片与剧集元数据编辑弹窗共用）。
class PickedVideoPoster {
  const PickedVideoPoster({required this.bytes, required this.fileName});

  final Uint8List bytes;
  final String fileName;
}

/// 移动端/平板端影视海报预览、上传图片、外链输入与清空控件。
///
/// 在平板双栏弹窗左侧窄栏（`<= 260dp`）自动切换为纵向堆叠布局（全幅 2:3 大海报 +
/// 全宽上传/链接/移除操作钮），彻底消除横向挤占导致按钮折行与 URL 框被压缩的问题；
/// 手机单栏抽屉保持紧凑左图右控排布。
class VideoPosterPickerSection extends StatefulWidget {
  const VideoPosterPickerSection({
    required this.previewUrl,
    required this.cacheKey,
    required this.pickedPoster,
    required this.cleared,
    required this.picking,
    required this.enabled,
    required this.urlController,
    required this.posterError,
    required this.onPick,
    required this.onClear,
    required this.onUrlChanged,
    super.key,
  });

  final String? previewUrl;
  final String cacheKey;
  final PickedVideoPoster? pickedPoster;
  final bool cleared;
  final bool picking;
  final bool enabled;
  final TextEditingController urlController;
  final String? posterError;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final ValueChanged<String> onUrlChanged;

  @override
  State<VideoPosterPickerSection> createState() =>
      _VideoPosterPickerSectionState();
}

class _VideoPosterPickerSectionState extends State<VideoPosterPickerSection> {
  late bool _showUrlInput =
      widget.urlController.text.trim().isNotEmpty || widget.posterError != null;

  @override
  void didUpdateWidget(covariant VideoPosterPickerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.posterError != null && !_showUrlInput) {
      _showUrlInput = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final url = widget.urlController.text.trim();
    final hasAny =
        widget.pickedPoster != null ||
        (!widget.cleared &&
            (url.isNotEmpty || (widget.previewUrl ?? '').trim().isNotEmpty));

    Widget preview;
    if (widget.pickedPoster != null) {
      preview = Image.memory(widget.pickedPoster!.bytes, fit: BoxFit.cover);
    } else if (widget.cleared) {
      preview = ColoredBox(
        color: env.surfaceRaised,
        child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 32),
      );
    } else if (url.isNotEmpty) {
      preview = MoviePosterImage(
        imageUrl: url,
        fallback: ColoredBox(
          color: env.surfaceRaised,
          child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 32),
        ),
      );
    } else {
      preview = MoviePosterImage(
        imageUrl: widget.previewUrl,
        cacheKey: widget.cacheKey,
        fallback: ColoredBox(
          color: env.surfaceRaised,
          child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 32),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth <= 260;
        if (stacked) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onTap:
                    (widget.enabled && !widget.picking) ? widget.onPick : null,
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: env.line12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.24),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        preview,
                        if (widget.enabled)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(10, 22, 10, 9),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.72),
                                  ],
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.camera_alt_outlined,
                                    size: 13,
                                    color: MobileEnvPalette.dark.ink,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    l10n.envSheetUpload,
                                    style: TextStyle(
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w600,
                                      color: MobileEnvPalette.dark.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed:
                    (widget.enabled && !widget.picking) ? widget.onPick : null,
                icon: Icon(
                  Icons.upload_rounded,
                  size: 16,
                  color: env.accentInk,
                ),
                label: Text(
                  widget.picking ? '…' : l10n.envSheetUpload,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: env.surfaceTint,
                  minimumSize: const Size.fromHeight(40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: env.line12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed:
                    widget.enabled
                        ? () => setState(() => _showUrlInput = !_showUrlInput)
                        : null,
                icon: Icon(
                  Icons.link_rounded,
                  size: 16,
                  color: _showUrlInput ? env.accentInk : env.inkMuted,
                ),
                label: Text(
                  l10n.videoMetaFieldPosterUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: _showUrlInput ? env.accentInk : env.ink,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: env.ink,
                  minimumSize: const Size.fromHeight(40),
                  side: BorderSide(
                    color: _showUrlInput ? env.accentInk : env.line12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_showUrlInput) ...[
                const SizedBox(height: 10),
                VideoMetadataSheetField(
                  controller: widget.urlController,
                  label: l10n.videoMetaFieldPosterUrl,
                  hintText: 'https://...',
                  errorText: widget.posterError,
                  onChanged: widget.onUrlChanged,
                ),
              ],
              if (hasAny) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: widget.enabled ? widget.onClear : null,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(36),
                  ),
                  child: Text(
                    l10n.musicCoverRemove,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.statusDanger,
                    ),
                  ),
                ),
              ],
            ],
          );
        }

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: env.surfaceGlass,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: env.line10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap:
                    (widget.enabled && !widget.picking) ? widget.onPick : null,
                child: Container(
                  width: 84,
                  height: 124,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: env.line12),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      preview,
                      if (widget.enabled)
                        Positioned(
                          right: 5,
                          bottom: 5,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.64),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 13,
                              color: MobileEnvPalette.dark.ink,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed:
                              (widget.enabled && !widget.picking)
                                  ? widget.onPick
                                  : null,
                          icon: Icon(
                            Icons.upload_rounded,
                            size: 16,
                            color: env.accentInk,
                          ),
                          label: Text(
                            widget.picking ? '…' : l10n.envSheetUpload,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: env.ink,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: env.surfaceRaised,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: env.line12),
                            ),
                          ),
                        ),
                        if (hasAny)
                          TextButton(
                            onPressed: widget.enabled ? widget.onClear : null,
                            child: Text(
                              l10n.musicCoverRemove,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: env.statusDanger,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    VideoMetadataSheetField(
                      controller: widget.urlController,
                      label: l10n.videoMetaFieldPosterUrl,
                      hintText: 'https://...',
                      errorText: widget.posterError,
                      onChanged: widget.onUrlChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 影视元数据表单使用的统一 Living Glass 输入框（对齐原型 `MField`：大写眉标置顶 + 扁平输入框）。
class VideoMetadataSheetField extends StatelessWidget {
  const VideoMetadataSheetField({
    required this.controller,
    required this.label,
    this.hintText,
    this.errorText,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final String? errorText;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.labelNano,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w700,
              color: env.groupLabelInk,
            ),
          ),
        ),
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          cursorColor: env.accentInk,
          style: TextStyle(fontSize: AppTypography.bodyMedium, color: env.ink),
          decoration: InputDecoration(
            hintText: hintText,
            errorText: errorText,
            counterText: '',
            isDense: true,
            filled: true,
            fillColor: env.surfaceTint,
            hintStyle: TextStyle(
              fontSize: AppTypography.bodySmall,
              color: env.ink40,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.line10),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.line10),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.accentInk),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }
}
