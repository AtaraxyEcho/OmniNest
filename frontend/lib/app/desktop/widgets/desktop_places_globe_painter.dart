part of 'desktop_places_globe.dart';

class _Projected {
  const _Projected(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

class _ArcPoint {
  const _ArcPoint({required this.lat, required this.lon, required this.om});
  final double lat;
  final double lon;
  final double om;
}

const double _rad = math.pi / 180;

/// 正交投影：返回 [-1, 1] 的屏幕偏移及是否朝向观察者（`Globe.tsx:56-62`）。
_Projected _project(
  double lon,
  double lat,
  double centerLon,
  double centerLat,
) {
  final dLon = (lon - centerLon) * _rad;
  final phi = lat * _rad;
  final c0 = centerLat * _rad;
  final x = math.cos(phi) * math.sin(dLon);
  final y =
      math.cos(c0) * math.sin(phi) -
      math.sin(c0) * math.cos(phi) * math.cos(dLon);
  final z =
      math.sin(c0) * math.sin(phi) +
      math.cos(c0) * math.cos(phi) * math.cos(dLon);
  return _Projected(x, -y, z);
}

/// 大圆球面插值（`Globe.tsx:46-54`）：返回 `t ∈ [0, 1]` 处的经纬度与弧长角 `om`。
_ArcPoint _arcInterpolate(
  double aLat,
  double aLon,
  double bLat,
  double bLon,
  double t,
) {
  final vaX = math.cos(aLat * _rad) * math.cos(aLon * _rad);
  final vaY = math.cos(aLat * _rad) * math.sin(aLon * _rad);
  final vaZ = math.sin(aLat * _rad);

  final vbX = math.cos(bLat * _rad) * math.cos(bLon * _rad);
  final vbY = math.cos(bLat * _rad) * math.sin(bLon * _rad);
  final vbZ = math.sin(bLat * _rad);

  final dot = (vaX * vbX + vaY * vbY + vaZ * vbZ).clamp(-1.0, 1.0);
  final om = math.max(0.0001, math.acos(dot));
  final sinOm = math.sin(om);
  final a = math.sin((1.0 - t) * om) / sinOm;
  final b = math.sin(t * om) / sinOm;
  final x = a * vaX + b * vbX;
  final y = a * vaY + b * vbY;
  final z = (a * vaZ + b * vbZ).clamp(-1.0, 1.0);
  return _ArcPoint(
    lat: math.asin(z) / _rad,
    lon: math.atan2(y, x) / _rad,
    om: om,
  );
}

/// 粗粒度大陆轮廓（`[lon, lat]` 环，对应样例 `Globe.tsx:9-22`）：仅生成点阵，不描国界。
const List<List<List<double>>> _land = [
  [
    [-168, 66],
    [-140, 70],
    [-110, 72],
    [-82, 70],
    [-62, 60],
    [-56, 50],
    [-66, 44],
    [-76, 36],
    [-81, 25],
    [-97, 22],
    [-88, 15],
    [-78, 8],
    [-92, 14],
    [-106, 22],
    [-118, 33],
    [-125, 42],
    [-125, 50],
    [-140, 59],
    [-158, 58],
    [-168, 66],
  ],
  [
    [-73, 12],
    [-60, 10],
    [-50, 0],
    [-35, -6],
    [-39, -20],
    [-50, -30],
    [-58, -38],
    [-66, -47],
    [-72, -54],
    [-75, -42],
    [-71, -20],
    [-81, -5],
    [-78, 3],
    [-73, 12],
  ],
  [
    [-52, 60],
    [-44, 60],
    [-22, 70],
    [-20, 80],
    [-45, 83],
    [-62, 80],
    [-70, 76],
    [-52, 60],
  ],
  [
    [-10, 36],
    [-9, 43],
    [-1, 48],
    [-5, 50],
    [5, 54],
    [8, 58],
    [5, 62],
    [14, 68],
    [25, 71],
    [32, 70],
    [40, 66],
    [30, 60],
    [30, 50],
    [38, 46],
    [28, 41],
    [24, 37],
    [16, 38],
    [12, 44],
    [3, 43],
    [-6, 36],
    [-10, 36],
  ],
  [
    [-17, 21],
    [-10, 31],
    [-6, 36],
    [10, 37],
    [20, 32],
    [32, 31],
    [43, 12],
    [51, 11],
    [40, -3],
    [40, -15],
    [33, -26],
    [20, -35],
    [14, -23],
    [12, -6],
    [9, 4],
    [-8, 4],
    [-17, 14],
    [-17, 21],
  ],
  [
    [28, 41],
    [40, 40],
    [50, 38],
    [60, 42],
    [70, 55],
    [60, 68],
    [80, 74],
    [110, 77],
    [140, 72],
    [170, 68],
    [160, 58],
    [141, 52],
    [135, 43],
    [122, 40],
    [121, 30],
    [108, 21],
    [100, 13],
    [104, 1],
    [98, 8],
    [92, 22],
    [80, 14],
    [73, 20],
    [66, 25],
    [57, 25],
    [48, 30],
    [36, 36],
    [28, 41],
  ],
  [
    [44, 12],
    [52, 16],
    [58, 23],
    [50, 27],
    [40, 28],
    [34, 28],
    [44, 12],
  ],
  [
    [114, -22],
    [122, -17],
    [131, -12],
    [142, -11],
    [153, -26],
    [150, -37],
    [140, -38],
    [130, -32],
    [115, -34],
    [114, -22],
  ],
  [
    [130, 31],
    [135, 33.2],
    [140, 35],
    [142, 40],
    [145, 44],
    [141.5, 45.8],
    [139.5, 40],
    [136, 37.5],
    [131, 34.5],
    [130, 31],
  ],
  [
    [-24, 63.5],
    [-14, 64.5],
    [-14, 66.3],
    [-22, 66.4],
    [-24, 63.5],
  ],
  [
    [-10, 51.5],
    [-6, 50],
    [2, 51],
    [-2, 56],
    [-5, 58.5],
    [-9, 54],
    [-10, 51.5],
  ],
  [
    [95, 5],
    [105, -6],
    [120, -9],
    [140, -3],
    [150, -8],
    [130, 1],
    [115, 4],
    [95, 5],
  ],
];

bool _inside(double lon, double lat, List<List<double>> ring) {
  var contains = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final xi = ring[i][0], yi = ring[i][1];
    final xj = ring[j][0], yj = ring[j][1];
    if ((yi > lat) != (yj > lat) &&
        lon < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
      contains = !contains;
    }
  }
  return contains;
}

class _UnitVec {
  const _UnitVec(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

List<_UnitVec>? _landUnitCache;
List<List<_UnitVec>>? _graticuleCache;

_UnitVec _toUnitVec(double lon, double lat) {
  final phi = lat * _rad;
  final lam = lon * _rad;
  final cosPhi = math.cos(phi);
  return _UnitVec(
    cosPhi * math.cos(lam),
    cosPhi * math.sin(lam),
    math.sin(phi),
  );
}

/// 点阵大陆预计算 3D 单位球向量：纬度步长 2°，经度按余弦补偿。
/// 渲染每帧仅做 3×3 矩阵投影，零三角函数开销。
List<_UnitVec> _landUnitDots() {
  final cached = _landUnitCache;
  if (cached != null) {
    return cached;
  }
  final dots = <_UnitVec>[];
  for (var lat = -80.0; lat <= 84; lat += 2) {
    final step = 2 / math.max(0.25, math.cos(lat * _rad));
    for (var lon = -180.0; lon < 180; lon += step) {
      if (_land.any((ring) => _inside(lon, lat, ring))) {
        dots.add(_toUnitVec(lon, lat));
      }
    }
  }
  return _landUnitCache = dots;
}

/// 30° 经纬网预计算 3D 单位球向量环，避免拖动旋转每帧重复构造顶点与三角函数。
List<List<_UnitVec>> _graticuleRings() {
  final cached = _graticuleCache;
  if (cached != null) {
    return cached;
  }
  final rings = <List<_UnitVec>>[];
  for (var ringLat = -60.0; ringLat <= 60.0; ringLat += 30.0) {
    rings.add([
      for (var i = 0; i <= 72; i++) _toUnitVec(-180.0 + i * 5.0, ringLat),
    ]);
  }
  for (var ringLon = -180.0; ringLon < 180.0; ringLon += 30.0) {
    rings.add([
      for (var i = 0; i <= 36; i++) _toUnitVec(ringLon, -90.0 + i * 5.0),
    ]);
  }
  return _graticuleCache = rings;
}

/// 逐层对齐样例 `Globe.tsx:164-247` 的立体点阵地球画笔：
/// 外圈大气光晕 + 立体光照球体 + 30° 经纬网 + 大陆点阵 +
/// 大圆航线弧（默认带流星火花 / 路线模式区分已飞实线与未飞虚线及飞行信标）+ 镜面暗角高光。
class _GlobePainter extends CustomPainter {
  const _GlobePainter({
    required this.lon,
    required this.lat,
    required this.radius,
    required this.zoom,
    required this.isDark,
    required this.accent,
    required this.places,
    required this.selectedPlace,
    required this.routeOn,
    required this.routePlaces,
    required this.flightProgress,
    required this.sparkPhase,
  });

  final double lon;
  final double lat;
  final double radius;
  final double zoom;
  final bool isDark;
  final Color accent;
  final List<DesktopGlobePlace> places;
  final DesktopGlobePlace? selectedPlace;
  final bool routeOn;
  final List<DesktopGlobePlace> routePlaces;
  final double? flightProgress;
  final double sparkPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    if (radius <= 0 || size.isEmpty) {
      return;
    }

    final bounds = Offset.zero & size;
    final zoomed = zoom > 1.02;
    canvas.save();
    // 对齐 HTML `<canvas width={size} height={size}>`：严格裁切在舞台内，
    // 缩放后杜绝放大球体溢漏到外框之外。
    canvas.clipRect(bounds);
    if (zoomed) {
      canvas.saveLayer(bounds, Paint());
    }

    final cosL = math.cos(lon * _rad);
    final sinL = math.sin(lon * _rad);
    final cosP = math.cos(lat * _rad);
    final sinP = math.sin(lat * _rad);

    // 1. 外圈大气光晕（Globe.tsx:174-176）
    final haloRadius = radius * 1.2;
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          stops: const [0.75, 1.0],
          colors: [
            isDark
                ? const Color.fromRGBO(130, 200, 225, 0.22)
                : const Color.fromRGBO(90, 150, 170, 0.22),
            const Color.fromRGBO(130, 200, 225, 0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: haloRadius)),
    );

    // 2. 立体光照球体 + 描边（Globe.tsx:177-181）
    final bodyShader = RadialGradient(
      center: const Alignment(-0.4, -0.45),
      radius: 1.05,
      stops: const [0.0, 0.55, 1.0],
      colors:
          isDark
              ? const [Color(0xFF2A4350), Color(0xFF12222B), Color(0xFF060B0F)]
              : const [Color(0xFFFFFFFF), Color(0xFFDBE7E4), Color(0xFFAEBFBD)],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, Paint()..shader = bodyShader);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color =
            isDark
                ? const Color.fromRGBO(170, 215, 230, 0.38)
                : const Color.fromRGBO(40, 70, 70, 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 3. 30° 经纬网（Globe.tsx:183-186）：合批为单条 Path 一次提交。
    final gridPath = Path();
    for (final ring in _graticuleRings()) {
      var pen = false;
      for (final v in ring) {
        final rx = v.x * cosL + v.y * sinL;
        final sz = sinP * v.z + cosP * rx;
        if (sz <= 0) {
          pen = false;
          continue;
        }
        final sx = v.y * cosL - v.x * sinL;
        final sy = sinP * rx - cosP * v.z;
        final x = center.dx + sx * radius;
        final y = center.dy + sy * radius;
        if (pen) {
          gridPath.lineTo(x, y);
        } else {
          gridPath.moveTo(x, y);
          pen = true;
        }
      }
    }
    canvas.drawPath(
      gridPath,
      Paint()
        ..color =
            isDark
                ? const Color.fromRGBO(170, 215, 230, 0.13)
                : const Color.fromRGBO(40, 70, 70, 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );

    // 4. 大陆点阵（Globe.tsx:188-192）：按法向深度分 4 档合批为 4 次 drawPoints，
    // 兼顾半球立体层次感与 60fps 零卡顿拖拽性能。
    final landColor =
        isDark ? const Color(0xFFD4ECE2) : const Color(0xFF2B4A42);
    final zoomDotFactor = 0.75 + 0.25 * zoom;
    final b0 = <Offset>[];
    final b1 = <Offset>[];
    final b2 = <Offset>[];
    final b3 = <Offset>[];
    final clipLimit = size.shortestSide * 0.54;
    for (final v in _landUnitDots()) {
      final rx = v.x * cosL + v.y * sinL;
      final sz = sinP * v.z + cosP * rx;
      if (sz <= 0.02) {
        continue;
      }
      final sx = v.y * cosL - v.x * sinL;
      final sy = sinP * rx - cosP * v.z;
      final dx = sx * radius;
      final dy = sy * radius;
      // 放大状态下快速剔除画布边界外的点，减少无效顶点提交。
      if (dx.abs() > clipLimit || dy.abs() > clipLimit) {
        continue;
      }
      final pt = Offset(center.dx + dx, center.dy + dy);
      if (sz < 0.28) {
        b0.add(pt);
      } else if (sz < 0.55) {
        b1.add(pt);
      } else if (sz < 0.80) {
        b2.add(pt);
      } else {
        b3.add(pt);
      }
    }
    final dotPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
    void flushBucket(List<Offset> pts, double alpha, double diameter) {
      if (pts.isEmpty) {
        return;
      }
      dotPaint
        ..color = landColor.withValues(alpha: alpha)
        ..strokeWidth = diameter * zoomDotFactor;
      canvas.drawPoints(PointMode.points, pts, dotPaint);
    }

    flushBucket(b0, 0.25, 1.35);
    flushBucket(b1, 0.40, 1.65);
    flushBucket(b2, 0.54, 1.95);
    flushBucket(b3, 0.68, 2.25);

    // 5. 航线与大圆弧（Globe.tsx:194-242）
    if (routeOn && routePlaces.length > 1) {
      _paintRouteArcs(canvas, center);
    } else if (places.length > 1) {
      _paintConnectionArcs(canvas, center);
    }

    // 6. 镜面高光与边缘暗角（Globe.tsx:244-246）
    final rimShader = RadialGradient(
      center: const Alignment(-0.45, -0.5),
      radius: 1.0,
      stops: const [0.0, 0.6, 1.0],
      colors: [
        const Color.fromRGBO(255, 255, 255, 0.12),
        const Color.fromRGBO(255, 255, 255, 0.0),
        isDark
            ? const Color.fromRGBO(0, 0, 0, 0.35)
            : const Color.fromRGBO(20, 50, 50, 0.14),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, Paint()..shader = rimShader);

    // 7. 缩放超过 1.02× 时在画布离屏层内施加径向边缘羽化（对齐 polish.css:794），
    // 在 0.495*size 处平滑消隐至透明，彻底消除硬方形切边且不影响上层地标卡。
    if (zoomed) {
      canvas.drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const RadialGradient(
            radius: 0.5,
            stops: [0.76, 0.99],
            colors: [Colors.black, Colors.transparent],
          ).createShader(bounds),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintRouteArcs(Canvas canvas, Offset center) {
    final fp = flightProgress;
    for (var i = 0; i < routePlaces.length - 1; i++) {
      final a = routePlaces[i];
      final b = routePlaces[i + 1];
      if (fp == null || i + 1 <= fp) {
        _drawArcSegment(
          canvas,
          center,
          a,
          b,
          from: 0,
          to: 1,
          dashed: false,
          alpha: fp == null ? 0.75 : 0.90,
          width: 1.6,
        );
      } else if (i < fp) {
        final fr = (fp - i).clamp(0.0, 1.0);
        _drawArcSegment(
          canvas,
          center,
          a,
          b,
          from: 0,
          to: fr,
          dashed: false,
          alpha: 0.95,
          width: 1.8,
        );
        _drawArcSegment(
          canvas,
          center,
          a,
          b,
          from: fr,
          to: 1,
          dashed: true,
          alpha: 0.30,
          width: 1.0,
        );
      } else {
        _drawArcSegment(
          canvas,
          center,
          a,
          b,
          from: 0,
          to: 1,
          dashed: true,
          alpha: 0.30,
          width: 1.0,
        );
      }
    }

    // 飞行模式中的实时光晕信标（Globe.tsx:212-220）
    if (fp != null) {
      final legIndex = fp.floor().clamp(0, routePlaces.length - 2);
      final legT = (fp - legIndex).clamp(0.0, 1.0);
      final w = _arcInterpolate(
        routePlaces[legIndex].latitude,
        routePlaces[legIndex].longitude,
        routePlaces[legIndex + 1].latitude,
        routePlaces[legIndex + 1].longitude,
        legT,
      );
      final q = _project(w.lon, w.lat, lon, lat);
      if (q.z > 0) {
        final lift =
            1.0 + 0.16 * math.sin(math.pi * legT) * math.min(1.0, w.om);
        final pos = Offset(
          center.dx + q.x * radius * lift,
          center.dy + q.y * radius * lift,
        );
        canvas.drawCircle(
          pos,
          16,
          Paint()
            ..shader = RadialGradient(
              colors: [
                accent.withValues(alpha: 0.55),
                accent.withValues(alpha: 0.0),
              ],
            ).createShader(Rect.fromCircle(center: pos, radius: 16)),
        );
        canvas.drawCircle(pos, 3, Paint()..color = Colors.white);
      }
    }
  }

  void _paintConnectionArcs(Canvas canvas, Offset center) {
    final origin = selectedPlace ?? places.first;
    final sparkPaint = Paint()..color = accent.withValues(alpha: 0.90);
    for (var bi = 0; bi < places.length; bi++) {
      final b = places[bi];
      if (b.name == origin.name) {
        continue;
      }
      final mid = _arcInterpolate(
        origin.latitude,
        origin.longitude,
        b.latitude,
        b.longitude,
        0.5,
      );
      if (mid.om < 0.01) {
        continue;
      }
      _drawArcSegment(
        canvas,
        center,
        origin,
        b,
        from: 0,
        to: 1,
        dashed: true,
        alpha: 0.28,
        width: 1.0,
        steps: 40,
      );
      final spT = (sparkPhase * 0.18 + bi * 0.27) % 1.0;
      final sp = _arcInterpolate(
        origin.latitude,
        origin.longitude,
        b.latitude,
        b.longitude,
        spT,
      );
      final q = _project(sp.lon, sp.lat, lon, lat);
      if (q.z > 0) {
        final lift =
            1.0 + 0.16 * math.sin(math.pi * spT) * math.min(1.0, sp.om);
        canvas.drawCircle(
          Offset(
            center.dx + q.x * radius * lift,
            center.dy + q.y * radius * lift,
          ),
          1.8,
          sparkPaint,
        );
      }
    }
  }

  void _drawArcSegment(
    Canvas canvas,
    Offset center,
    DesktopGlobePlace a,
    DesktopGlobePlace b, {
    required double from,
    required double to,
    required bool dashed,
    required double alpha,
    required double width,
    int steps = 48,
  }) {
    final startIdx = (from * steps).round();
    final endIdx = (to * steps).round();
    if (endIdx <= startIdx) {
      return;
    }
    final paint =
        Paint()
          ..color = accent.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round;

    final path = Path();
    var pen = false;
    Offset? prev;
    var dashCarry = 0.0;
    var drawing = true;
    const dashOn = 2.4;
    const dashOff = 4.2;

    for (var i = startIdx; i <= endIdx; i++) {
      final t = i / steps;
      final w = _arcInterpolate(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
        t,
      );
      final q = _project(w.lon, w.lat, lon, lat);
      if (q.z <= 0) {
        pen = false;
        prev = null;
        continue;
      }
      final lift = 1.0 + 0.16 * math.sin(math.pi * t) * math.min(1.0, w.om);
      final curr = Offset(
        center.dx + q.x * radius * lift,
        center.dy + q.y * radius * lift,
      );
      if (!dashed) {
        if (pen) {
          path.lineTo(curr.dx, curr.dy);
        } else {
          path.moveTo(curr.dx, curr.dy);
          pen = true;
        }
        continue;
      }
      // 沿采样顶点直接步进绘制虚线，消除每帧 `computeMetrics()` / `extractPath()` 的原生对象分配。
      if (prev != null) {
        var segStart = prev;
        var remaining = (curr - prev).distance;
        if (remaining > 0.001) {
          final ux = (curr.dx - prev.dx) / remaining;
          final uy = (curr.dy - prev.dy) / remaining;
          while (remaining > 0.001) {
            final targetLen = (drawing ? dashOn : dashOff) - dashCarry;
            final stepLen = math.min(remaining, targetLen);
            final segEnd = Offset(
              segStart.dx + ux * stepLen,
              segStart.dy + uy * stepLen,
            );
            if (drawing) {
              path.moveTo(segStart.dx, segStart.dy);
              path.lineTo(segEnd.dx, segEnd.dy);
            }
            segStart = segEnd;
            remaining -= stepLen;
            dashCarry += stepLen;
            if (dashCarry + 0.001 >= (drawing ? dashOn : dashOff)) {
              drawing = !drawing;
              dashCarry = 0.0;
            }
          }
        }
      }
      prev = curr;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GlobePainter oldDelegate) =>
      oldDelegate.lon != lon ||
      oldDelegate.lat != lat ||
      oldDelegate.radius != radius ||
      oldDelegate.zoom != zoom ||
      oldDelegate.isDark != isDark ||
      oldDelegate.accent != accent ||
      oldDelegate.selectedPlace?.name != selectedPlace?.name ||
      oldDelegate.routeOn != routeOn ||
      oldDelegate.flightProgress != flightProgress ||
      oldDelegate.sparkPhase != sparkPhase ||
      oldDelegate.places.length != places.length;
}
