import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

const List<List<Offset>> _globeLandPolygons = <List<Offset>>[
  <Offset>[
    Offset(-168, 66),
    Offset(-140, 70),
    Offset(-110, 72),
    Offset(-82, 70),
    Offset(-62, 60),
    Offset(-56, 50),
    Offset(-66, 44),
    Offset(-76, 36),
    Offset(-81, 25),
    Offset(-97, 22),
    Offset(-88, 15),
    Offset(-78, 8),
    Offset(-92, 14),
    Offset(-106, 22),
    Offset(-118, 33),
    Offset(-125, 42),
    Offset(-125, 50),
    Offset(-140, 59),
    Offset(-158, 58),
    Offset(-168, 66),
  ],
  <Offset>[
    Offset(-73, 12),
    Offset(-60, 10),
    Offset(-50, 0),
    Offset(-35, -6),
    Offset(-39, -20),
    Offset(-50, -30),
    Offset(-58, -38),
    Offset(-66, -47),
    Offset(-72, -54),
    Offset(-75, -42),
    Offset(-71, -20),
    Offset(-81, -5),
    Offset(-78, 3),
    Offset(-73, 12),
  ],
  <Offset>[
    Offset(-52, 60),
    Offset(-44, 60),
    Offset(-22, 70),
    Offset(-20, 80),
    Offset(-45, 83),
    Offset(-62, 80),
    Offset(-70, 76),
    Offset(-52, 60),
  ],
  <Offset>[
    Offset(-10, 36),
    Offset(-9, 43),
    Offset(-1, 48),
    Offset(-5, 50),
    Offset(5, 54),
    Offset(8, 58),
    Offset(5, 62),
    Offset(14, 68),
    Offset(25, 71),
    Offset(32, 70),
    Offset(40, 66),
    Offset(30, 60),
    Offset(30, 50),
    Offset(38, 46),
    Offset(28, 41),
    Offset(24, 37),
    Offset(16, 38),
    Offset(12, 44),
    Offset(3, 43),
    Offset(-6, 36),
    Offset(-10, 36),
  ],
  <Offset>[
    Offset(-17, 21),
    Offset(-10, 31),
    Offset(-6, 36),
    Offset(10, 37),
    Offset(20, 32),
    Offset(32, 31),
    Offset(43, 12),
    Offset(51, 11),
    Offset(40, -3),
    Offset(40, -15),
    Offset(33, -26),
    Offset(20, -35),
    Offset(14, -23),
    Offset(12, -6),
    Offset(9, 4),
    Offset(-8, 4),
    Offset(-17, 14),
    Offset(-17, 21),
  ],
  <Offset>[
    Offset(28, 41),
    Offset(40, 40),
    Offset(50, 38),
    Offset(60, 42),
    Offset(70, 55),
    Offset(60, 68),
    Offset(80, 74),
    Offset(110, 77),
    Offset(140, 72),
    Offset(170, 68),
    Offset(160, 58),
    Offset(141, 52),
    Offset(135, 43),
    Offset(122, 40),
    Offset(121, 30),
    Offset(108, 21),
    Offset(100, 13),
    Offset(104, 1),
    Offset(98, 8),
    Offset(92, 22),
    Offset(80, 14),
    Offset(73, 20),
    Offset(66, 25),
    Offset(57, 25),
    Offset(48, 30),
    Offset(36, 36),
    Offset(28, 41),
  ],
  <Offset>[
    Offset(44, 12),
    Offset(52, 16),
    Offset(58, 23),
    Offset(50, 27),
    Offset(40, 28),
    Offset(34, 28),
    Offset(44, 12),
  ],
  <Offset>[
    Offset(114, -22),
    Offset(122, -17),
    Offset(131, -12),
    Offset(142, -11),
    Offset(153, -26),
    Offset(150, -37),
    Offset(140, -38),
    Offset(130, -32),
    Offset(115, -34),
    Offset(114, -22),
  ],
  <Offset>[
    Offset(130, 31),
    Offset(135, 33.2),
    Offset(140, 35),
    Offset(142, 40),
    Offset(145, 44),
    Offset(141.5, 45.8),
    Offset(139.5, 40),
    Offset(136, 37.5),
    Offset(131, 34.5),
    Offset(130, 31),
  ],
  <Offset>[
    Offset(-24, 63.5),
    Offset(-14, 64.5),
    Offset(-14, 66.3),
    Offset(-22, 66.4),
    Offset(-24, 63.5),
  ],
  <Offset>[
    Offset(-10, 51.5),
    Offset(-6, 50),
    Offset(2, 51),
    Offset(-2, 56),
    Offset(-5, 58.5),
    Offset(-9, 54),
    Offset(-10, 51.5),
  ],
  <Offset>[
    Offset(95, 5),
    Offset(105, -6),
    Offset(120, -9),
    Offset(140, -3),
    Offset(150, -8),
    Offset(130, 1),
    Offset(115, 4),
    Offset(95, 5),
  ],
];

bool _pointIsLand(double longitude, double latitude, List<Offset> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final xi = polygon[i].dx;
    final yi = polygon[i].dy;
    final xj = polygon[j].dx;
    final yj = polygon[j].dy;
    if ((yi > latitude) != (yj > latitude) &&
        longitude < (xj - xi) * (latitude - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

List<Offset>? _cachedGlobeLandDots;

List<Offset> _globeLandDots() {
  final cached = _cachedGlobeLandDots;
  if (cached != null) return cached;
  final result = <Offset>[];
  for (var latitude = -80; latitude <= 84; latitude += 2) {
    final longitudeStep =
        2 / math.max(0.25, math.cos(latitude * math.pi / 180));
    for (var longitude = -180.0; longitude < 180; longitude += longitudeStep) {
      if (_globeLandPolygons.any(
        (polygon) => _pointIsLand(longitude, latitude.toDouble(), polygon),
      )) {
        result.add(Offset(longitude, latitude.toDouble()));
      }
    }
  }
  _cachedGlobeLandDots = List<Offset>.unmodifiable(result);
  return _cachedGlobeLandDots!;
}

/// 地球仪上的单处地点锚点。
class PhotoGlobePin {
  const PhotoGlobePin({
    required this.key,
    required this.label,
    required this.count,
    required this.latDeg,
    required this.lonDeg,
    this.coverUrl,
    this.coverCacheKey,
  });

  final String key;
  final String label;
  final int count;
  final double latDeg;
  final double lonDeg;
  final String? coverUrl;
  final String? coverCacheKey;
}

/// 平板相册「地点」视图交互式 3D 地球仪（对齐原型 Places 3D Globe）。
///
/// 使用正交投影绘制经纬网格、大圆航线与发光地点针，支持拖拽旋转、
/// 缩放倍率步进（1.0x~2.4x）、自动慢转开关及点选预览卡片。
class PhotoPlacesGlobe extends StatefulWidget {
  const PhotoPlacesGlobe({
    required this.pins,
    required this.onSelectPin,
    this.selectedPinKey,
    this.height = 280,
    this.showControls = true,
    this.transparentStage = false,
    super.key,
  });

  final List<PhotoGlobePin> pins;
  final ValueChanged<String> onSelectPin;
  final String? selectedPinKey;
  final double height;
  final bool showControls;
  final bool transparentStage;

  @override
  State<PhotoPlacesGlobe> createState() => _PhotoPlacesGlobeState();
}

class _PhotoPlacesGlobeState extends State<PhotoPlacesGlobe>
    with TickerProviderStateMixin {
  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  late final AnimationController _flyController;
  late final AnimationController _zoomController;
  late final AnimationController _inertiaController;
  double _flyStartLon = 0;
  double _flyTargetLon = 0;
  double _flyStartLat = 0;
  double _flyTargetLat = 0;
  double _zoomStart = 1.0;
  double _zoomTarget = 1.0;
  double _inertiaVelLon = 0;
  double _inertiaVelLat = 0;
  double _lastInertiaTick = 0;
  DateTime? _pausedAutoUntil;
  double _lonOffset = 105.0 * math.pi / 180.0;
  double _latTilt = 22.0 * math.pi / 180.0;
  double _zoom = 1.0;
  bool _autoRotate = true;
  bool _routeVisible = false;
  bool _flyingRoute = false;
  bool _dragging = false;
  double _lastSpinTick = 0;
  double _scaleStartZoom = 1;
  int _routeLegIndex = 0;
  Timer? _routePauseTimer;
  PhotoGlobePin? _routeLegStart;
  PhotoGlobePin? _routeLegEnd;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: MotionToken.ambientDrift,
    )..addListener(() {
      if (_dragging || !_autoRotate || !mounted) return;
      if (_inertiaController.isAnimating) return;
      final until = _pausedAutoUntil;
      if (until != null && DateTime.now().isBefore(until)) {
        _lastSpinTick = _spinController.value;
        return;
      }
      final delta = _spinController.value - _lastSpinTick;
      _lastSpinTick = _spinController.value;
      final step = delta >= 0 ? delta : (delta + 1.0);
      setState(() {
        // Repeat 每周期归一化为 0..1，折算为原型每秒 5° 的自动旋转速度。
        _lonOffset +=
            step *
            MotionToken.ambientDrift.inMilliseconds *
            0.005 *
            math.pi /
            180;
      });
    });
    _pulseController = AnimationController(
      vsync: this,
      duration: MotionToken.globePinPulse,
    )..addListener(() {
      if (mounted) setState(() {});
    });
    _flyController = AnimationController(
      vsync: this,
      duration: MotionToken.normal,
    )..addListener(() {
      if (!mounted || _dragging) return;
      final t = Curves.easeOutCubic.transform(_flyController.value);
      setState(() {
        _lonOffset = _flyStartLon + (_flyTargetLon - _flyStartLon) * t;
        _latTilt = _flyStartLat + (_flyTargetLat - _flyStartLat) * t;
      });
    });
    _zoomController = AnimationController(
      vsync: this,
      duration: MotionToken.fast,
    )..addListener(() {
      if (!mounted) return;
      final t = MotionToken.easeOutMobile.transform(_zoomController.value);
      setState(() {
        _zoom = (_zoomStart + (_zoomTarget - _zoomStart) * t).clamp(1.0, 4.0);
      });
    });
    _inertiaController = AnimationController(
      vsync: this,
      duration: MotionToken.slow,
    )..addListener(() {
      if (!mounted || _dragging) return;
      final v = _inertiaController.value;
      final dt = (v - _lastInertiaTick).clamp(0.0, 1.0);
      _lastInertiaTick = v;
      // 指数衰减惯性（原型 Globe.tsx:124 `exp(-dt/380)` 风格），收尾自然不急停。
      final decay = (1.0 - v) * (1.0 - v);
      setState(() {
        _lonOffset += _inertiaVelLon * dt * decay;
        _latTilt = (_latTilt + _inertiaVelLat * dt * decay).clamp(-0.9, 0.9);
      });
    });
    _routeController = AnimationController(
      vsync: this,
      duration: MotionToken.globeRouteLeg,
    )..addListener(_updateRouteFlight);
    _routeController.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finishRouteLeg();
    });
    final initialPin =
        widget.pins
            .where((pin) => pin.key == widget.selectedPinKey)
            .firstOrNull;
    if (initialPin != null) {
      _lonOffset = initialPin.lonDeg * math.pi / 180;
      _latTilt = initialPin.latDeg * math.pi / 180;
    }
  }

  late final AnimationController _routeController;

  @override
  void didUpdateWidget(covariant PhotoPlacesGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_flyingRoute &&
        widget.selectedPinKey != null &&
        widget.selectedPinKey != oldWidget.selectedPinKey) {
      final targetPin =
          widget.pins.where((p) => p.key == widget.selectedPinKey).firstOrNull;
      if (targetPin != null) {
        _flyToPin(targetPin);
      }
    }
  }

  void _flyToLatLon(double latDeg, double lonDeg) {
    _inertiaController.stop();
    final targetLon = lonDeg * math.pi / 180.0;
    final targetLat = (latDeg * math.pi / 180.0).clamp(-0.7, 0.7);
    final rawDelta = (targetLon - _lonOffset) % (math.pi * 2);
    final shortestDelta =
        rawDelta > math.pi
            ? rawDelta - math.pi * 2
            : (rawDelta < -math.pi ? rawDelta + math.pi * 2 : rawDelta);
    _flyStartLon = _lonOffset;
    _flyTargetLon = _lonOffset + shortestDelta;
    _flyStartLat = _latTilt;
    _flyTargetLat = targetLat;
    _pausedAutoUntil = DateTime.now().add(const Duration(seconds: 4));
    if (MotionToken.prefersReduced(context)) {
      setState(() {
        _lonOffset = _flyTargetLon;
        _latTilt = _flyTargetLat;
      });
      return;
    }
    _flyController.forward(from: 0);
  }

  void _flyToPin(PhotoGlobePin pin) => _flyToLatLon(pin.latDeg, pin.lonDeg);

  void _animateZoomTo(double target) {
    final clamped = target.clamp(1.0, 4.0);
    if ((clamped - _zoom).abs() < 0.01) return;
    _zoomStart = _zoom;
    _zoomTarget = clamped;
    if (MotionToken.prefersReduced(context)) {
      setState(() => _zoom = clamped);
      return;
    }
    _zoomController.forward(from: 0);
  }

  void _syncRotationState() {
    final pause =
        !_autoRotate ||
        LowPerfScope.isLowPerf(context) ||
        MotionToken.prefersReduced(context);
    if (pause) {
      if (_spinController.isAnimating) {
        _spinController.stop();
      }
    } else if (!_spinController.isAnimating) {
      _lastSpinTick = _spinController.value;
      _spinController.repeat();
    }
  }

  void _syncPulseState() {
    final pause =
        LowPerfScope.isLowPerf(context) || MotionToken.prefersReduced(context);
    if (pause) {
      if (_pulseController.isAnimating) _pulseController.stop();
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRotationState();
    _syncPulseState();
  }

  @override
  void dispose() {
    _routePauseTimer?.cancel();
    _routeController.dispose();
    _inertiaController.dispose();
    _zoomController.dispose();
    _flyController.dispose();
    _pulseController.dispose();
    _spinController.dispose();
    super.dispose();
  }

  void _stepZoom(double delta) {
    final base = _zoomController.isAnimating ? _zoomTarget : _zoom;
    final next = (base * delta).clamp(1.0, 4.0);
    if ((next - _zoom).abs() < 0.01) return;
    OmniHaptic.select();
    _animateZoomTo(next);
  }

  void _toggleAutoRotate() {
    OmniHaptic.select();
    if (_flyingRoute) _stopRouteFlight();
    setState(() => _autoRotate = !_autoRotate);
    _syncRotationState();
  }

  void _toggleRoute() {
    OmniHaptic.select();
    if (_routeVisible && _flyingRoute) _stopRouteFlight();
    setState(() => _routeVisible = !_routeVisible);
  }

  void _startRouteFlight() {
    final route = widget.pins;
    if (route.length < 2) return;
    OmniHaptic.select();
    _routePauseTimer?.cancel();
    _routeLegIndex = 0;
    setState(() {
      _routeVisible = true;
      _flyingRoute = true;
      _autoRotate = false;
    });
    _animateZoomTo(1.5);
    _syncRotationState();
    widget.onSelectPin(route.first.key);
    _beginRouteLeg();
  }

  void _stopRouteFlight() {
    _routePauseTimer?.cancel();
    _routeController.stop();
    if (!mounted) return;
    setState(() {
      _flyingRoute = false;
      _routeLegStart = null;
      _routeLegEnd = null;
    });
  }

  void _beginRouteLeg() {
    if (!mounted || !_flyingRoute) return;
    final route = widget.pins;
    if (_routeLegIndex >= route.length - 1) {
      setState(() {
        _flyingRoute = false;
      });
      _animateZoomTo(1.0);
      return;
    }
    _routeLegStart = route[_routeLegIndex];
    _routeLegEnd = route[_routeLegIndex + 1];
    if (MotionToken.prefersReduced(context)) {
      final end = _routeLegEnd!;
      setState(() {
        _lonOffset = end.lonDeg * math.pi / 180;
        _latTilt = end.latDeg * math.pi / 180;
      });
      _finishRouteLeg();
      return;
    }
    _routeController.forward(from: 0);
  }

  void _updateRouteFlight() {
    final start = _routeLegStart;
    final end = _routeLegEnd;
    if (!mounted || !_flyingRoute || start == null || end == null) return;
    final t = MotionToken.easeSmooth.transform(_routeController.value);
    final position = _interpolateArcLatLon(start, end, t);
    setState(() {
      _lonOffset = position.lon;
      _latTilt = position.lat;
    });
  }

  ({double lat, double lon}) _interpolateArcLatLon(
    PhotoGlobePin start,
    PhotoGlobePin end,
    double t,
  ) {
    final lat1 = start.latDeg * math.pi / 180.0;
    final lon1 = start.lonDeg * math.pi / 180.0;
    final lat2 = end.latDeg * math.pi / 180.0;
    final lon2 = end.lonDeg * math.pi / 180.0;
    final p1x = math.cos(lat1) * math.cos(lon1);
    final p1y = math.cos(lat1) * math.sin(lon1);
    final p1z = math.sin(lat1);
    final p2x = math.cos(lat2) * math.cos(lon2);
    final p2y = math.cos(lat2) * math.sin(lon2);
    final p2z = math.sin(lat2);
    final dot = (p1x * p2x + p1y * p2y + p1z * p2z).clamp(-1.0, 1.0);
    final omega = math.acos(dot);
    final double x, y, z;
    if (omega < 0.001) {
      x = p1x + (p2x - p1x) * t;
      y = p1y + (p2y - p1y) * t;
      z = p1z + (p2z - p1z) * t;
    } else {
      final sinOmega = math.sin(omega);
      final w1 = math.sin((1 - t) * omega) / sinOmega;
      final w2 = math.sin(t * omega) / sinOmega;
      x = p1x * w1 + p2x * w2;
      y = p1y * w1 + p2y * w2;
      z = p1z * w1 + p2z * w2;
    }
    return (
      lat: math.atan2(z, math.sqrt(x * x + y * y)),
      lon: math.atan2(y, x),
    );
  }

  void _finishRouteLeg() {
    final end = _routeLegEnd;
    if (!mounted || !_flyingRoute || end == null) return;
    widget.onSelectPin(end.key);
    _routeLegIndex++;
    _routeLegStart = end;
    if (_routeLegIndex >= widget.pins.length - 1) {
      setState(() {
        _flyingRoute = false;
        _routeLegStart = null;
        _routeLegEnd = null;
      });
      _animateZoomTo(1.0);
      return;
    }
    _routePauseTimer = Timer(
      MotionToken.reduced(context, MotionToken.globeRoutePause),
      _beginRouteLeg,
    );
  }

  Offset? _projectPin(PhotoGlobePin pin, Offset center, double radius) {
    final lat = pin.latDeg * math.pi / 180.0;
    final lon = pin.lonDeg * math.pi / 180.0 - _lonOffset;
    final cosLat = math.cos(lat);
    final sinLat = math.sin(lat);
    final x = cosLat * math.sin(lon);
    final y0 = sinLat;
    final z0 = cosLat * math.cos(lon);
    final y = y0 * math.cos(_latTilt) - z0 * math.sin(_latTilt);
    final z = y0 * math.sin(_latTilt) + z0 * math.cos(_latTilt);
    if (z < -0.08) return null;
    return Offset(center.dx + x * radius, center.dy - y * radius);
  }

  List<_GlobePinCluster> _buildClusters(Size size) {
    return _clusterGlobePins(
      pins: widget.pins,
      selectedPinKey: widget.selectedPinKey,
      size: size,
      lonOffset: _lonOffset,
      latTilt: _latTilt,
      zoom: _zoom,
    );
  }

  void _handleTap(TapUpDetails details, Size size) {
    final clusters = _buildClusters(size);
    _GlobePinCluster? hit;
    double bestDist = 30.0;
    for (final cluster in clusters) {
      final d = (cluster.center - details.localPosition).distance;
      if (d < bestDist) {
        bestDist = d;
        hit = cluster;
      }
    }
    if (hit == null) return;
    OmniHaptic.tap();
    if (hit.pins.length > 1) {
      // 点击聚合簇：平滑飞向簇质心并放大 2× 以拆散地点针（对齐原型 Globe.tsx:294-297）。
      final meanLat =
          hit.pins.fold<double>(0, (sum, p) => sum + p.latDeg) /
          hit.pins.length;
      final meanLon =
          hit.pins.fold<double>(0, (sum, p) => sum + p.lonDeg) /
          hit.pins.length;
      _flyToLatLon(meanLat, meanLon);
      _animateZoomTo((_zoom * 2.0).clamp(1.0, 4.0));
      return;
    }
    widget.onSelectPin(hit.pins.first.key);
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final activePin =
        widget.pins.where((p) => p.key == widget.selectedPinKey).firstOrNull;

    final globeCanvas = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final center = Offset(size.width / 2, size.height / 2);
        final radius = math.min(size.width, size.height) * 0.41 * _zoom;
        final activeOffset =
            activePin == null ? null : _projectPin(activePin, center, radius);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) {
            if (_flyingRoute) _stopRouteFlight();
            _inertiaController.stop();
            _zoomController.stop();
            _scaleStartZoom = _zoom;
            setState(() => _dragging = true);
            _flyController.stop();
          },
          onScaleUpdate: (details) {
            final dragScale = 1.0 / _zoom;
            setState(() {
              _lonOffset -= details.focalPointDelta.dx * 0.008 * dragScale;
              _latTilt = (_latTilt +
                      details.focalPointDelta.dy * 0.006 * dragScale)
                  .clamp(-0.9, 0.9);
              if (details.pointerCount >= 2 ||
                  (details.scale - 1.0).abs() > 0.01) {
                _zoom = (_scaleStartZoom * details.scale).clamp(1.0, 4.0);
              }
            });
          },
          onScaleEnd: (details) {
            _pausedAutoUntil = DateTime.now().add(
              const Duration(milliseconds: 3500),
            );
            setState(() => _dragging = false);
            final v = details.velocity.pixelsPerSecond;
            if (!MotionToken.prefersReduced(context) && v.distance > 60) {
              final factor = 0.0032 / _zoom;
              _inertiaVelLon = (-v.dx * factor).clamp(-2.4, 2.4);
              _inertiaVelLat = (v.dy * factor * 0.7).clamp(-1.2, 1.2);
              _lastInertiaTick = 0;
              _inertiaController.forward(from: 0);
            }
          },
          onDoubleTap: () => _stepZoom(_zoom > 1.5 ? 1 / _zoom : 2),
          onTapUp: (details) => _handleTap(details, size),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _zoom > 1.02
                  ? ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback:
                        (bounds) => const RadialGradient(
                          colors: [
                            Colors.black,
                            Colors.black,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.6, 0.78],
                        ).createShader(bounds),
                    child: CustomPaint(
                      size: size,
                      painter: _PhotoGlobePainter(
                        pins: widget.pins,
                        selectedPinKey: widget.selectedPinKey,
                        routeVisible: _routeVisible,
                        lonOffset: _lonOffset,
                        latTilt: _latTilt,
                        zoom: _zoom,
                        routeProgress:
                            _flyingRoute
                                ? _routeLegIndex + _routeController.value
                                : null,
                        pulsePhase: _pulseController.value,
                        // 地球本体恒为暗黑球面，经纬线、飞线与强调色须锁定暗态高对比色板，避免浅色模式下发暗消失。
                        accent: MobileEnvPalette.dark.accent,
                        accentInk: MobileEnvPalette.dark.accentInk,
                        lineColor: MobileEnvPalette.dark.line15,
                        stageColor: MobileEnvPalette.dark.stage,
                      ),
                    ),
                  )
                  : CustomPaint(
                    size: size,
                    painter: _PhotoGlobePainter(
                      pins: widget.pins,
                      selectedPinKey: widget.selectedPinKey,
                      routeVisible: _routeVisible,
                      lonOffset: _lonOffset,
                      latTilt: _latTilt,
                      zoom: _zoom,
                      routeProgress:
                          _flyingRoute
                              ? _routeLegIndex + _routeController.value
                              : null,
                      pulsePhase: _pulseController.value,
                      accent: MobileEnvPalette.dark.accent,
                      accentInk: MobileEnvPalette.dark.accentInk,
                      lineColor: MobileEnvPalette.dark.line15,
                      stageColor: MobileEnvPalette.dark.stage,
                    ),
                  ),
              if (activePin != null &&
                  activeOffset != null &&
                  activeOffset.dx > 20 &&
                  activeOffset.dx < size.width - 20)
                Positioned(
                  left: (activeOffset.dx - 70).clamp(
                    8.0,
                    math.max(8.0, size.width - 148.0),
                  ),
                  top: (activeOffset.dy + 15).clamp(
                    8.0,
                    math.max(8.0, size.height - 52.0),
                  ),
                  child: _ActivePinTag(label: activePin.label),
                ),
              if (activePin != null &&
                  activeOffset != null &&
                  activeOffset.dx > 20 &&
                  activeOffset.dx < size.width - 20)
                Positioned(
                  left: (activeOffset.dx - 90).clamp(
                    8.0,
                    math.max(8.0, size.width - 188.0),
                  ),
                  top: (activeOffset.dy - 74).clamp(
                    8.0,
                    math.max(8.0, size.height - 68.0),
                  ),
                  child: _ActivePinCard(
                    pin: activePin,
                    countLabel: l10n.photosTagsPhotoCount(activePin.count),
                    onTap: () => widget.onSelectPin(activePin.key),
                  ),
                ),
            ],
          ),
        );
      },
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: widget.height, child: ClipRect(child: globeCanvas)),
        if (widget.showControls) ...[
          const SizedBox(height: 8),
          _GlobeControlBar(
            autoRotate: _autoRotate,
            routeVisible: _routeVisible,
            flyingRoute: _flyingRoute,
            canFlyRoute: widget.pins.length > 1,
            zoom: _zoom,
            onToggleAuto: _toggleAutoRotate,
            onToggleRoute: _toggleRoute,
            onFlyRoute: _flyingRoute ? _stopRouteFlight : _startRouteFlight,
            onZoomOut: _zoom > 1.01 ? () => _stepZoom(1 / 1.6) : null,
            onZoomIn: _zoom < 3.99 ? () => _stepZoom(1.6) : null,
          ),
        ],
      ],
    );

    if (widget.transparentStage) {
      return RepaintBoundary(child: body);
    }

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        decoration: BoxDecoration(
          color: env.surfaceTint,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: env.line09),
        ),
        child: body,
      ),
    );
  }
}

String _globeCityName(String label) => label.split(',').first.trim();

class _ActivePinTag extends StatelessWidget {
  const _ActivePinTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      // 地球脉冲动画期间去除小标牌的 BackdropFilter，改用半透明深底避免 60fps 重复模糊合成。
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xCC0A0E0C),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Text(
          _globeCityName(label),
          style: const TextStyle(
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ActivePinCard extends StatelessWidget {
  const _ActivePinCard({
    required this.pin,
    required this.countLabel,
    required this.onTap,
  });

  final PhotoGlobePin pin;
  final String countLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: env.sheetSolid,
      borderRadius: BorderRadius.circular(14),
      elevation: 8,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: env.line15),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox.square(
                  dimension: 38,
                  child:
                      pin.coverUrl != null && pin.coverUrl!.isNotEmpty
                          ? PhotoThumbImage(
                            imageUrl: pin.coverUrl!,
                            cacheKey: pin.coverCacheKey,
                          )
                          : ColoredBox(
                            color: env.accent.withValues(alpha: 0.2),
                          ),
                ),
              ),
              const SizedBox(width: 9),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _globeCityName(pin.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w700,
                      color: env.ink,
                    ),
                  ),
                  Text(
                    countLabel,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: env.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlobeControlBar extends StatelessWidget {
  const _GlobeControlBar({
    required this.autoRotate,
    required this.routeVisible,
    required this.flyingRoute,
    required this.canFlyRoute,
    required this.zoom,
    required this.onToggleAuto,
    required this.onToggleRoute,
    required this.onFlyRoute,
    required this.onZoomOut,
    required this.onZoomIn,
  });

  final bool autoRotate;
  final bool routeVisible;
  final bool flyingRoute;
  final bool canFlyRoute;
  final double zoom;
  final VoidCallback onToggleAuto;
  final VoidCallback onToggleRoute;
  final VoidCallback onFlyRoute;
  final VoidCallback? onZoomOut;
  final VoidCallback? onZoomIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 对齐原型 globe.css:14-27：3D 地球画布在深浅两极均保持深黑，控条恒用暗玻底 + 亮白字防浅色模式黑底黑字。
    final activeBg = Colors.white.withValues(alpha: 0.16);
    const activeInk = Colors.white;
    final idleInk = Colors.white.withValues(alpha: 0.68);
    final hairline = Colors.white.withValues(alpha: 0.14);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: MobileEnvBlur(
        sigma: 16,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.56),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: hairline),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: onToggleAuto,
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: autoRotate ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          autoRotate
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 14,
                          color: autoRotate ? activeInk : idleInk,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          autoRotate
                              ? l10n.desktopGlobeAutoRotate
                              : l10n.desktopGlobePaused,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: autoRotate ? activeInk : idleInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  onTap: onToggleRoute,
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: routeVisible ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: routeVisible ? activeInk : idleInk,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.desktopGlobeRoute,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: routeVisible ? activeInk : idleInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (routeVisible && canFlyRoute)
                  InkWell(
                    onTap: onFlyRoute,
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: flyingRoute ? activeBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            flyingRoute
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 14,
                            color: flyingRoute ? activeInk : idleInk,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            flyingRoute
                                ? l10n.desktopGlobeStop
                                : l10n.desktopGlobeFlyRoute,
                            style: TextStyle(
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                              color: flyingRoute ? activeInk : idleInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Container(
                  width: 1,
                  height: 20,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: hairline,
                ),
                IconButton(
                  tooltip: l10n.photosPlacesZoomOut,
                  onPressed: onZoomOut,
                  icon: const Icon(Icons.remove_rounded, size: 16),
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  color: onZoomOut != null ? activeInk : idleInk,
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '${zoom.toStringAsFixed(1)}x',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: AppTypography.labelSmall,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: activeInk,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.photosPlacesZoomIn,
                  onPressed: onZoomIn,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  color: onZoomIn != null ? activeInk : idleInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoGlobePainter extends CustomPainter {
  const _PhotoGlobePainter({
    required this.pins,
    required this.selectedPinKey,
    required this.routeVisible,
    required this.lonOffset,
    required this.latTilt,
    required this.zoom,
    required this.routeProgress,
    required this.pulsePhase,
    required this.accent,
    required this.accentInk,
    required this.lineColor,
    required this.stageColor,
  });

  final List<PhotoGlobePin> pins;
  final String? selectedPinKey;
  final bool routeVisible;
  final double lonOffset;
  final double latTilt;
  final double zoom;
  final double? routeProgress;
  final double pulsePhase;
  final Color accent;
  final Color accentInk;
  final Color lineColor;
  final Color stageColor;

  Offset? _project(double latRad, double lonRad, Offset c, double r) {
    final lon = lonRad - lonOffset;
    final cosLat = math.cos(latRad);
    final sinLat = math.sin(latRad);
    final x = cosLat * math.sin(lon);
    final y0 = sinLat;
    final z0 = cosLat * math.cos(lon);
    final y = y0 * math.cos(latTilt) - z0 * math.sin(latTilt);
    final z = y0 * math.sin(latTilt) + z0 * math.cos(latTilt);
    if (z < 0) return null;
    return Offset(c.dx + x * r, c.dy - y * r);
  }

  /// 球面线性插值两点间大圆航线点，提升跨地点路线真实感。
  Offset? _projectArcStep(
    PhotoGlobePin a,
    PhotoGlobePin b,
    double t,
    Offset c,
    double r,
  ) {
    final lat1 = a.latDeg * math.pi / 180.0;
    final lon1 = a.lonDeg * math.pi / 180.0;
    final lat2 = b.latDeg * math.pi / 180.0;
    final lon2 = b.lonDeg * math.pi / 180.0;
    final p1x = math.cos(lat1) * math.cos(lon1);
    final p1y = math.cos(lat1) * math.sin(lon1);
    final p1z = math.sin(lat1);
    final p2x = math.cos(lat2) * math.cos(lon2);
    final p2y = math.cos(lat2) * math.sin(lon2);
    final p2z = math.sin(lat2);
    final dot = (p1x * p2x + p1y * p2y + p1z * p2z).clamp(-1.0, 1.0);
    final omega = math.acos(dot);
    final double x, y, z;
    if (omega < 0.001) {
      x = p1x + (p2x - p1x) * t;
      y = p1y + (p2y - p1y) * t;
      z = p1z + (p2z - p1z) * t;
    } else {
      final sinO = math.sin(omega);
      final w1 = math.sin((1 - t) * omega) / sinO;
      final w2 = math.sin(t * omega) / sinO;
      x = p1x * w1 + p2x * w2;
      y = p1y * w1 + p2y * w2;
      z = p1z * w1 + p2z * w2;
    }
    final lat = math.atan2(z, math.sqrt(x * x + y * y));
    final lon = math.atan2(y, x);
    final lift = 1.0 + math.sin(t * math.pi) * 0.08;
    return _project(lat, lon, c, r * lift);
  }

  void _drawArc(
    Canvas canvas,
    PhotoGlobePin start,
    PhotoGlobePin end,
    Offset center,
    double radius,
    Paint paint, {
    double startT = 0,
    double endT = 1,
    bool dashed = false,
  }) {
    const steps = 32;
    Offset? previous;
    for (var step = 0; step <= steps; step++) {
      final t = startT + (endT - startT) * step / steps;
      final point = _projectArcStep(start, end, t, center, radius);
      if (point == null) {
        previous = null;
        continue;
      }
      if (previous != null && (!dashed || step.isEven)) {
        canvas.drawLine(previous, point, paint);
      }
      previous = point;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.41 * zoom;

    // 原型使用深色球体与柔和外围光晕，避免把页面环境色直接涂满地球。
    final haloPaint =
        Paint()
          ..shader = RadialGradient(
            colors: [
              accent.withValues(alpha: 0.22),
              stageColor.withValues(alpha: 0.02),
              Colors.transparent,
            ],
            stops: const [0, 0.55, 1],
          ).createShader(
            Rect.fromCircle(center: center, radius: radius * 1.25),
          );
    canvas.drawCircle(center, radius * 1.25, haloPaint);
    final spherePaint =
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.42, -0.48),
            radius: 1.1,
            colors: const [
              Color(0xFF2A4350),
              Color(0xFF12222B),
              Color(0xFF060B0F),
            ],
            stops: const [0, 0.58, 1],
          ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, spherePaint);

    // 经纬网格
    final gridPaint =
        Paint()
          ..color = lineColor.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;

    for (var latDeg = -60; latDeg <= 60; latDeg += 30) {
      final path = Path();
      var started = false;
      final latRad = latDeg * math.pi / 180.0;
      for (var lonDeg = 0; lonDeg <= 360; lonDeg += 10) {
        final pt = _project(latRad, lonDeg * math.pi / 180.0, center, radius);
        if (pt == null) {
          started = false;
          continue;
        }
        if (!started) {
          path.moveTo(pt.dx, pt.dy);
          started = true;
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(path, gridPaint);
    }

    for (var lonDeg = 0; lonDeg < 360; lonDeg += 30) {
      final path = Path();
      var started = false;
      final lonRad = lonDeg * math.pi / 180.0;
      for (var latDeg = -85; latDeg <= 85; latDeg += 8) {
        final pt = _project(latDeg * math.pi / 180.0, lonRad, center, radius);
        if (pt == null) {
          started = false;
          continue;
        }
        if (!started) {
          path.moveTo(pt.dx, pt.dy);
          started = true;
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(path, gridPaint);
    }

    // 原型以稀疏点阵表示陆地，不绘制国界或地名。
    final landPath = Path();
    for (final point in _globeLandDots()) {
      final projected = _project(
        point.dy * math.pi / 180,
        point.dx * math.pi / 180,
        center,
        radius,
      );
      if (projected == null) continue;
      landPath.addOval(Rect.fromCircle(center: projected, radius: 0.75));
    }
    canvas.drawPath(landPath, Paint()..color = const Color(0x8FD4ECE2));

    // 球体外轮廓
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = accentInk.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 默认显示当前地点到其他地点的淡色连线；打开 Route 后显示完整行程。
    final selectedPin =
        pins.where((pin) => pin.key == selectedPinKey).firstOrNull;
    if (routeVisible && pins.length >= 2) {
      final arcPaint =
          Paint()
            ..color = accent.withValues(alpha: 0.75)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round;
      final dashedPaint =
          Paint()
            ..color = accent.withValues(alpha: 0.34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round;
      final progress = routeProgress;
      for (var i = 0; i < pins.length - 1; i++) {
        if (progress == null) {
          _drawArc(canvas, pins[i], pins[i + 1], center, radius, arcPaint);
          continue;
        }
        final segmentProgress = (progress - i).clamp(0.0, 1.0);
        if (segmentProgress > 0) {
          _drawArc(
            canvas,
            pins[i],
            pins[i + 1],
            center,
            radius,
            arcPaint,
            endT: segmentProgress,
          );
        }
        if (segmentProgress < 1) {
          _drawArc(
            canvas,
            pins[i],
            pins[i + 1],
            center,
            radius,
            dashedPaint,
            startT: segmentProgress,
            dashed: true,
          );
        }
      }
      if (progress != null && progress < pins.length - 1) {
        final segment = progress.floor().clamp(0, pins.length - 2);
        final spark = _projectArcStep(
          pins[segment],
          pins[segment + 1],
          (progress - segment).clamp(0.0, 1.0),
          center,
          radius,
        );
        if (spark != null) {
          canvas.drawCircle(
            spark,
            7,
            Paint()..color = accent.withValues(alpha: 0.18),
          );
          canvas.drawCircle(spark, 2.4, Paint()..color = accent);
        }
      }
    } else if (selectedPin != null && pins.length > 1) {
      final connectionPaint =
          Paint()
            ..color = accent.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..strokeCap = StrokeCap.round;
      for (var i = 0; i < pins.length; i++) {
        final pin = pins[i];
        if (pin.key == selectedPin.key) continue;
        final path = Path();
        var started = false;
        const steps = 40;
        for (var step = 0; step <= steps; step++) {
          final point = _projectArcStep(
            selectedPin,
            pin,
            step / steps,
            center,
            radius,
          );
          if (point == null) {
            started = false;
            continue;
          }
          if (started) {
            path.lineTo(point.dx, point.dy);
          } else {
            path.moveTo(point.dx, point.dy);
            started = true;
          }
        }
        canvas.drawPath(path, connectionPaint);
        final spark = _projectArcStep(
          selectedPin,
          pin,
          (pulsePhase + i * 0.27) % 1.0,
          center,
          radius,
        );
        if (spark != null) {
          canvas.drawCircle(spark, 1.8, Paint()..color = accent);
        }
      }
    }

    // 发光地点针 + 28px 邻近点聚合徽章 + 脉冲光环 + 全点序号徽章（对齐原型 Globe.tsx:267-277 & globe.css）
    final clusters = _clusterGlobePins(
      pins: pins,
      selectedPinKey: selectedPinKey,
      size: size,
      lonOffset: lonOffset,
      latTilt: latTilt,
      zoom: zoom,
    );
    for (var ci = 0; ci < clusters.length; ci++) {
      final cluster = clusters[ci];
      final pt = cluster.center;
      if (cluster.pins.length > 1) {
        final clusterPhase = (pulsePhase + ci * 0.23) % 1.0;
        final ringRadius = 15.0 + clusterPhase * 16.0;
        final ringAlpha = ((1.0 - clusterPhase) * 0.65).clamp(0.0, 1.0);
        canvas.drawCircle(
          pt,
          ringRadius,
          Paint()
            ..color = accent.withValues(alpha: ringAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        canvas.drawCircle(
          pt,
          19,
          Paint()..color = accent.withValues(alpha: 0.28),
        );
        canvas.drawCircle(pt, 15, Paint()..color = accent);
        final countBadge = TextPainter(
          text: TextSpan(
            text: '${cluster.pins.length}',
            style: const TextStyle(
              color: Color(0xFF0B1410),
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        countBadge.paint(
          canvas,
          Offset(pt.dx - countBadge.width / 2, pt.dy - countBadge.height / 2),
        );
        continue;
      }

      final pin = cluster.pins.first;
      final pinIndex = pins.indexOf(pin);
      final selected = cluster.hasSelected;
      final pinPhase = (pulsePhase + pinIndex * 0.23) % 1.0;
      final ringRadius =
          (selected ? 9.0 : 6.0) + pinPhase * (selected ? 18.0 : 12.0);
      final ringAlpha = ((1.0 - pinPhase) * (selected ? 0.85 : 0.45)).clamp(
        0.0,
        1.0,
      );
      canvas.drawCircle(
        pt,
        ringRadius,
        Paint()
          ..color = accent.withValues(alpha: ringAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 1.6 : 1.1,
      );
      canvas.drawCircle(
        pt,
        selected ? 13 : 9,
        Paint()..color = accent.withValues(alpha: selected ? 0.32 : 0.22),
      );
      canvas.drawCircle(pt, selected ? 6.2 : 4.2, Paint()..color = accent);

      if (routeVisible && pinIndex >= 0) {
        canvas.drawCircle(
          Offset(pt.dx, pt.dy - 14),
          8,
          Paint()..color = Colors.white,
        );
        final ordBadge = TextPainter(
          text: TextSpan(
            text: '${pinIndex + 1}',
            style: const TextStyle(
              color: Color(0xFF0B0D0F),
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        ordBadge.paint(
          canvas,
          Offset(pt.dx - ordBadge.width / 2, pt.dy - 14 - ordBadge.height / 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PhotoGlobePainter oldDelegate) {
    return oldDelegate.lonOffset != lonOffset ||
        oldDelegate.latTilt != latTilt ||
        oldDelegate.zoom != zoom ||
        oldDelegate.pulsePhase != pulsePhase ||
        oldDelegate.routeVisible != routeVisible ||
        oldDelegate.routeProgress != routeProgress ||
        oldDelegate.selectedPinKey != selectedPinKey ||
        oldDelegate.pins != pins;
  }
}

class _GlobePinCluster {
  _GlobePinCluster({
    required this.pins,
    required this.center,
    required this.hasSelected,
  });

  final List<PhotoGlobePin> pins;
  Offset center;
  final bool hasSelected;
}

/// 屏幕空间 28px 邻近聚合：当前选中的地点针永不并入聚合簇，放大后自然拆散（对齐原型 Globe.tsx:267-277）。
List<_GlobePinCluster> _clusterGlobePins({
  required List<PhotoGlobePin> pins,
  required String? selectedPinKey,
  required Size size,
  required double lonOffset,
  required double latTilt,
  required double zoom,
}) {
  final center = Offset(size.width / 2, size.height / 2);
  final radius = math.min(size.width, size.height) * 0.41 * zoom;
  final maxScreenRadius = math.min(size.width, size.height) * 0.48;

  final visible = <(PhotoGlobePin pin, Offset pt, bool selected)>[];
  for (final pin in pins) {
    final lat = pin.latDeg * math.pi / 180.0;
    final lon = pin.lonDeg * math.pi / 180.0 - lonOffset;
    final cosLat = math.cos(lat);
    final sinLat = math.sin(lat);
    final x = cosLat * math.sin(lon);
    final y0 = sinLat;
    final z0 = cosLat * math.cos(lon);
    final y = y0 * math.cos(latTilt) - z0 * math.sin(latTilt);
    final z = y0 * math.sin(latTilt) + z0 * math.cos(latTilt);
    if (z < 0.08) continue;
    final pt = Offset(center.dx + x * radius, center.dy - y * radius);
    if ((pt - center).distance > maxScreenRadius) continue;
    visible.add((pin, pt, pin.key == selectedPinKey));
  }

  visible.sort((a, b) => (b.$3 ? 1 : 0) - (a.$3 ? 1 : 0));

  final clusters = <_GlobePinCluster>[];
  for (final item in visible) {
    if (!item.$3) {
      _GlobePinCluster? host;
      for (final c in clusters) {
        if (!c.hasSelected && (c.center - item.$2).distance < 28.0) {
          host = c;
          break;
        }
      }
      if (host != null) {
        final n = host.pins.length;
        host.pins.add(item.$1);
        host.center = Offset(
          (host.center.dx * n + item.$2.dx) / (n + 1),
          (host.center.dy * n + item.$2.dy) / (n + 1),
        );
        continue;
      }
    }
    clusters.add(
      _GlobePinCluster(
        pins: <PhotoGlobePin>[item.$1],
        center: item.$2,
        hasSelected: item.$3,
      ),
    );
  }
  return clusters;
}
