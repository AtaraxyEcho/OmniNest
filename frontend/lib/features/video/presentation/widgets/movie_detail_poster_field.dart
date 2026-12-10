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

/// 移动端影视海报预览、上传图片、外链输入与清空控件。
class VideoPosterPickerSection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final url = urlController.text.trim();
    final hasAny =
        pickedPoster != null ||
        (!cleared && (url.isNotEmpty || (previewUrl ?? '').trim().isNotEmpty));

    Widget preview;
    if (pickedPoster != null) {
      preview = Image.memory(pickedPoster!.bytes, fit: BoxFit.cover);
    } else if (cleared) {
      preview = ColoredBox(
        color: env.surfaceRaised,
        child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 28),
      );
    } else if (url.isNotEmpty) {
      preview = MoviePosterImage(
        imageUrl: url,
        fallback: ColoredBox(
          color: env.surfaceRaised,
          child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 28),
        ),
      );
    } else {
      preview = MoviePosterImage(
        imageUrl: previewUrl,
        cacheKey: cacheKey,
        fallback: ColoredBox(
          color: env.surfaceRaised,
          child: Icon(Icons.movie_outlined, color: env.inkMuted, size: 28),
        ),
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
            onTap: (enabled && !picking) ? onPick : null,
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
                  if (enabled)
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
                      onPressed: (enabled && !picking) ? onPick : null,
                      icon: Icon(
                        Icons.upload_rounded,
                        size: 16,
                        color: env.accentInk,
                      ),
                      label: Text(
                        picking ? '…' : l10n.envSheetUpload,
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
                        onPressed: enabled ? onClear : null,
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
                  controller: urlController,
                  label: l10n.videoMetaFieldPosterUrl,
                  hintText: 'https://...',
                  errorText: posterError,
                  onChanged: onUrlChanged,
                ),
              ],
            ),
          ),
        ],
      ),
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
