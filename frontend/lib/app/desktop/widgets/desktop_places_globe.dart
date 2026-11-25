import 'dart:math' as math;
import 'dart:ui' show FontFeature, PointMode;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/domain/photo.dart';

part 'desktop_places_globe_painter.dart';
part 'desktop_places_globe_pins.dart';
part 'desktop_places_globe_zoom.dart';

/// 地点（样例 `Globe.tsx` 的 `GlobePlace`）：名称、照片数、经纬度与封面图。
class DesktopGlobePlace {
  const DesktopGlobePlace({
    required this.name,
    required this.count,
    required this.latitude,
    required this.longitude,
    this.coverPhoto,
  });

  final String name;
  final int count;
  final double latitude;
  final double longitude;
  final PhotoItem? coverPhoto;
}

class _FlightState {
  _FlightState({
    required this.legIndex,
    required this.startMs,
    required this.durMs,
  });

  int legIndex;
  int startMs;
  final int durMs;
}

/// 交互式 3D 立体点阵地球（完整对齐样例 `Globe.tsx` 与 `polish.css:722-829`）：
/// - 立体光照球体 + 外圈大气光晕 + 30° 经纬网 + 大陆点阵 + 镜面暗角
/// - 默认大圆虚线弧与流星火花；支持「路线」与「飞越路线」大圆航线飞行
/// - 拖拽物理惯性 + 空闲缓慢自转 + 双击 / Ctrl+滚轮 / 双指捏合缩放 (1.0×~4.0×)
/// - 邻近地标自动聚合点击展开 + 底部统一浮动毛玻璃控制胶囊与悬停提示
/// - 键盘 `←`/`→` 切换地点、`+`/`-` 缩放、`Esc` 停止飞行
class DesktopPlacesGlobe extends StatefulWidget {
  const DesktopPlacesGlobe({
    required this.places,
    required this.selected,
    required this.onSelect,
    this.routeOrder,
    this.autoRotateByDefault = false,
    this.heroTheme = false,
    super.key,
  });

  final List<DesktopGlobePlace> places;
  final String? selected;
  final ValueChanged<String> onSelect;

  /// 旅行路线顺序（按地点名排列，缺省沿用 `places` 顺序）。
  final List<String>? routeOrder;

  /// 是否默认开启空闲自转（减动效开启时自动关闭）。
  final bool autoRotateByDefault;

  /// 置于 `.pl-hero` 沉浸背景内时启用样例玻璃色阶。
  final bool heroTheme;

  @override
  State<DesktopPlacesGlobe> createState() => _DesktopPlacesGlobeState();
}

class _DesktopPlacesGlobeState extends State<DesktopPlacesGlobe>
    with TickerProviderStateMixin {
  static const double _minZoom = 1.0;
  static const double _maxZoom = 4.0;

  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(DesktopMotion.globeTurn),
  );
  late final AnimationController _ping = AnimationController(
    vsync: this,
    duration: DesktopMotion.placePing,
  );
  late final Ticker _loopTicker = createTicker(_onLoopTick);

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _lon = 12;
  double _lat = 18;
  double _zoom = 1.0;
  double _zoomTarget = 1.0;
  double _scaleStartZoom = 1.0;

  bool _auto = false;
  bool _autoInitialized = false;
  bool _routeOn = false;
  bool _dragging = false;
  bool _turning = false;
  String? _hoveredPlace;

  // 拖拽惯性速度（deg/ms）与暂停自转时间戳（ms）
  Offset _vel = Offset.zero;
  int _pausedUntilMs = 0;
  int _lastTickMs = 0;
  int _lastDragMs = 0;
  double _sparkPhase = 0;

  // 航线飞行状态
  _FlightState? _flight;
  double? _flightProgress;

  int get _nowMs => DateTime.now().millisecondsSinceEpoch;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  DesktopGlobePlace? get _selectedPlace {
    if (widget.places.isEmpty) {
      return null;
    }
    return widget.places
            .where((entry) => entry.name == widget.selected)
            .firstOrNull ??
        widget.places.first;
  }

  List<DesktopGlobePlace> get _routePlaces {
    final order = widget.routeOrder;
    if (order == null || order.isEmpty) {
      return widget.places;
    }
    final byName = {for (final p in widget.places) p.name: p};
    final result = <DesktopGlobePlace>[];
    for (final name in order) {
      final found = byName.remove(name);
      if (found != null) {
        result.add(found);
      }
    }
    result.addAll(byName.values);
    return result;
  }

  void _handleTurnTick() {
    final t = Curves.easeOutCubic.transform(_turn.value);
    setState(() {
      _lon = _from.dx + (_to.dx - _from.dx) * t;
      _lat = _from.dy + (_to.dy - _from.dy) * t;
    });
  }

  void _handleTurnStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _turning = _flight != null;
      _pausedUntilMs = _nowMs + 4000;
      _syncLoopTicker();
    }
  }

  @override
  void initState() {
    super.initState();
    _turn
      ..addListener(_handleTurnTick)
      ..addStatusListener(_handleTurnStatus);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _facePlace(_selectedPlace, animate: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_autoInitialized) {
      _autoInitialized = true;
      _auto = widget.autoRotateByDefault && !_reduceMotion;
    }
    _syncPing();
    _syncLoopTicker();
  }

  @override
  void didUpdateWidget(DesktopPlacesGlobe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      if (_flight == null) {
        _facePlace(_selectedPlace, animate: true);
      }
    } else if (oldWidget.places.isEmpty && widget.places.isNotEmpty) {
      _facePlace(_selectedPlace, animate: false);
    }
    _syncPing();
    _syncLoopTicker();
  }

  void _syncPing() {
    if (widget.selected == null || _reduceMotion) {
      if (_ping.isAnimating) {
        _ping.stop();
      }
      _ping.value = 0;
      return;
    }
    if (!_ping.isAnimating) {
      _ping.repeat();
    }
  }

  bool get _needsLoopTicker {
    if (_reduceMotion) {
      return false;
    }
    return _auto ||
        _flight != null ||
        _vel.distance > 0.003 ||
        (_zoomTarget - _zoom).abs() > 0.003;
  }

  void _syncLoopTicker() {
    if (!mounted) {
      return;
    }
    if (_needsLoopTicker) {
      if (!_loopTicker.isActive) {
        _lastTickMs = _nowMs;
        _loopTicker.start();
      }
    } else if (_loopTicker.isActive) {
      _loopTicker.stop();
    }
  }

  void _onLoopTick(Duration _) {
    if (!mounted) {
      return;
    }
    final now = _nowMs;
    final dt = (_lastTickMs == 0 ? 16 : (now - _lastTickMs)).clamp(1, 50);
    _lastTickMs = now;
    var dirty = false;

    // 1. 平滑缩放插值（Globe.tsx:107）
    final dz = _zoomTarget - _zoom;
    if (dz.abs() > 0.003) {
      _zoom += dz * math.min(1.0, dt / 110.0);
      dirty = true;
    } else if (_zoom != _zoomTarget) {
      _zoom = _zoomTarget;
      dirty = true;
    }

    // 2. 火花相位推进
    if (!_routeOn && widget.places.length > 1) {
      _sparkPhase += dt / 1000.0;
      dirty = true;
    }

    // 3. 路线飞行 / 拖拽惯性 / 空闲自转（Globe.tsx:108-126）
    final fl = _flight;
    if (fl != null) {
      final legs = _routePlaces;
      if (fl.legIndex + 1 < legs.length && now >= fl.startMs) {
        final a = legs[fl.legIndex];
        final b = legs[fl.legIndex + 1];
        final k = ((now - fl.startMs) / fl.durMs).clamp(0.0, 1.0);
        final e = k < 0.5 ? 2 * k * k : 1 - math.pow(-2 * k + 2, 2) / 2;
        final pt = _arcInterpolate(
          a.latitude,
          a.longitude,
          b.latitude,
          b.longitude,
          e,
        );
        _lon = pt.lon;
        _lat = (pt.lat * 0.6).clamp(-25.0, 55.0);
        _flightProgress = fl.legIndex + e;
        dirty = true;
        if (k >= 1.0) {
          widget.onSelect(b.name);
          if (fl.legIndex + 2 < legs.length) {
            _flight = _FlightState(
              legIndex: fl.legIndex + 1,
              startMs: now + 800,
              durMs: fl.durMs,
            );
          } else {
            _flight = null;
            _turning = false;
            _flightProgress = null;
            _zoomTarget = 1.0;
            _pausedUntilMs = now + 4000;
          }
        }
      }
    } else if (!_dragging && !_turning) {
      if (_vel.dx.abs() > 0.003 || _vel.dy.abs() > 0.003) {
        _lon += _vel.dx * dt;
        _lat = (_lat + _vel.dy * dt).clamp(-70.0, 70.0);
        final decay = math.exp(-dt / 380.0);
        _vel = Offset(_vel.dx * decay, _vel.dy * decay);
        dirty = true;
      } else {
        _vel = Offset.zero;
        if (_auto && _hoveredPlace == null && now > _pausedUntilMs) {
          _lon += dt * 0.005;
          dirty = true;
        }
      }
    }

    if (dirty) {
      setState(() {});
    }
    if (!_needsLoopTicker && _loopTicker.isActive) {
      _loopTicker.stop();
    }
  }

  void _setZoomTarget(double target) {
    final clamped = target.clamp(_minZoom, _maxZoom);
    if (_reduceMotion) {
      setState(() {
        _zoom = clamped;
        _zoomTarget = clamped;
      });
      return;
    }
    _zoomTarget = clamped;
    _syncLoopTicker();
  }

  void _zoomBy(double factor) => _setZoomTarget(_zoomTarget * factor);

  void _resetZoomAndCenter() {
    _stopFlight();
    _setZoomTarget(1.0);
    _facePlace(_selectedPlace, animate: true);
  }

  void _stopFlight() {
    if (_flight == null && _flightProgress == null) {
      return;
    }
    setState(() {
      _flight = null;
      _turning = false;
      _flightProgress = null;
    });
    _syncLoopTicker();
  }

  void _startFlight() {
    final legs = _routePlaces;
    if (legs.length < 2) {
      return;
    }
    setState(() {
      _routeOn = true;
      _auto = false;
      _vel = Offset.zero;
      _turning = true;
      _flightProgress = 0;
      _flight = _FlightState(legIndex: 0, startMs: _nowMs + 1300, durMs: 2600);
    });
    _setZoomTarget(1.5);
    _facePlace(legs.first, animate: true);
    widget.onSelect(legs.first.name);
    _syncLoopTicker();
  }

  void _facePlace(DesktopGlobePlace? place, {required bool animate}) {
    if (place == null) {
      return;
    }
    _faceLatLon(place.latitude, place.longitude, animate: animate);
  }

  void _faceLatLon(double lat, double lon, {required bool animate}) {
    final targetLat = (lat * 0.6).clamp(-25.0, 55.0);
    _vel = Offset.zero;
    if (!animate || _reduceMotion) {
      _turn.stop();
      _turning = _flight != null;
      _lon = lon;
      _lat = targetLat;
      if (mounted) {
        setState(() {});
      }
      return;
    }
    _turning = true;
    _from = Offset(_lon, _lat);
    final dLon = (lon - _lon + 540) % 360 - 180;
    _to = Offset(_lon + dLon, targetLat);
    _turn.forward(from: 0);
  }

  void _openCluster(_PinCluster cluster) {
    _stopFlight();
    final avgLat =
        cluster.items.fold<double>(0, (s, item) => s + item.place.latitude) /
        cluster.items.length;
    final avgLon =
        cluster.items.fold<double>(0, (s, item) => s + item.place.longitude) /
        cluster.items.length;
    _pausedUntilMs = _nowMs + 5000;
    _faceLatLon(avgLat, avgLon, animate: true);
    _zoomBy(2.0);
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) {
      return false;
    }
    // 焦点位于输入框或存在弹窗遮罩时让位，不劫持键盘事件。
    final primaryFocus = FocusManager.instance.primaryFocus;
    if (primaryFocus?.context?.widget is EditableText) {
      return false;
    }
    final modalRoute = ModalRoute.of(context);
    if (modalRoute != null && !modalRoute.isCurrent) {
      return false;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && _flight != null) {
      _stopFlight();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowLeft) {
      if (widget.places.length < 2) {
        return false;
      }
      _stopFlight();
      final idx = widget.places.indexWhere((p) => p.name == widget.selected);
      final base = idx < 0 ? 0 : idx;
      final delta = key == LogicalKeyboardKey.arrowRight ? 1 : -1;
      final next =
          widget.places[(base + delta + widget.places.length) %
              widget.places.length];
      widget.onSelect(next.name);
      return true;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(1.4);
      return true;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(1 / 1.4);
      return true;
    }
    return false;
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      if (!HardwareKeyboard.instance.isControlPressed &&
          !HardwareKeyboard.instance.isMetaPressed) {
        return;
      }
      GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
        final dy = (resolved as PointerScrollEvent).scrollDelta.dy;
        if (dy != 0) {
          _setZoomTarget(_zoomTarget * math.exp(-dy * 0.0025));
        }
      });
    } else if (event is PointerScaleEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
        final scale = (resolved as PointerScaleEvent).scale;
        if (scale > 0) {
          _setZoomTarget(_zoomTarget * scale);
        }
      });
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _loopTicker.dispose();
    _turn
      ..removeListener(_handleTurnTick)
      ..removeStatusListener(_handleTurnStatus)
      ..dispose();
    _ping.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final routeList = _routePlaces;
    final routeOrderIndex = <String, int>{
      for (var i = 0; i < routeList.length; i++) routeList[i].name: i + 1,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 480.0;
        final maxH =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 480.0;
        final size = math.min(maxW, maxH).clamp(280.0, 560.0);
        final radius = size * 0.42 * _zoom;
        final center = size / 2;

        // 投射可见地标，并按样例 28px 阈值合并邻近非选中地标（Globe.tsx:267-277）。
        final vis = <_ProjectedPinItem>[];
        for (final place in widget.places) {
          final q = _project(place.longitude, place.latitude, _lon, _lat);
          final x = center + q.x * radius;
          final y = center + q.y * radius;
          if (q.z > 0.08 &&
              math.sqrt(math.pow(x - center, 2) + math.pow(y - center, 2)) <
                  size * 0.47) {
            vis.add(_ProjectedPinItem(place: place, q: q, x: x, y: y));
          }
        }
        vis.sort((a, b) {
          final aSel = a.place.name == widget.selected ? 1 : 0;
          final bSel = b.place.name == widget.selected ? 1 : 0;
          return bSel.compareTo(aSel);
        });

        final clusters = <_PinCluster>[];
        for (final item in vis) {
          final isSel = item.place.name == widget.selected;
          _PinCluster? host;
          if (!isSel) {
            for (final candidate in clusters) {
              if (!candidate.selected) {
                final dist = math.sqrt(
                  math.pow(candidate.x - item.x, 2) +
                      math.pow(candidate.y - item.y, 2),
                );
                if (dist < 28) {
                  host = candidate;
                  break;
                }
              }
            }
          }
          if (host != null) {
            host.items.add(item);
            host.x =
                host.items.fold<double>(0, (s, e) => s + e.x) /
                host.items.length;
            host.y =
                host.items.fold<double>(0, (s, e) => s + e.y) /
                host.items.length;
          } else {
            clusters.add(
              _PinCluster(
                items: [item],
                x: item.x,
                y: item.y,
                z: item.q.z,
                selected: isSel,
              ),
            );
          }
        }

        // 选中或悬停的 Pin 置顶，确保 .pin-card 不被其他点遮挡。
        clusters.sort((a, b) {
          int rank(_PinCluster c) {
            if (c.items.length == 1 &&
                c.items.first.place.name == _hoveredPlace) {
              return 2;
            }
            return c.selected ? 1 : 0;
          }

          return rank(a).compareTo(rank(b));
        });

        final chipOnBg =
            widget.heroTheme
                ? (skin.isDark ? DesktopPalette.onStage : skin.text)
                : skin.text;
        final chipOnFg =
            widget.heroTheme
                ? (skin.isDark
                    ? DesktopPalette.placesHeroChipInkDark
                    : DesktopPalette.onStage)
                : skin.bg;

        Widget stage = SizedBox(
          width: size,
          height: size,
          child: Listener(
            onPointerSignal: _handlePointerSignal,
            child: MouseRegion(
              cursor:
                  _dragging
                      ? SystemMouseCursors.grabbing
                      : SystemMouseCursors.grab,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: () {
                  if (_hoveredPlace == null) {
                    _setZoomTarget(_zoomTarget > 1.5 ? 1.0 : 2.0);
                  }
                },
                onScaleStart: (_) {
                  _stopFlight();
                  _turn.stop();
                  _turning = false;
                  _vel = Offset.zero;
                  _scaleStartZoom = _zoomTarget;
                  _lastDragMs = _nowMs;
                  if (!_dragging) {
                    setState(() => _dragging = true);
                  }
                },
                onScaleUpdate: (details) {
                  _turn.stop();
                  if ((details.scale - 1.0).abs() > 0.002) {
                    _setZoomTarget(_scaleStartZoom * details.scale);
                  }
                  final delta = details.focalPointDelta;
                  if (delta != Offset.zero) {
                    final now = _nowMs;
                    final dt = math.max(1, now - _lastDragMs);
                    _lastDragMs = now;
                    final k = (110.0 / size / _zoom) * 1.6;
                    final vx = -delta.dx * k / dt;
                    final vy = delta.dy * k / dt;
                    _vel = Offset(
                      vx * 0.6 + _vel.dx * 0.4,
                      vy * 0.6 + _vel.dy * 0.4,
                    );
                    setState(() {
                      _lon -= delta.dx * k;
                      _lat = (_lat + delta.dy * k).clamp(-70.0, 70.0);
                    });
                  }
                },
                onScaleEnd: (_) {
                  final stale = _nowMs - _lastDragMs > 90;
                  if (stale) {
                    _vel = Offset.zero;
                  }
                  _pausedUntilMs = _nowMs + 3500;
                  if (_dragging) {
                    setState(() => _dragging = false);
                  }
                  _syncLoopTicker();
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        key: const ValueKey('places-globe-canvas'),
                        child: CustomPaint(
                          painter: _GlobePainter(
                            lon: _lon,
                            lat: _lat,
                            radius: radius,
                            zoom: _zoom,
                            isDark: skin.isDark,
                            accent: skin.accent,
                            places: widget.places,
                            selectedPlace: _selectedPlace,
                            routeOn: _routeOn,
                            routePlaces: routeList,
                            flightProgress: _flightProgress,
                            sparkPhase: _sparkPhase,
                          ),
                        ),
                      ),
                    ),
                    for (final cluster in clusters)
                      if (cluster.items.length > 1)
                        _GlobeClusterPin(
                          key: ValueKey(
                            'globe-cluster-${cluster.items.map((e) => e.place.name).join('|')}',
                          ),
                          cluster: cluster,
                          accent: skin.accent,
                          accentInk: skin.accentInk,
                          popColor: skin.pop,
                          line2Color: skin.line2,
                          textColor: skin.text,
                          text3Color: skin.text3,
                          shadow: skin.shadow,
                          zoomInHint: isZh ? '点击放大' : 'Click to zoom in',
                          onTap: () => _openCluster(cluster),
                        )
                      else
                        _GlobePin(
                          key: ValueKey(
                            'globe-pin-${cluster.items.first.place.name}',
                          ),
                          place: cluster.items.first.place,
                          position: Offset(cluster.x, cluster.y),
                          pinOpacity: (cluster.z * 3.0).clamp(0.0, 1.0),
                          selected: cluster.selected,
                          hovered:
                              cluster.items.first.place.name == _hoveredPlace,
                          routeOrder:
                              _routeOn
                                  ? routeOrderIndex[cluster
                                      .items
                                      .first
                                      .place
                                      .name]
                                  : null,
                          ping: _ping,
                          accent: skin.accent,
                          popColor: skin.pop,
                          line2Color: skin.line2,
                          textColor: skin.text,
                          text3Color: skin.text3,
                          chipOnBg: chipOnBg,
                          chipOnFg: chipOnFg,
                          shadow: skin.shadow,
                          countLabel: l10n.desktopPhotosPlaceCount(
                            cluster.items.first.place.count,
                          ),
                          onHoverChanged: (hovering) {
                            setState(() {
                              if (hovering) {
                                _hoveredPlace = cluster.items.first.place.name;
                              } else if (_hoveredPlace ==
                                  cluster.items.first.place.name) {
                                _hoveredPlace = null;
                              }
                            });
                          },
                          onTap: () {
                            _stopFlight();
                            widget.onSelect(cluster.items.first.place.name);
                          },
                        ),
                  ],
                ),
              ),
            ),
          ),
        );

        // 径向羽化遮罩已下沉至 `_GlobePainter` 画布内部执行：
        // 避免组件级 ShaderMask 与悬浮地标卡合成冲突产生硬方形黑/白遮罩块。
        return SizedBox(
          width: maxW,
          height: maxH,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              stage,
              Positioned(
                bottom: 4,
                child: _GlobeControlBar(
                  heroTheme: widget.heroTheme,
                  autoRotate: _auto,
                  routeOn: _routeOn,
                  canShowRoute: widget.places.length >= 2,
                  flying: _flight != null,
                  zoom: _zoom,
                  canZoomOut: _zoom > _minZoom + 0.01,
                  canZoomIn: _zoom < _maxZoom - 0.05,
                  onToggleAuto: () {
                    setState(() => _auto = !_auto);
                    _syncLoopTicker();
                  },
                  onToggleRoute: () {
                    if (_routeOn) {
                      _stopFlight();
                    }
                    setState(() => _routeOn = !_routeOn);
                  },
                  onToggleFlight: () {
                    if (_flight != null) {
                      _stopFlight();
                    } else {
                      _startFlight();
                    }
                  },
                  onZoomOut: () => _zoomBy(1 / 1.6),
                  onResetZoom: _resetZoomAndCenter,
                  onZoomIn: () => _zoomBy(1.6),
                  isZh: isZh,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
