import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import '../../core/theme/app_colors.dart';

/// Controller for [LiveOrderTileMap] supporting programmatic camera moves,
/// zoom in/out, centering on a point, and fitting route bounds.
class LiveOrderTileMapController {
  _LiveOrderTileMapState? _state;

  void _attach(_LiveOrderTileMapState state) => _state = state;
  void _detach(_LiveOrderTileMapState state) {
    if (_state == state) _state = null;
  }

  void moveTo(LatLng target, {double? zoom}) =>
      _state?.moveTo(target, zoom: zoom);

  void zoomIn() => _state?.zoomBy(1.0);
  void zoomOut() => _state?.zoomBy(-1.0);

  void fitPoints(List<LatLng> points) => _state?.fitPoints(points);
}

/// Interactive street-level map widget rendering real OpenStreetMap road tiles,
/// dual-layered green route polylines, Store Hub marker, Customer Destination pin,
/// and pulsing orange Delivery Scooter marker with `+` / `-` zoom controls.
class LiveOrderTileMap extends StatefulWidget {
  final LiveOrderTileMapController? controller;
  final LatLng initialCenter;
  final double initialZoom;
  final LatLng? storeLatLng;
  final LatLng? driverLatLng;
  final LatLng? customerLatLng;
  final List<LatLng> routePoints;
  final double driverBearing;
  final bool showZoomControls;

  const LiveOrderTileMap({
    super.key,
    this.controller,
    required this.initialCenter,
    this.initialZoom = 15.0,
    this.storeLatLng,
    this.driverLatLng,
    this.customerLatLng,
    this.routePoints = const [],
    this.driverBearing = 0.0,
    this.showZoomControls = true,
  });

  @override
  State<LiveOrderTileMap> createState() => _LiveOrderTileMapState();
}

class _LiveOrderTileMapState extends State<LiveOrderTileMap>
    with SingleTickerProviderStateMixin {
  late LatLng _center;
  late double _zoom;
  Offset? _lastFocalPoint;
  double? _scaleStartZoom;
  Size _viewportSize = Size.zero;
  bool _userPanned = false;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _center = widget.initialCenter;
    _zoom = widget.initialZoom.clamp(4.0, 18.0);
    widget.controller?._attach(this);
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pts = <LatLng>[
        if (widget.driverLatLng != null) widget.driverLatLng!,
        if (widget.customerLatLng != null) widget.customerLatLng!,
        if (widget.storeLatLng != null) widget.storeLatLng!,
      ];
      if (pts.length >= 2) fitPoints(pts);
    });
  }

  @override
  void didUpdateWidget(covariant LiveOrderTileMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (!_userPanned && oldWidget.initialCenter != widget.initialCenter) {
      _center = widget.initialCenter;
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _pulseCtrl.dispose();
    super.dispose();
  }

  void moveTo(LatLng target, {double? zoom}) {
    if (!mounted) return;
    setState(() {
      _center = target;
      if (zoom != null) _zoom = zoom.clamp(4.0, 18.0);
    });
  }

  void zoomBy(double delta) {
    if (!mounted) return;
    setState(() {
      _zoom = (_zoom + delta).clamp(4.0, 18.0);
    });
  }

  void fitPoints(List<LatLng> rawPoints) {
    if (!mounted || rawPoints.isEmpty) return;

    // Filter out points that are >35 km away from the primary active point
    // so a generic state-level geocoded test address never zooms out to blank state view.
    var pts = List<LatLng>.from(rawPoints);
    if (pts.length >= 2) {
      final primary = widget.driverLatLng ?? pts.first;
      final nearby =
          pts.where((p) => _haversineKm(primary, p) <= 35.0).toList();
      if (nearby.isNotEmpty) pts = nearby;
    }

    if (pts.length == 1) {
      moveTo(pts.first, zoom: 15.5);
      return;
    }

    var minLat = pts.first.latitude, maxLat = pts.first.latitude;
    var minLng = pts.first.longitude, maxLng = pts.first.longitude;
    for (final p in pts.skip(1)) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    final centerLat = (minLat + maxLat) / 2.0;
    final centerLng = (minLng + maxLng) / 2.0;
    final latDiff = (maxLat - minLat).abs();
    final lngDiff = (maxLng - minLng).abs();
    final maxSpan = math.max(latDiff, lngDiff);

    double targetZoom = 15.5;
    if (maxSpan > 0.25) {
      targetZoom = 11.0;
    } else if (maxSpan > 0.12) {
      targetZoom = 12.0;
    } else if (maxSpan > 0.06) {
      targetZoom = 13.0;
    } else if (maxSpan > 0.025) {
      targetZoom = 14.0;
    } else if (maxSpan > 0.008) {
      targetZoom = 15.0;
    } else {
      targetZoom = 15.8;
    }

    setState(() {
      _center = LatLng(centerLat, centerLng);
      _zoom = targetZoom;
    });
  }

  static double _haversineKm(LatLng a, LatLng b) {
    const r = 6371.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180.0;
    final dLng = (b.longitude - a.longitude) * math.pi / 180.0;
    final s1 = math.sin(dLat / 2);
    final s2 = math.sin(dLng / 2);
    final h = s1 * s1 +
        math.cos(a.latitude * math.pi / 180.0) *
            math.cos(b.latitude * math.pi / 180.0) *
            s2 *
            s2;
    return 2 * r * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  static Offset _latLngToWorld(LatLng pt, int zoom) {
    final scale = 256.0 * (1 << zoom);
    final x = (pt.longitude + 180.0) / 360.0 * scale;
    final sinLat =
        math.sin(pt.latitude.clamp(-85.0511, 85.0511) * math.pi / 180.0);
    final y =
        (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) * scale;
    return Offset(x, y);
  }

  static LatLng _worldToLatLng(Offset world, int zoom) {
    final scale = 256.0 * (1 << zoom);
    final lng = (world.dx / scale) * 360.0 - 180.0;
    final n = math.pi - (2.0 * math.pi * world.dy) / scale;
    final lat =
        (180.0 / math.pi) * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
    return LatLng(
      lat.clamp(-85.0, 85.0),
      ((lng + 180.0) % 360.0 + 360.0) % 360.0 - 180.0,
    );
  }

  void _onScaleStart(ScaleStartDetails d) {
    _userPanned = true;
    _lastFocalPoint = d.localFocalPoint;
    _scaleStartZoom = _zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final zInt = _zoom.round();
    if (_lastFocalPoint != null) {
      final delta = d.localFocalPoint - _lastFocalPoint!;
      _lastFocalPoint = d.localFocalPoint;
      final centerWorld = _latLngToWorld(_center, zInt);
      final nextCenter = _worldToLatLng(centerWorld - delta, zInt);
      _center = nextCenter;
    }
    if (_scaleStartZoom != null && (d.scale - 1.0).abs() > 0.04) {
      final nextZoom =
          (_scaleStartZoom! + math.log(d.scale) / math.ln2).clamp(4.0, 18.0);
      _zoom = nextZoom;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final z = _zoom.round().clamp(4, 18);
    final maxTile = (1 << z) - 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        _viewportSize = Size(w, h);

        final centerWorld = _latLngToWorld(_center, z);
        final topLeftWorld = Offset(
          centerWorld.dx - w / 2.0,
          centerWorld.dy - h / 2.0,
        );

        final minTx = (topLeftWorld.dx / 256.0).floor();
        final maxTx = ((topLeftWorld.dx + w) / 256.0).floor();
        final minTy = (topLeftWorld.dy / 256.0).floor();
        final maxTy = ((topLeftWorld.dy + h) / 256.0).floor();

        final tiles = <Widget>[];
        for (int tx = minTx; tx <= maxTx; tx++) {
          for (int ty = minTy; ty <= maxTy; ty++) {
            if (ty < 0 || ty > maxTile) continue;
            final wrappedTx = ((tx % (1 << z)) + (1 << z)) % (1 << z);
            final left = tx * 256.0 - topLeftWorld.dx;
            final top = ty * 256.0 - topLeftWorld.dy;

            tiles.add(
              Positioned(
                key: ValueKey('tile_${z}_${wrappedTx}_$ty'),
                left: left,
                top: top,
                width: 256.5,
                height: 256.5,
                child: Image.network(
                  'https://tile.openstreetmap.org/$z/$wrappedTx/$ty.png',
                  headers: const {
                    'User-Agent':
                        'FreshiesFarmsDeliveryApp/1.0 (https://freshiesfarms.com)',
                  },
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => Image.network(
                    'https://tile.openstreetmap.de/$z/$wrappedTx/$ty.png',
                    headers: const {
                      'User-Agent':
                          'FreshiesFarmsDeliveryApp/1.0 (https://freshiesfarms.com)',
                    },
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => Container(
                      color: const Color(0xFFEDEAE2),
                    ),
                  ),
                ),
              ),
            );
          }
        }

        Offset toScreen(LatLng pt) {
          final world = _latLngToWorld(pt, z);
          return world - topLeftWorld;
        }

        final screenRoute = widget.routePoints.map(toScreen).toList();
        final storeOffset =
            widget.storeLatLng != null ? toScreen(widget.storeLatLng!) : null;
        final customerOffset = widget.customerLatLng != null
            ? toScreen(widget.customerLatLng!)
            : null;
        final driverOffset =
            widget.driverLatLng != null ? toScreen(widget.driverLatLng!) : null;

        return ClipRect(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onDoubleTap: () => zoomBy(1.0),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Background map canvas tone
                Container(color: const Color(0xFFEDEAE2)),

                // 1. OpenStreetMap Tiles
                ...tiles,

                // 2. Route Polyline
                if (screenRoute.length >= 2)
                  CustomPaint(
                    size: _viewportSize,
                    painter: _RoutePolylinePainter(points: screenRoute),
                  ),

                // 3. Store Hub Marker
                if (storeOffset != null)
                  Positioned(
                    left: storeOffset.dx - 18,
                    top: storeOffset.dy - 18,
                    child: _StoreMarkerWidget(),
                  ),

                // 4. Customer Destination Marker
                if (customerOffset != null)
                  Positioned(
                    left: customerOffset.dx - 18,
                    top: customerOffset.dy - 34,
                    child: _CustomerMarkerWidget(),
                  ),

                // 5. Top-Down Delivery Rider Scooter Marker
                if (driverOffset != null)
                  Positioned(
                    left: driverOffset.dx - 24,
                    top: driverOffset.dy - 24,
                    child: AnimatedBuilder(
                      animation: _pulseCtrl,
                      builder: (context, _) => _DriverScooterMarkerWidget(
                        pulse: _pulseCtrl.value,
                        bearing: widget.driverBearing,
                      ),
                    ),
                  ),

                // 6. Floating + / - Zoom Controls on Bottom-Left
                if (widget.showZoomControls)
                  Positioned(
                    left: 10,
                    bottom: 12,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => zoomBy(1.0),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                            child: const SizedBox(
                              width: 34,
                              height: 34,
                              child: Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          Container(
                            width: 24,
                            height: 1,
                            color: const Color(0xFFE2E8F0),
                          ),
                          InkWell(
                            onTap: () => zoomBy(-1.0),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(8),
                            ),
                            child: const SizedBox(
                              width: 34,
                              height: 34,
                              child: Icon(
                                Icons.remove_rounded,
                                size: 20,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 7. Attribution Badge on Bottom-Right
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.88),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RoutePolylinePainter extends CustomPainter {
  final List<Offset> points;

  const _RoutePolylinePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final pt in points.skip(1)) {
      path.lineTo(pt.dx, pt.dy);
    }

    final borderPaint = Paint()
      ..color = const Color(0xFF065F46)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final innerPaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, borderPaint);
    canvas.drawPath(path, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _RoutePolylinePainter oldDelegate) =>
      oldDelegate.points != points;
}

class _DriverScooterMarkerWidget extends StatelessWidget {
  final double pulse;
  final double bearing;

  const _DriverScooterMarkerWidget({
    required this.pulse,
    this.bearing = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final outerSize = 36.0 + 10.0 * pulse;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: outerSize,
            height: outerSize,
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.18 - 0.08 * pulse),
              shape: BoxShape.circle,
            ),
          ),
          Transform.rotate(
            angle: bearing * math.pi / 180.0,
            child: const CustomPaint(
              size: Size(34, 42),
              painter: _TopDownRiderScooterPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Top-down yellow & dark-navy delivery rider on a scooter/bike
/// matching standard live-navigation map markers.
class _TopDownRiderScooterPainter extends CustomPainter {
  const _TopDownRiderScooterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;

    // 1. Soft ground drop shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.54),
        width: w * 0.58,
        height: h * 0.80,
      ),
      Paint()
        ..color = const Color(0x36000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );

    // 2. Front wheel (peeking slightly at top)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.11),
          width: w * 0.15,
          height: h * 0.14,
        ),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF1E293B),
    );

    // 3. Rear wheel (at bottom)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.84),
          width: w * 0.17,
          height: h * 0.24,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF111827),
    );

    // 4. Scooter/bike main dark chassis & rear seat fairing
    final bodyPath = Path()
      ..moveTo(cx - w * 0.18, h * 0.24)
      ..quadraticBezierTo(cx, h * 0.14, cx + w * 0.18, h * 0.24)
      ..lineTo(cx + w * 0.22, h * 0.62)
      ..quadraticBezierTo(cx, h * 0.84, cx - w * 0.22, h * 0.62)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFF1E293B));

    // 5. Yellow/amber front cowl & headlight tip
    final cowlPath = Path()
      ..moveTo(cx - w * 0.16, h * 0.28)
      ..quadraticBezierTo(cx, h * 0.13, cx + w * 0.16, h * 0.28)
      ..lineTo(cx + w * 0.13, h * 0.37)
      ..quadraticBezierTo(cx, h * 0.32, cx - w * 0.13, h * 0.37)
      ..close();
    canvas.drawPath(cowlPath, Paint()..color = const Color(0xFFF5B82E));

    // Tiny bright headlight accent
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.185),
        width: w * 0.11,
        height: h * 0.055,
      ),
      Paint()..color = const Color(0xFFFEF08A),
    );

    // 6. Handlebars (wide dark slate bar with grips)
    final handlebarPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final barPath = Path()
      ..moveTo(cx - w * 0.40, h * 0.30)
      ..quadraticBezierTo(cx, h * 0.23, cx + w * 0.40, h * 0.30);
    canvas.drawPath(barPath, handlebarPaint);

    // 7. Rider arms reaching forward to grip handlebars (dark navy jacket)
    final armsPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final leftArm = Path()
      ..moveTo(cx - w * 0.20, h * 0.56)
      ..quadraticBezierTo(cx - w * 0.34, h * 0.44, cx - w * 0.33, h * 0.30);
    final rightArm = Path()
      ..moveTo(cx + w * 0.20, h * 0.56)
      ..quadraticBezierTo(cx + w * 0.34, h * 0.44, cx + w * 0.33, h * 0.30);
    canvas.drawPath(leftArm, armsPaint);
    canvas.drawPath(rightArm, armsPaint);

    // 8. Rider torso / yellow vest shoulders
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.57),
        width: w * 0.46,
        height: h * 0.25,
      ),
      Paint()..color = const Color(0xFFF5B82E),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.57),
        width: w * 0.46,
        height: h * 0.25,
      ),
      Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 9. Rider helmet (centered dark-outlined amber/gold helmet with visor)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.46),
        width: w * 0.32,
        height: h * 0.26,
      ),
      Paint()..color = const Color(0xFFFACC15),
    );

    // Dark helmet visor at front
    final visorPath = Path()
      ..moveTo(cx - w * 0.12, h * 0.40)
      ..quadraticBezierTo(cx, h * 0.33, cx + w * 0.12, h * 0.40)
      ..quadraticBezierTo(cx, h * 0.38, cx - w * 0.12, h * 0.40)
      ..close();
    canvas.drawPath(visorPath, Paint()..color = const Color(0xFF0F172A));

    // Helmet outline + glossy highlight
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.46),
        width: w * 0.32,
        height: h * 0.26,
      ),
      Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.04, h * 0.48),
        width: w * 0.07,
        height: h * 0.09,
      ),
      Paint()..color = const Color(0x80FFFFFF),
    );
  }

  @override
  bool shouldRepaint(covariant _TopDownRiderScooterPainter oldDelegate) => false;
}

class _StoreMarkerWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: const Icon(
        Icons.storefront_rounded,
        color: Colors.white,
        size: 17,
      ),
    );
  }
}

class _CustomerMarkerWidget extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFFDC2626),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(
            Icons.location_on_rounded,
            color: Colors.white,
            size: 17,
          ),
        ),
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: Color(0xFFDC2626),
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}
