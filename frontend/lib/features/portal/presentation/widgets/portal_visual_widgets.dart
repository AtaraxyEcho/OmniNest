import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/smoke_glass_colors.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/reader/reader_cover_ui.dart';

part 'portal_visual_surfaces.dart';

class PortalVisualPalette {
  const PortalVisualPalette({
    required this.background,
    required this.surface,
    required this.surfaceStrong,
    required this.clearStructuralSurfaces,
    required this.lightweightSurfaceAlpha,
    required this.structuralAlphaCeiling,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentAlt,
    required this.glow,
  });

  final Color background;
  final Color surface;
  final Color surfaceStrong;
  final bool clearStructuralSurfaces;
  final double lightweightSurfaceAlpha;
  final double? structuralAlphaCeiling;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentAlt;
  final Color glow;

  /// 返回结构面板填充色，浅色透明模式仅保留边框和阴影。
  Color structuralSurface({double? alpha}) {
    if (clearStructuralSurfaces) {
      return Colors.transparent;
    }
    return alpha == null
        ? surface
        : surface.withValues(alpha: _resolveStructuralAlpha(alpha));
  }

  /// 返回强调控件填充色，浅色透明模式不叠加任何染色层。
  Color structuralStrongSurface({double? alpha}) {
    if (clearStructuralSurfaces) {
      return Colors.transparent;
    }
    return alpha == null
        ? surfaceStrong
        : surfaceStrong.withValues(alpha: _resolveStructuralAlpha(alpha));
  }

  double _resolveStructuralAlpha(double requested) {
    final ceiling = structuralAlphaCeiling;
    if (ceiling == null || requested <= ceiling) {
      return requested;
    }
    return ceiling;
  }

  static PortalVisualPalette of(
    BuildContext context, {
    bool backdropActive = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (scheme.brightness == Brightness.light && backdropActive) {
      return const PortalVisualPalette(
        background: Colors.transparent,
        surface: PortalBackdropGlassColors.surface,
        surfaceStrong: PortalBackdropGlassColors.surfaceStrong,
        clearStructuralSurfaces: false,
        lightweightSurfaceAlpha: 0.18,
        structuralAlphaCeiling: 0.46,
        text: SmokeGlassColors.text,
        muted: PortalBackdropGlassColors.muted,
        accent: SmokeGlassColors.accent,
        accentAlt: SmokeGlassColors.accentAlt,
        glow: SmokeGlassColors.glow,
      );
    }
    if (scheme.brightness == Brightness.light) {
      final background =
          Color.lerp(scheme.surface, scheme.primaryContainer, 0.06)!;
      final surface =
          Color.lerp(scheme.surfaceContainer, scheme.primaryContainer, 0.12)!;
      final surfaceStrong =
          Color.lerp(
            scheme.surfaceContainerHigh,
            scheme.secondaryContainer,
            0.08,
          )!;
      return PortalVisualPalette(
        background: background,
        surface: surface.withValues(alpha: 0.48),
        surfaceStrong: surfaceStrong.withValues(alpha: 0.62),
        clearStructuralSurfaces: true,
        lightweightSurfaceAlpha: 0,
        structuralAlphaCeiling: 0,
        text: scheme.onSurface,
        muted: scheme.onSurfaceVariant,
        accent: scheme.primary,
        accentAlt: scheme.tertiary,
        glow: scheme.primary.withValues(alpha: 0.16),
      );
    }
    if (!backdropActive) {
      // 深色无壁纸时回落常规暗色表面，避免烟熏玻璃色板压暗整个舞台。
      final background =
          Color.lerp(scheme.surface, scheme.primaryContainer, 0.04)!;
      final surface =
          Color.lerp(scheme.surfaceContainer, scheme.primaryContainer, 0.08)!;
      final surfaceStrong =
          Color.lerp(
            scheme.surfaceContainerHigh,
            scheme.secondaryContainer,
            0.05,
          )!;
      return PortalVisualPalette(
        background: background,
        surface: surface,
        surfaceStrong: surfaceStrong,
        clearStructuralSurfaces: false,
        lightweightSurfaceAlpha: 0.18,
        structuralAlphaCeiling: null,
        text: scheme.onSurface,
        muted: scheme.onSurfaceVariant,
        accent: scheme.primary,
        accentAlt: scheme.tertiary,
        glow: scheme.primary.withValues(alpha: 0.16),
      );
    }
    return const PortalVisualPalette(
      background: SmokeGlassColors.background,
      surface: SmokeGlassColors.surface,
      surfaceStrong: SmokeGlassColors.surfaceStrong,
      clearStructuralSurfaces: false,
      lightweightSurfaceAlpha: 0.36,
      structuralAlphaCeiling: null,
      text: SmokeGlassColors.text,
      muted: SmokeGlassColors.muted,
      accent: SmokeGlassColors.accent,
      accentAlt: SmokeGlassColors.accentAlt,
      glow: SmokeGlassColors.glow,
    );
  }
}
