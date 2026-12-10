import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/utils/page_transitions.dart';
import '../main_navigation_screen.dart';
import '../onboarding/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback? onFinished;
  const SplashScreen({super.key, this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

enum _GroceryKind {
  carrot,
  bread,
  tomato,
  milk,
  pumpkin,
  egg,
  eggplant,
  cheese,
  cabbage,
  grapes,
}

class _GrocerySpec {
  final _GroceryKind kind;
  final double xFrac;
  final double yFrac;
  final double delaySec;
  final double tiltDeg;

  const _GrocerySpec({
    required this.kind,
    required this.xFrac,
    required this.yFrac,
    required this.delaySec,
    required this.tiltDeg,
  });
}

class _SparkleSpec {
  final double leftFrac;
  final double topFrac;
  final double size;
  final Color color;
  final double delaySec;

  const _SparkleSpec({
    required this.leftFrac,
    required this.topFrac,
    required this.size,
    required this.color,
    required this.delaySec,
  });
}

const List<_GrocerySpec> _kGroceries = [
  _GrocerySpec(
    kind: _GroceryKind.carrot,
    xFrac: 0.08,
    yFrac: 0.72,
    delaySec: 0.7,
    tiltDeg: -18,
  ),
  _GrocerySpec(
    kind: _GroceryKind.bread,
    xFrac: 0.173,
    yFrac: 0.80,
    delaySec: 0.1,
    tiltDeg: 14,
  ),
  _GrocerySpec(
    kind: _GroceryKind.tomato,
    xFrac: 0.266,
    yFrac: 0.72,
    delaySec: 1.2,
    tiltDeg: -10,
  ),
  _GrocerySpec(
    kind: _GroceryKind.milk,
    xFrac: 0.359,
    yFrac: 0.80,
    delaySec: 0.4,
    tiltDeg: 20,
  ),
  _GrocerySpec(
    kind: _GroceryKind.pumpkin,
    xFrac: 0.452,
    yFrac: 0.72,
    delaySec: 0.0,
    tiltDeg: -14,
  ),
  _GrocerySpec(
    kind: _GroceryKind.egg,
    xFrac: 0.545,
    yFrac: 0.80,
    delaySec: 0.9,
    tiltDeg: 12,
  ),
  _GrocerySpec(
    kind: _GroceryKind.eggplant,
    xFrac: 0.638,
    yFrac: 0.72,
    delaySec: 0.3,
    tiltDeg: -16,
  ),
  _GrocerySpec(
    kind: _GroceryKind.cheese,
    xFrac: 0.731,
    yFrac: 0.80,
    delaySec: 1.3,
    tiltDeg: 10,
  ),
  _GrocerySpec(
    kind: _GroceryKind.cabbage,
    xFrac: 0.824,
    yFrac: 0.72,
    delaySec: 0.6,
    tiltDeg: -12,
  ),
  _GrocerySpec(
    kind: _GroceryKind.grapes,
    xFrac: 0.917,
    yFrac: 0.80,
    delaySec: 0.2,
    tiltDeg: 18,
  ),
];

const List<_SparkleSpec> _kSparkles = [
  _SparkleSpec(
    leftFrac: 0.10,
    topFrac: 0.14,
    size: 18,
    color: Color(0xFFF2A24A),
    delaySec: 4.70,
  ),
  _SparkleSpec(
    leftFrac: 0.88,
    topFrac: 0.20,
    size: 16,
    color: Color(0xFF4C9A3C),
    delaySec: 4.82,
  ),
  _SparkleSpec(
    leftFrac: 0.06,
    topFrac: 0.72,
    size: 14,
    color: Color(0xFF4C9A3C),
    delaySec: 4.90,
  ),
  _SparkleSpec(
    leftFrac: 0.92,
    topFrac: 0.70,
    size: 20,
    color: Color(0xFFF2A24A),
    delaySec: 4.76,
  ),
];

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const double _totalSec = 7.0;

  late final AnimationController _ctrl;
  late final AnimationController _exitCtrl;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_totalSec * 1000).round()),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });
    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _ctrl.forward();
  }

  Future<void> _finish() async {
    if (_done) return;
    _done = true;
    await _exitCtrl.forward();
    if (!mounted) return;
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthenticatedState) {
      Navigator.pushAndRemoveUntil(
        context,
        FadeScalePageRoute(
          page: const MainNavigationScreen(),
          routeName: '/dashboard',
        ),
        (route) => false,
      );
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        FadeScalePageRoute(
          page: const OnboardingScreen(),
          routeName: '/onboarding',
        ),
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  static ({double opacity, double dy, double rotRad, double sx, double sy})
      _evalDrop(double sec, _GrocerySpec g, double stageH) {
    final local = sec - g.delaySec;
    if (local <= 0) {
      return (
        opacity: 0.0,
        dy: -g.yFrac * stageH - 50.0,
        rotRad: g.tiltDeg * math.pi / 180.0,
        sx: 1.0,
        sy: 1.0,
      );
    }
    final p = (local / 1.9).clamp(0.0, 1.0);
    final tiltRad = g.tiltDeg * math.pi / 180.0;

    final opacity = p < 0.06 ? (p / 0.06).clamp(0.0, 1.0) : 1.0;

    if (p < 0.46) {
      final t = const Cubic(0.55, 0.0, 0.9, 0.55).transform(p / 0.46);
      return (
        opacity: opacity,
        dy: _lerp(-g.yFrac * stageH - 50.0, 0.0, t),
        rotRad: _lerp(tiltRad, 0.0, t),
        sx: 1.0,
        sy: 1.0,
      );
    }
    if (p < 0.50) {
      final t = (p - 0.46) / 0.04;
      return (
        opacity: 1.0,
        dy: 0.0,
        rotRad: 0.0,
        sx: _lerp(1.0, 1.22, t),
        sy: _lerp(1.0, 0.78, t),
      );
    }
    if (p < 0.66) {
      final t = const Cubic(0.2, 0.7, 0.4, 1.0).transform((p - 0.50) / 0.16);
      return (
        opacity: 1.0,
        dy: _lerp(0.0, -0.09 * stageH, t),
        rotRad: _lerp(0.0, -0.3 * tiltRad, t),
        sx: _lerp(1.22, 0.95, t),
        sy: _lerp(0.78, 1.06, t),
      );
    }
    if (p < 0.80) {
      final t = const Cubic(0.6, 0.0, 0.9, 0.4).transform((p - 0.66) / 0.14);
      return (
        opacity: 1.0,
        dy: _lerp(-0.09 * stageH, 0.0, t),
        rotRad: _lerp(-0.3 * tiltRad, 0.0, t),
        sx: _lerp(0.95, 1.10, t),
        sy: _lerp(1.06, 0.90, t),
      );
    }
    if (p < 0.90) {
      final t = const Cubic(0.2, 0.7, 0.4, 1.0).transform((p - 0.80) / 0.10);
      return (
        opacity: 1.0,
        dy: _lerp(0.0, -0.025 * stageH, t),
        rotRad: 0.0,
        sx: _lerp(1.10, 0.99, t),
        sy: _lerp(0.90, 1.02, t),
      );
    }
    final t = const Cubic(0.6, 0.0, 0.9, 0.4).transform((p - 0.90) / 0.10);
    return (
      opacity: 1.0,
      dy: _lerp(-0.025 * stageH, 0.0, t),
      rotRad: 0.0,
      sx: _lerp(0.99, 1.0, t),
      sy: _lerp(1.02, 1.0, t),
    );
  }

  static ({double opacity, double scale}) _evalLogo(double sec) {
    if (sec < 4.0) return (opacity: 0.0, scale: 0.55);
    if (sec < 4.9) {
      final p = ((sec - 4.0) / 0.9).clamp(0.0, 1.0);
      final e = const Cubic(0.2, 0.9, 0.3, 1.0).transform(p);
      if (e < 0.55) {
        final t = e / 0.55;
        return (opacity: t.clamp(0.0, 1.0), scale: _lerp(0.55, 1.09, t));
      }
      if (e < 0.80) {
        final t = (e - 0.55) / 0.25;
        return (opacity: 1.0, scale: _lerp(1.09, 0.98, t));
      }
      final t = (e - 0.80) / 0.20;
      return (opacity: 1.0, scale: _lerp(0.98, 1.0, t));
    }
    // Gentle breathe after reveal
    if (sec >= 5.4) {
      final phase = ((sec - 5.4) / 1.8) * math.pi;
      final s = 1.0 + 0.025 * (0.5 - 0.5 * math.cos(phase));
      return (opacity: 1.0, scale: s);
    }
    return (opacity: 1.0, scale: 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final logoSize = math.min(w * 0.72, 310.0);
          final itemSize = (w * 0.105).clamp(32.0, 44.0);

          return AnimatedBuilder(
            animation: Listenable.merge([_ctrl, _exitCtrl]),
            builder: (context, _) {
              final sec = _ctrl.value * _totalSec;
              final exitT = Curves.easeInCubic.transform(_exitCtrl.value);

              // Gather phase: 3.4s -> 4.15s (0.75s)
              final gatherRaw = ((sec - 3.4) / 0.75).clamp(0.0, 1.0);
              final gatherT =
                  const Cubic(0.55, -0.25, 0.7, 1.0).transform(gatherRaw);
              final gatherOpacity = (1.0 - gatherRaw).clamp(0.0, 1.0);
              final gatherScale = _lerp(1.0, 0.25, gatherRaw);

              // Logo reveal + shine sweep (4.75s -> 5.85s)
              final logoAnim = _evalLogo(sec);
              final shineRaw = ((sec - 4.75) / 1.1).clamp(0.0, 1.0);
              final shineT = Curves.easeInOut.transform(shineRaw);
              final showShine = sec >= 4.75 && sec <= 5.85;

              // Progress bar (fade 4.9s -> 5.3s, load 5.1s -> 6.85s)
              final barOpacity = ((sec - 4.9) / 0.4).clamp(0.0, 1.0);
              final barFill = const Cubic(0.4, 0.0, 0.2, 1.0)
                  .transform(((sec - 5.1) / 1.75).clamp(0.0, 1.0));

              return Opacity(
                opacity: (1.0 - exitT).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: _lerp(1.0, 1.04, exitT),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 1. 10 Dropping, Bouncing & Gathering Grocery Items
                      if (gatherRaw < 1.0)
                        for (final g in _kGroceries)
                          Builder(
                            builder: (_) {
                              final drop = _evalDrop(sec, g, h);
                              final totalOpacity =
                                  (drop.opacity * gatherOpacity)
                                      .clamp(0.0, 1.0);
                              if (totalOpacity <= 0.001) {
                                return const SizedBox.shrink();
                              }

                              final baseLeft = g.xFrac * w - itemSize / 2;
                              final baseTop = g.yFrac * h;
                              final targetDx = (0.50 * w) - (g.xFrac * w);
                              final targetDy =
                                  (0.46 * h - itemSize / 2) - (g.yFrac * h);

                              final dx = targetDx * gatherT;
                              final dy = targetDy * gatherT;

                              return Positioned(
                                left: baseLeft + dx,
                                top: baseTop + dy,
                                width: itemSize,
                                height: itemSize,
                                child: Opacity(
                                  opacity: totalOpacity,
                                  child: Transform.scale(
                                    scale: gatherScale,
                                    child: Transform.translate(
                                      offset: Offset(0, drop.dy),
                                      child: Transform(
                                        alignment: Alignment.bottomCenter,
                                        transform: Matrix4.identity()
                                          ..rotateZ(drop.rotRad)
                                          ..scale(drop.sx, drop.sy, 1.0),
                                        child: CustomPaint(
                                          painter: _GroceryItemPainter(g.kind),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                      // 2. Center Freshies Farms Logo with Diagonal Shine Sweep
                      if (logoAnim.opacity > 0.001)
                        Positioned(
                          left: (w - logoSize) / 2,
                          top: h * 0.46 - logoSize / 2,
                          width: logoSize,
                          height: logoSize,
                          child: Opacity(
                            opacity: logoAnim.opacity,
                            child: Transform.scale(
                              scale: logoAnim.scale,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.asset(
                                      AppAssets.logo,
                                      fit: BoxFit.contain,
                                    ),
                                    if (showShine)
                                      Positioned(
                                        top: -logoSize * 0.1,
                                        bottom: -logoSize * 0.1,
                                        left: _lerp(
                                          -logoSize * 0.5,
                                          logoSize * 1.3,
                                          shineT,
                                        ),
                                        width: logoSize * 0.28,
                                        child: Transform(
                                          alignment: Alignment.center,
                                          transform:
                                              Matrix4.skewX(-18 * math.pi / 180),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.centerLeft,
                                                end: Alignment.centerRight,
                                                colors: [
                                                  Colors.white.withOpacity(0.0),
                                                  Colors.white.withOpacity(0.85),
                                                  Colors.white.withOpacity(0.0),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                      // 3. 4 Twinkling 4-Point Sparkles
                      for (final sp in _kSparkles)
                        Builder(
                          builder: (_) {
                            final t = ((sec - sp.delaySec) / 0.8)
                                .clamp(0.0, 1.0);
                            if (t <= 0.0 || t >= 1.0) {
                              return const SizedBox.shrink();
                            }
                            final double op;
                            final double sc;
                            if (t < 0.4) {
                              final u = Curves.easeOut.transform(t / 0.4);
                              op = u;
                              sc = u;
                            } else {
                              final u =
                                  Curves.easeOut.transform((t - 0.4) / 0.6);
                              op = (1.0 - u).clamp(0.0, 1.0);
                              sc = _lerp(1.0, 0.2, u);
                            }
                            final rot = _lerp(0, math.pi / 2, t);
                            return Positioned(
                              left: sp.leftFrac * w - sp.size / 2,
                              top: sp.topFrac * h - sp.size / 2,
                              width: sp.size,
                              height: sp.size,
                              child: Opacity(
                                opacity: op,
                                child: Transform.rotate(
                                  angle: rot,
                                  child: Transform.scale(
                                    scale: sc,
                                    child: CustomPaint(
                                      painter: _SparklePainter(sp.color),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                      // 4. Bottom Green Progress Bar
                      if (barOpacity > 0.001)
                        Positioned(
                          bottom: h * 0.07,
                          left: w * 0.32,
                          right: w * 0.32,
                          height: 4,
                          child: Opacity(
                            opacity: barOpacity,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(color: const Color(0xFFE6EFE3)),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: barFill,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF3F8A33),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ],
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
        },
      ),
    );
  }
}

/// Renders the exact 4-point star sparkle from the HTML SVG.
class _SparklePainter extends CustomPainter {
  final Color color;
  const _SparklePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final p = Path()
      ..moveTo(12 * s, 0)
      ..cubicTo(13 * s, 7 * s, 17 * s, 11 * s, 24 * s, 12 * s)
      ..cubicTo(17 * s, 13 * s, 13 * s, 17 * s, 12 * s, 24 * s)
      ..cubicTo(11 * s, 17 * s, 7 * s, 13 * s, 0, 12 * s)
      ..cubicTo(7 * s, 11 * s, 11 * s, 7 * s, 12 * s, 0)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Renders all 10 grocery vector icons (carrot, bread, tomato, milk, pumpkin,
/// egg, eggplant, cheese, cabbage, grapes) matching the HTML SVG artwork.
class _GroceryItemPainter extends CustomPainter {
  final _GroceryKind kind;
  const _GroceryItemPainter(this.kind);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.save();
    canvas.scale(s, s);

    Paint fill(int hex, [double opacity = 1.0]) =>
        Paint()..color = Color(hex).withOpacity(opacity);
    Paint stroke(int hex, double w, [double opacity = 1.0]) => Paint()
      ..color = Color(hex).withOpacity(opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case _GroceryKind.carrot:
        final body = Path()
          ..moveTo(32, 62)
          ..cubicTo(23, 46, 17, 30, 23, 21)
          ..cubicTo(27, 15, 37, 15, 41, 21)
          ..cubicTo(47, 30, 41, 46, 32, 62)
          ..close();
        canvas.drawPath(body, fill(0xFFF08A24));
        canvas.drawLine(
            const Offset(25, 30), const Offset(32, 30), stroke(0xFFC96A12, 2.4));
        canvas.drawLine(
            const Offset(34, 40), const Offset(40, 40), stroke(0xFFC96A12, 2.4));
        canvas.drawLine(
            const Offset(27, 46), const Offset(33, 46), stroke(0xFFC96A12, 2.4));
        final leaves = Path()
          ..moveTo(32, 20)
          ..cubicTo(29, 10, 23, 6, 19, 4)
          ..cubicTo(25, 3, 30, 7, 32, 13)
          ..cubicTo(34, 7, 39, 3, 45, 4)
          ..cubicTo(41, 6, 35, 10, 32, 20)
          ..close();
        canvas.drawPath(leaves, fill(0xFF4C9A3C));
        break;

      case _GroceryKind.bread:
        final loaf = Path()
          ..moveTo(7, 30)
          ..cubicTo(7, 19, 18, 12, 32, 12)
          ..cubicTo(46, 12, 57, 19, 57, 30)
          ..cubicTo(57, 34, 55, 36, 52, 37)
          ..lineTo(52, 53)
          ..cubicTo(52, 56, 50, 58, 47, 58)
          ..lineTo(17, 58)
          ..cubicTo(14, 58, 12, 56, 12, 53)
          ..lineTo(12, 37)
          ..cubicTo(9, 36, 7, 34, 7, 30)
          ..close();
        canvas.drawPath(loaf, fill(0xFFE0A458));
        final slash = stroke(0xFFF8DFA6, 3.5);
        canvas.drawLine(const Offset(21, 24), const Offset(26, 33), slash);
        canvas.drawLine(const Offset(32, 21), const Offset(37, 30), slash);
        canvas.drawLine(const Offset(43, 24), const Offset(48, 33), slash);
        canvas.drawLine(const Offset(12, 48), const Offset(52, 48),
            stroke(0xFFC47F2D, 2.5));
        break;

      case _GroceryKind.tomato:
        canvas.drawOval(
            const Rect.fromLTRB(7, 16, 57, 60), fill(0xFFE23D2C));
        final hi = Path()
          ..moveTo(14, 34)
          ..cubicTo(16, 25, 23, 20, 31, 20);
        canvas.drawPath(hi, stroke(0xFFFFFFFF, 3.5, 0.45));
        final star = Path()
          ..moveTo(32, 17)
          ..lineTo(37, 23)
          ..lineTo(45, 20)
          ..lineTo(42, 27)
          ..lineTo(49, 30)
          ..lineTo(41, 32)
          ..lineTo(42, 39)
          ..lineTo(35, 35)
          ..lineTo(28, 39)
          ..lineTo(29, 32)
          ..lineTo(21, 30)
          ..lineTo(28, 27)
          ..lineTo(25, 20)
          ..lineTo(33, 23)
          ..close();
        canvas.drawPath(star, fill(0xFF3F8A33));
        break;

      case _GroceryKind.milk:
        final carton = RRect.fromLTRBAndCorners(
          17,
          24,
          47,
          61,
          bottomLeft: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        );
        canvas.drawRRect(carton, fill(0xFFFFFFFF));
        canvas.drawRRect(carton, stroke(0xFF5F93D1, 3));
        final top = Path()
          ..moveTo(17, 24)
          ..lineTo(23, 10)
          ..lineTo(41, 10)
          ..lineTo(47, 24)
          ..close();
        canvas.drawPath(top, fill(0xFF5F93D1));
        canvas.drawRect(const Rect.fromLTWH(17, 33, 30, 14), fill(0xFF8CB8EA));
        final drop = Path()
          ..moveTo(32, 35)
          ..cubicTo(29, 39, 28, 41, 28, 43)
          ..arcToPoint(const Offset(36, 43), radius: const Radius.circular(4), clockwise: false)
          ..cubicTo(36, 41, 35, 39, 32, 35)
          ..close();
        canvas.drawPath(drop, fill(0xFFFFFFFF));
        break;

      case _GroceryKind.pumpkin:
        canvas.drawOval(
            const Rect.fromLTRB(5, 18, 33, 58), fill(0xFFE8861F));
        canvas.drawOval(
            const Rect.fromLTRB(31, 18, 59, 58), fill(0xFFE8861F));
        canvas.drawOval(
            const Rect.fromLTRB(18, 16, 46, 60), fill(0xFFF5A03A));
        canvas.drawLine(const Offset(32, 17), const Offset(32, 59),
            stroke(0xFFD27414, 2));
        final stem = Path()
          ..moveTo(29, 17)
          ..cubicTo(29, 12, 30, 9, 33, 7)
          ..cubicTo(34, 10, 34, 13, 33, 17)
          ..close();
        canvas.drawPath(stem, fill(0xFF3F8A33));
        break;

      case _GroceryKind.egg:
        final egg = Path()
          ..moveTo(32, 5)
          ..cubicTo(20, 5, 12, 28, 12, 40)
          ..cubicTo(12, 52, 21, 59, 32, 59)
          ..cubicTo(43, 59, 52, 52, 52, 40)
          ..cubicTo(52, 28, 44, 5, 32, 5)
          ..close();
        canvas.drawPath(egg, fill(0xFFFDF1D8));
        canvas.drawPath(egg, stroke(0xFFDCB77A, 2.6));
        final shine = Path()
          ..moveTo(20, 38)
          ..cubicTo(21, 29, 25, 20, 30, 16);
        canvas.drawPath(shine, stroke(0xFFFFFFFF, 4));
        break;

      case _GroceryKind.eggplant:
        final body = Path()
          ..moveTo(20, 14)
          ..cubicTo(11, 28, 12, 46, 25, 57)
          ..cubicTo(34, 64, 46, 58, 46, 46)
          ..cubicTo(46, 34, 41, 23, 35, 14)
          ..close();
        canvas.drawPath(body, fill(0xFF6B2F7A));
        final hi = Path()
          ..moveTo(21, 28)
          ..cubicTo(19, 36, 21, 44, 26, 50);
        canvas.drawPath(hi, stroke(0xFFFFFFFF, 3.5, 0.35));
        final cap = Path()
          ..moveTo(17, 17)
          ..cubicTo(21, 8, 34, 7, 39, 16)
          ..cubicTo(34, 21, 22, 22, 17, 17)
          ..close();
        canvas.drawPath(cap, fill(0xFF3F8A33));
        final stem = Path()
          ..moveTo(28, 9)
          ..cubicTo(28, 5, 30, 3, 33, 2);
        canvas.drawPath(stem, stroke(0xFF3F8A33, 3.5));
        break;

      case _GroceryKind.cheese:
        final wedge = Path()
          ..moveTo(5, 46)
          ..lineTo(58, 20)
          ..lineTo(58, 48)
          ..arcToPoint(const Offset(54, 52), radius: const Radius.circular(4))
          ..lineTo(9, 52)
          ..arcToPoint(const Offset(5, 48), radius: const Radius.circular(4))
          ..close();
        canvas.drawPath(wedge, fill(0xFFF6C744));
        final top = Path()
          ..moveTo(5, 46)
          ..lineTo(58, 20)
          ..lineTo(58, 28)
          ..lineTo(5, 52)
          ..close();
        canvas.drawPath(top, fill(0xFFFBDC79));
        final hole = fill(0xFFE0A722);
        canvas.drawCircle(const Offset(20, 46), 3.5, hole);
        canvas.drawCircle(const Offset(36, 40), 4.5, hole);
        canvas.drawCircle(const Offset(47, 44), 3.0, hole);
        canvas.drawCircle(const Offset(30, 48), 2.5, hole);
        break;

      case _GroceryKind.cabbage:
        canvas.drawOval(
            const Rect.fromLTRB(7, 16, 57, 60), fill(0xFF6FB552));
        final topArc = Path()
          ..moveTo(12, 36)
          ..cubicTo(20, 22, 44, 22, 52, 36);
        canvas.drawPath(topArc, stroke(0xFF4C9A3C, 3));
        final vein = stroke(0xFFD9EFC4, 2.6);
        canvas.drawLine(const Offset(32, 18), const Offset(32, 56), vein);
        final vL = Path()
          ..moveTo(20, 28)
          ..cubicTo(24, 36, 24, 46, 22, 54);
        canvas.drawPath(vL, vein);
        final vR = Path()
          ..moveTo(44, 28)
          ..cubicTo(40, 36, 40, 46, 42, 54);
        canvas.drawPath(vR, vein);
        final botArc = Path()
          ..moveTo(13, 44)
          ..cubicTo(23, 52, 41, 52, 51, 44);
        canvas.drawPath(botArc, stroke(0xFF4C9A3C, 3));
        break;

      case _GroceryKind.grapes:
        final grape = fill(0xFF7A3F9A);
        canvas.drawCircle(const Offset(20, 24), 9, grape);
        canvas.drawCircle(const Offset(38, 24), 9, grape);
        canvas.drawCircle(const Offset(29, 37), 9, grape);
        canvas.drawCircle(const Offset(47, 37), 8, grape);
        canvas.drawCircle(const Offset(12, 37), 8, grape);
        canvas.drawCircle(const Offset(38, 50), 8, grape);
        canvas.drawCircle(const Offset(21, 50), 8, grape);
        final hi = fill(0xFFFFFFFF, 0.35);
        canvas.drawCircle(const Offset(17, 21), 2.6, hi);
        canvas.drawCircle(const Offset(35, 21), 2.6, hi);
        canvas.drawCircle(const Offset(26, 34), 2.6, hi);
        final stem = Path()
          ..moveTo(29, 15)
          ..cubicTo(29, 10, 32, 6, 37, 5);
        canvas.drawPath(stem, stroke(0xFF3F8A33, 3.5));
        final leaf = Path()
          ..moveTo(33, 11)
          ..cubicTo(37, 6, 45, 6, 48, 11)
          ..cubicTo(43, 15, 37, 15, 33, 11)
          ..close();
        canvas.drawPath(leaf, fill(0xFF4C9A3C));
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GroceryItemPainter oldDelegate) =>
      oldDelegate.kind != kind;
}
