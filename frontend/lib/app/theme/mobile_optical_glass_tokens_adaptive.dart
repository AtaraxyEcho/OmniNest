part of 'mobile_optical_glass_tokens.dart';

/// 光学玻璃在实底模式与「浅色玻璃压在暗色壁纸」时的自适配衍生令牌
/// （对齐 `mobile/chrome.css:7-65` & `mobile/refglass.css:274-312`）。
MobileOpticalGlassTokens _resolveMobileOpticalTokens(
  Brightness brightness, {
  required bool lightOnDarkBackdrop,
  required bool solid,
}) {
  if (solid) {
    return brightness == Brightness.light
        ? _lightSolidTokens
        : _darkSolidTokens;
  }
  if (brightness == Brightness.light && lightOnDarkBackdrop) {
    return _lightOnDarkBackdropTokens;
  }
  return MobileOpticalGlassTokens.of(brightness);
}

final MobileOpticalGlassTokens _lightSolidTokens = MobileOpticalGlassTokens
    .light
    ._withOverrides(
      ink: const Color(0xFF111113),
      inkVariant: const Color(0xFF6C6C70),
      solidDropletFill: const Color(0xFFECECF1),
      inkShadows: const <Shadow>[],
    );

final MobileOpticalGlassTokens _darkSolidTokens = MobileOpticalGlassTokens.dark
    ._withOverrides(
      ink: const Color(0xFFF5F5F7),
      inkVariant: const Color(0xFF86868C),
      solidDropletFill: Colors.white.withValues(alpha: 0.10),
      inkShadows: const <Shadow>[],
    );

/// 浅色玻璃压在暗色壁纸上时的亮白自适配档（`refglass.css:275-312` `data-lg-tone="dark"`）。
final MobileOpticalGlassTokens _lightOnDarkBackdropTokens =
    MobileOpticalGlassTokens.light._withOverrides(
      ink: const Color(0xFFF7F8F6),
      inkVariant: const Color(0xDBF6F8F6),
      dropletNormal: MobileOpticalGlassTokens._darkDroplet(
        scaleX: 1.0,
        scaleY: 1.0,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.06),
          const Color.fromRGBO(210, 232, 255, 0.20),
        ],
        stops: const [0.0, 0.62, 1.0],
        centerY: 0.30,
        radius: 1.0,
        inner: MobileOpticalGlassTokens._padInner([
          MobileInnerShadow(
            Colors.white.withValues(alpha: 0.68),
            const Offset(0, 1.5),
            1,
          ),
          MobileInnerShadow(
            const Color.fromRGBO(200, 225, 255, 0.26),
            const Offset(0, -1),
            1.5,
          ),
          MobileInnerShadow(
            Colors.black.withValues(alpha: 0.18),
            const Offset(0, 4),
            8,
          ),
        ]),
        outer: MobileOpticalGlassTokens._padOuter([
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            offset: const Offset(0, 4),
            blurRadius: 12,
            spreadRadius: -2,
          ),
        ]),
      ),
      progressTrackColors: [
        Colors.white.withValues(alpha: 0.0),
        Colors.white.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.0),
      ],
      progressFillColors: [
        Colors.white.withValues(alpha: 0.12),
        Colors.white.withValues(alpha: 0.72),
        Colors.white.withValues(alpha: 0.0),
      ],
      inkShadows: const <Shadow>[
        Shadow(color: Color(0x7A000000), blurRadius: 2, offset: Offset(0, 1)),
      ],
    );
