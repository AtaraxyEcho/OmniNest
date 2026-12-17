part of 'desktop_home_page.dart';

/// 首页 Hero 视窗右上角的纯透明编排式天气标识。
///
/// 彻底取消磨砂厚盒与裁切矩形暗底，直接叠加在视窗右上角自然羽化暗角之上：
/// 1. 使用自绘双层立体多色矢量天象图标（`_HeroWeatherGlyph`），替代粗糙线框云朵；
/// 2. 采用紧凑右对齐三层视觉阶梯（主温度 + 天象/城市 + 轻量一行化指标），
///    最大限度透出 Hero 海报画面，同时保持高可读性与精致的杂志级层次。
class _QuietWeatherGlass extends StatelessWidget {
  const _QuietWeatherGlass({
    required this.weather,
    required this.isDay,
    required this.compact,
    required this.backdropActive,
    required this.fahrenheit,
    this.onTap,
  });

  final WeatherData? weather;
  final bool isDay;
  final bool compact;
  final bool backdropActive;
  final bool fahrenheit;
  final VoidCallback? onTap;

  int _displayTemp(int celsius) =>
      fahrenheit ? (celsius * 9 / 5 + 32).round() : celsius;

  String _displayWind(String kmhRaw) {
    final cleaned =
        kmhRaw
            .trim()
            .replaceAll(RegExp(r'\s*(km/h|mph)\s*$', caseSensitive: false), '')
            .trim();
    if (!fahrenheit) {
      return '$cleaned km/h';
    }
    final parsed = double.tryParse(cleaned);
    if (parsed == null) {
      return '$cleaned km/h';
    }
    return '${(parsed * 0.621371).round()} mph';
  }

  String _displayHumidity(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'%+$'), '').trim();
    return '$cleaned%';
  }

  DesktopSkyCondition _conditionOf(WeatherData? data) {
    if (data == null) {
      return DesktopSkyCondition.clear;
    }
    return desktopSkyConditionOf(iconCode: data.icon, text: data.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final data = weather != null && weather!.status == 'OK' ? weather : null;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final lightSolid = solidSurface && !skin.isDark;
    final ink = lightSolid ? skin.text : DesktopPalette.quietWindowInk;
    final condition = _conditionOf(data);
    final radius = BorderRadius.circular(14);
    final textShadows =
        solidSurface
            ? null
            : const <Shadow>[
              Shadow(
                color: DesktopPalette.quietWeatherShadowNear,
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
              Shadow(
                color: DesktopPalette.quietWeatherShadowFar,
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ];

    final alignment =
        compact ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final rowMainAlign =
        compact ? MainAxisAlignment.start : MainAxisAlignment.end;

    final content = Padding(
      padding:
          solidSurface
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 14)
              : const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: alignment,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: rowMainAlign,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _HeroWeatherGlyph(
                condition: condition,
                isDay: isDay,
                size: 38,
                lightSurface: lightSolid,
              ),
              const SizedBox(width: 10),
              if (data != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_displayTemp(data.temp)}',
                      style: DesktopType.quietFigure(
                        ink,
                      ).copyWith(shadows: textShadows),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 2, top: 3),
                      child: Text(
                        fahrenheit ? '°F' : '°C',
                        style: DesktopType.denseStrong(
                          ink.withValues(alpha: 0.78),
                        ).copyWith(shadows: textShadows),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  '--',
                  style: DesktopType.quietFigure(
                    ink,
                  ).copyWith(shadows: textShadows),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: rowMainAlign,
            children: [
              Flexible(
                child: Text(
                  data?.text ?? l10n.desktopHomeQuietMoment,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(ink).copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    shadows: textShadows,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Text(
                  '·',
                  style: DesktopType.caption(
                    ink.withValues(alpha: 0.56),
                  ).copyWith(height: 1.2, shadows: textShadows),
                ),
              ),
              Flexible(
                child: Text(
                  data?.locationName ?? l10n.desktopWeatherUnavailable,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(
                    ink.withValues(alpha: 0.80),
                  ).copyWith(height: 1.2, shadows: textShadows),
                ),
              ),
            ],
          ),
          if (data != null && !compact) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                _WeatherInlineMetric(
                  value:
                      '${_displayTemp(data.tempMax)}° / ${_displayTemp(data.tempMin)}°',
                  ink: ink,
                  shadows: textShadows,
                ),
                _WeatherInlineMetric(
                  label: l10n.desktopWeatherFeelsLabel,
                  value: '${_displayTemp(data.feelsLike)}°',
                  ink: ink,
                  shadows: textShadows,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                _WeatherInlineMetric(
                  icon: DesktopIcons.drop,
                  value: _displayHumidity(data.humidity),
                  ink: ink,
                  shadows: textShadows,
                ),
                _WeatherInlineMetric(
                  icon: DesktopIcons.wind,
                  value: _displayWind(data.windSpeed),
                  ink: ink,
                  shadows: textShadows,
                ),
              ],
            ),
          ],
        ],
      ),
    );

    Widget card;
    if (solidSurface) {
      card = DesktopOutsetShadow(
        borderRadius: radius,
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 40,
            spreadRadius: -18,
            offset: const Offset(0, 18),
          ),
        ],
        child: ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: skin.panelSolid,
              borderRadius: radius,
              border: Border.all(color: skin.line2),
            ),
            child: content,
          ),
        ),
      );
    } else {
      // 纯透明直接叠于 Hero 视窗右上角自然暗角之上，无框无底，完整透出画面。
      card = content;
    }

    if (onTap == null) {
      return card;
    }
    return Semantics(
      button: true,
      label: l10n.weatherSettingsTitle,
      child: Tooltip(
        message: l10n.weatherSettingsTitle,
        child: DesktopHover(
          builder:
              (context, hovered) => MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: AnimatedOpacity(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    opacity: hovered ? 0.86 : 1.0,
                    alwaysIncludeSemantics: true,
                    child: card,
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

class _WeatherInlineMetric extends StatelessWidget {
  const _WeatherInlineMetric({
    required this.value,
    required this.ink,
    this.label,
    this.icon,
    this.shadows,
  });

  final String value;
  final Color ink;
  final String? label;
  final IconData? icon;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 11,
            color: ink.withValues(alpha: 0.72),
            shadows: shadows,
          ),
          const SizedBox(width: 3),
        ],
        if (label != null && label!.isNotEmpty) ...[
          Text(
            label!,
            style: DesktopType.micro(
              ink.withValues(alpha: 0.66),
            ).copyWith(height: 1.2, shadows: shadows),
          ),
          const SizedBox(width: 3),
        ],
        Text(
          value,
          style: DesktopType.micro(ink.withValues(alpha: 0.90)).copyWith(
            fontWeight: FontWeight.w500,
            height: 1.2,
            fontFeatures: const [FontFeature.tabularFigures()],
            shadows: shadows,
          ),
        ),
      ],
    );
  }
}

/// 自绘立体多色矢量天象图标：双层珠光云朵、暖金太阳光晕、弯月星芒与雨雪雷雾。
class _HeroWeatherGlyph extends StatelessWidget {
  const _HeroWeatherGlyph({
    required this.condition,
    required this.isDay,
    this.size = 38,
    this.lightSurface = false,
  });

  final DesktopSkyCondition condition;
  final bool isDay;
  final double size;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size * 0.86,
        child: CustomPaint(
          painter: _HeroWeatherGlyphPainter(
            condition: condition,
            isDay: isDay,
            lightSurface: lightSurface,
          ),
        ),
      ),
    );
  }
}

class _HeroWeatherGlyphPainter extends CustomPainter {
  const _HeroWeatherGlyphPainter({
    required this.condition,
    required this.isDay,
    required this.lightSurface,
  });

  final DesktopSkyCondition condition;
  final bool isDay;
  final bool lightSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    switch (condition) {
      case DesktopSkyCondition.clear:
        if (isDay) {
          _drawSun(canvas, Offset(w * 0.50, h * 0.50), h * 0.36);
        } else {
          _drawMoon(canvas, Offset(w * 0.50, h * 0.50), h * 0.34);
        }
      case DesktopSkyCondition.partly:
        if (isDay) {
          _drawSun(canvas, Offset(w * 0.64, h * 0.34), h * 0.24);
        } else {
          _drawMoon(canvas, Offset(w * 0.66, h * 0.32), h * 0.22);
        }
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.06, h * 0.28, w * 0.80, h * 0.58),
          storm: false,
        );
      case DesktopSkyCondition.cloudy:
        _drawBackCloud(
          canvas,
          Rect.fromLTWH(w * 0.26, h * 0.14, w * 0.68, h * 0.50),
        );
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.04, h * 0.28, w * 0.82, h * 0.58),
          storm: false,
        );
      case DesktopSkyCondition.fog:
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.10, h * 0.10, w * 0.78, h * 0.54),
          storm: false,
        );
        _drawFogBars(canvas, size);
      case DesktopSkyCondition.drizzle:
      case DesktopSkyCondition.rain:
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.82, h * 0.54),
          storm: false,
        );
        _drawRain(canvas, size, heavy: condition == DesktopSkyCondition.rain);
      case DesktopSkyCondition.storm:
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.08, h * 0.06, w * 0.82, h * 0.54),
          storm: true,
        );
        _drawBolt(canvas, size);
      case DesktopSkyCondition.snow:
        _drawCloud(
          canvas,
          Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.82, h * 0.54),
          storm: false,
        );
        _drawSnow(canvas, size);
    }
  }

  void _drawSun(Canvas canvas, Offset center, double radius) {
    final haloPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [
              DesktopPalette.weatherSunTop.withValues(alpha: 0.42),
              DesktopPalette.weatherSunBottom.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius * 1.7));
    canvas.drawCircle(center, radius * 1.7, haloPaint);

    final discPaint =
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              DesktopPalette.weatherSunTop,
              DesktopPalette.weatherSunBottom,
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, discPaint);
  }

  void _drawMoon(Canvas canvas, Offset center, double radius) {
    final glowPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [
              DesktopPalette.weatherMoonTop.withValues(alpha: 0.28),
              DesktopPalette.weatherMoonTop.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(center: center, radius: radius * 1.65),
          );
    canvas.drawCircle(center, radius * 1.65, glowPaint);

    final outer =
        Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    final cutout =
        Path()..addOval(
          Rect.fromCircle(
            center: center.translate(radius * 0.46, -radius * 0.22),
            radius: radius * 0.86,
          ),
        );
    final crescent = Path.combine(PathOperation.difference, outer, cutout);
    final paint =
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              DesktopPalette.weatherMoonTop,
              DesktopPalette.weatherMoonBottom,
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawPath(crescent, paint);

    // 右上角微星点缀，增强夜空识别度。
    final starPaint = Paint()..color = DesktopPalette.weatherMoonTop;
    canvas.drawCircle(
      center.translate(radius * 0.72, -radius * 0.56),
      radius * 0.12,
      starPaint,
    );
  }

  Path _cloudPath(Rect bounds) {
    final l = bounds.left;
    final t = bounds.top;
    final w = bounds.width;
    final h = bounds.height;
    final baseR = h * 0.34;
    final baseRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(l, t + h - baseR * 2, w, baseR * 2),
      Radius.circular(baseR),
    );
    final leftPuff =
        Path()..addOval(
          Rect.fromCircle(
            center: Offset(l + w * 0.34, t + h * 0.50),
            radius: h * 0.38,
          ),
        );
    final mainPuff =
        Path()..addOval(
          Rect.fromCircle(
            center: Offset(l + w * 0.60, t + h * 0.42),
            radius: h * 0.46,
          ),
        );
    final base = Path()..addRRect(baseRect);
    return Path.combine(
      PathOperation.union,
      Path.combine(PathOperation.union, base, leftPuff),
      mainPuff,
    );
  }

  void _drawBackCloud(Canvas canvas, Rect bounds) {
    final path = _cloudPath(bounds);
    final top =
        lightSurface
            ? DesktopPalette.weatherCloudStormTop.withValues(alpha: 0.72)
            : DesktopPalette.weatherCloudBackTop;
    final bottom =
        lightSurface
            ? DesktopPalette.weatherCloudStormBottom.withValues(alpha: 0.58)
            : DesktopPalette.weatherCloudBackBottom;
    final paint =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(bounds);
    canvas.drawPath(path, paint);
  }

  void _drawCloud(Canvas canvas, Rect bounds, {required bool storm}) {
    final path = _cloudPath(bounds);
    canvas.drawShadow(
      path.shift(const Offset(0, 1.5)),
      Colors.black.withValues(alpha: lightSurface ? 0.16 : 0.34),
      3.5,
      true,
    );
    final top =
        storm
            ? DesktopPalette.weatherCloudStormTop
            : lightSurface
            ? DesktopPalette.weatherCloudStormTop
            : DesktopPalette.weatherCloudTop;
    final bottom =
        storm
            ? DesktopPalette.weatherCloudStormBottom
            : lightSurface
            ? DesktopPalette.weatherCloudStormBottom
            : DesktopPalette.weatherCloudBottom;
    final fill =
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(bounds);
    canvas.drawPath(path, fill);

    // 顶部极细高光描边，塑造云层体积感而不生硬。
    final rim =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: lightSurface ? 0.65 : 0.90),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(bounds);
    canvas.drawPath(path, rim);
  }

  void _drawRain(Canvas canvas, Size size, {required bool heavy}) {
    final paint =
        Paint()
          ..color = DesktopPalette.weatherRainDrop
          ..strokeWidth = heavy ? 2.1 : 1.7
          ..strokeCap = StrokeCap.round;
    final xs = heavy ? const [0.30, 0.50, 0.70] : const [0.38, 0.62];
    for (var i = 0; i < xs.length; i++) {
      final x = size.width * xs[i];
      final yTop = size.height * (i.isOdd ? 0.74 : 0.68);
      final yBot = size.height * (i.isOdd ? 0.94 : 0.88);
      canvas.drawLine(Offset(x, yTop), Offset(x - 2.4, yBot), paint);
    }
  }

  void _drawBolt(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bolt =
        Path()
          ..moveTo(w * 0.54, h * 0.54)
          ..lineTo(w * 0.42, h * 0.76)
          ..lineTo(w * 0.52, h * 0.76)
          ..lineTo(w * 0.45, h * 0.96)
          ..lineTo(w * 0.64, h * 0.70)
          ..lineTo(w * 0.53, h * 0.70)
          ..close();
    canvas.drawPath(bolt, Paint()..color = DesktopPalette.weatherBolt);
  }

  void _drawSnow(Canvas canvas, Size size) {
    final paint = Paint()..color = DesktopPalette.weatherSnow;
    final dots = <Offset>[
      Offset(size.width * 0.30, size.height * 0.76),
      Offset(size.width * 0.50, size.height * 0.86),
      Offset(size.width * 0.70, size.height * 0.76),
    ];
    for (final center in dots) {
      canvas.drawCircle(center, 2.0, paint);
    }
  }

  void _drawFogBars(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bar1 =
        Paint()
          ..color = DesktopPalette.weatherCloudTop.withValues(alpha: 0.78)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
    final bar2 =
        Paint()
          ..color = DesktopPalette.weatherCloudBottom.withValues(alpha: 0.56)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.16, h * 0.76),
      Offset(w * 0.84, h * 0.76),
      bar1,
    );
    canvas.drawLine(
      Offset(w * 0.24, h * 0.89),
      Offset(w * 0.76, h * 0.89),
      bar2,
    );
  }

  @override
  bool shouldRepaint(_HeroWeatherGlyphPainter oldDelegate) =>
      oldDelegate.condition != condition ||
      oldDelegate.isDay != isDay ||
      oldDelegate.lightSurface != lightSurface;
}
