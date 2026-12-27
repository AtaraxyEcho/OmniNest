import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/residual_chrome_colors.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 行内代码相对正文的字号倍率。
const double readerCodeFontScale = 0.9;

/// 行内小标题相对正文的字号倍率。
const double readerHeadingSpanScale = 1.15;

/// 上标/下标相对正文的字号倍率。
const double readerScriptSpanScale = 0.75;

/// 根据 [ReaderInlineSpan] 的样式属性构建 [TextStyle]。
///
/// 供分页引擎与渲染侧复用，确保测量与渲染的样式完全一致。
/// 不在行内 span 上硬编码 `height`：由父级 `TextSpan`（`bodyStyleWith` / `blockquoteStyle`）
/// 统一携带行高倍率与 `leadingDistribution: even`，避免子 span 把原书 `lineHeightScale` 覆写回默认行距。
TextStyle readerSpanStyle(ReaderInlineSpan span, ReaderViewSettings settings) {
  final bookScale =
      settings.followBookTypesetting ? (span.bookFontSizeScale ?? 1.0) : 1.0;
  final baseSize = settings.fontSize * bookScale;
  final fontSize =
      span.isCode
          ? baseSize * readerCodeFontScale
          : span.isHeading
          ? baseSize * readerHeadingSpanScale
          : span.isSuperscript || span.isSubscript
          ? baseSize * readerScriptSpanScale
          : baseSize;
  final effectiveBold =
      span.isBold ||
      (settings.followBookTypesetting && (span.bookBold ?? false));
  final effectiveItalic =
      span.isItalic ||
      (settings.followBookTypesetting && (span.bookItalic ?? false));
  return TextStyle(
    fontFamily:
        span.isCode ? AppTypography.monoFamily : settings.resolvedFontFamily,
    fontFamilyFallback:
        span.isCode
            ? AppTypography.monoFamilyFallback
            : settings.resolvedFontFamilyFallback,
    fontSize: fontSize,
    letterSpacing: fontSize * ReaderViewSettings.bodyLetterSpacingScale,
    fontWeight: effectiveBold ? FontWeight.w700 : FontWeight.w400,
    fontStyle: effectiveItalic ? FontStyle.italic : FontStyle.normal,
    color: settings.onSurfaceColor.withValues(alpha: 0.92),
    decoration: TextDecoration.combine([
      if (span.isDeleted) TextDecoration.lineThrough,
      if (span.isUnderlined) TextDecoration.underline,
    ]),
    decorationColor: settings.onSurfaceColor.withValues(alpha: 0.92),
    backgroundColor:
        span.isMarked
            ? ReaderGeneratedCoverColors.highlightTint.withValues(alpha: 0.30)
            : null,
    fontFeatures: [
      if (span.isSuperscript) const FontFeature.superscripts(),
      if (span.isSubscript) const FontFeature.subscripts(),
    ],
  );
}
