import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/page_transitions.dart';
import '../auth/login_screen.dart';

// ─── Data ────────────────────────────────────────────────────────────────────

class _G {
  final String e, l;
  final double x, y, s, r;
  const _G(this.e, this.l, this.x, this.y, this.s, this.r);
}

class _Page {
  final String tag, title, subtitle, emoji, badge;
  final Color bg, accent, secondary;
  final List<_G> items;
  const _Page({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.badge,
    required this.bg,
    required this.accent,
    required this.secondary,
    required this.items,
  });
}

const _kPages = [
  _Page(
    tag: '🛵 Instant Dispatch',
    title: 'Fast Order\nAssignments',
    subtitle:
        'Accept nearby pickup requests in one tap and manage your active delivery queue in real time.',
    emoji: '🛵',
    badge: '⚡ Express',
    bg: Color(0xFFECFDF5),
    accent: Color(0xFF0C831F),
    secondary: Color(0xFF34D399),
    items: [
      _G('📦', 'Order Box', 0.08, 0.15, 1.1, -12),
      _G('⚡', 'Express', 0.74, 0.12, 1.0, 8),
      _G('🛍️', 'Pickup', 0.80, 0.55, 0.95, 14),
      _G('🔔', 'New Alert', 0.06, 0.60, 0.88, -5),
      _G('🏪', 'Store Hub', 0.58, 0.76, 1.0, 10),
      _G('⏱️', 'On Time', 0.24, 0.76, 0.88, -8),
    ],
  ),
  _Page(
    tag: '🗺️ Live Route Tracking',
    title: 'Smart GPS\nNavigation',
    subtitle:
        'Follow live turn-by-turn routes from the store hub to the customer doorstep with real-time updates.',
    emoji: '🧭',
    badge: 'Live GPS ✓',
    bg: Color(0xFFFFF7ED),
    accent: Color(0xFFEA580C),
    secondary: Color(0xFFFBBF24),
    items: [
      _G('📍', 'Drop Pin', 0.08, 0.13, 1.1, -8),
      _G('🗺️', 'Live Map', 0.74, 0.10, 1.0, 12),
      _G('🚦', 'Traffic', 0.80, 0.56, 0.95, -5),
      _G('🛣️', 'Fast Route', 0.05, 0.62, 0.9, 6),
      _G('🏠', 'Doorstep', 0.54, 0.74, 1.05, -10),
      _G('📞', 'Customer', 0.24, 0.74, 0.88, 4),
    ],
  ),
  _Page(
    tag: '🔐 Verified Handover',
    title: 'OTP & Proof\nof Delivery',
    subtitle:
        'Verify customer 6-digit OTPs, capture drop-off photos or signatures, and complete deliveries seamlessly.',
    emoji: '🔐',
    badge: 'Verified ✓',
    bg: Color(0xFFFDF2F8),
    accent: Color(0xFFDB2777),
    secondary: Color(0xFFF472B6),
    items: [
      _G('🔢', 'OTP Code', 0.08, 0.15, 1.05, -6),
      _G('📸', 'Photo Proof', 0.76, 0.12, 0.95, 10),
      _G('✍️', 'Signature', 0.82, 0.56, 1.0, -4),
      _G('💵', 'COD Cash', 0.05, 0.60, 0.9, 8),
      _G('✅', 'Delivered', 0.58, 0.74, 0.95, -12),
      _G('⭐', 'Top Rated', 0.26, 0.76, 0.88, 5),
    ],
  ),
];

// ─── Screen ──────────────────────────────────────────────────────────────────

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final _pc = PageController();
  final _pv = ValueNotifier<double>(0); // live page position for parallax
  int _current = 0;

  late final AnimationController _enter; // per-page entrance
  late final AnimationController _float; // idle bobbing
  late final AnimationController _orbit; // badge orbit
  late final AnimationController _progress; // auto-advance timer (4s)

  late final Animation<double> _aTag, _aT1, _aT2, _aSub, _aBtn;

  bool get _isLast => _current == _kPages.length - 1;

  Animation<double> _iv(double s, double e) => CurvedAnimation(
      parent: _enter, curve: Interval(s, e, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800));
    _float = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3000))
      ..repeat(reverse: true);
    _orbit =
        AnimationController(vsync: this, duration: const Duration(seconds: 6))
          ..repeat();
    _progress =
        AnimationController(vsync: this, duration: const Duration(seconds: 4))
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed && mounted && !_isLast) {
              _pc.nextPage(
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeInOutCubic);
            }
          });

    _aTag = _iv(0.30, 0.55);
    _aT1 = _iv(0.38, 0.65);
    _aT2 = _iv(0.48, 0.75);
    _aSub = _iv(0.58, 0.85);
    _aBtn = _iv(0.65, 0.95);

    _pc.addListener(() => _pv.value = _pc.page ?? 0);
    _enter.forward();
    _progress.forward();
  }

  @override
  void dispose() {
    _pc.dispose();
    _pv.dispose();
    _enter.dispose();
    _float.dispose();
    _orbit.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _onPageChanged(int i) {
    HapticFeedback.selectionClick();
    setState(() => _current = i);
    _enter.forward(from: 0);
    _progress.reset();
    if (!_isLast) _progress.forward();
  }

  void _onNext() {
    if (_isLast) {
      _goToLogin();
    } else {
      _pc.nextPage(
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeInOutCubic);
    }
  }

  void _goToLogin() {
    HapticFeedback.heavyImpact();
    _progress.stop();
    Navigator.pushAndRemoveUntil(
      context,
      FadeScalePageRoute(
        page: const LoginScreen(),
        routeName: '/login',
      ),
      (route) => false,
    );
  }

  Future<bool> _onWillPopOnboarding() async {
    if (_current > 0) {
      _pc.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
      return false;
    }
    return true;
  }

  Color _bgAt(double p) {
    final i = p.floor().clamp(0, _kPages.length - 1);
    final j = (i + 1).clamp(0, _kPages.length - 1);
    return Color.lerp(_kPages[i].bg, _kPages[j].bg, p - i)!;
  }

  Widget _reveal(Animation<double> a, Widget child) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position:
              Tween<Offset>(begin: const Offset(0, 0.45), end: Offset.zero)
                  .animate(a),
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final data = _kPages[_current];
    final topPad = MediaQuery.of(context).padding.top;
    final bottomPad = MediaQuery.of(context).padding.bottom;
    final lines = data.title.split('\n');

    const titleStyle = TextStyle(
      fontFamily: 'Manrope',
      fontSize: 26,
      fontWeight: FontWeight.w900,
      height: 1.18,
      color: Color(0xFF111827),
      letterSpacing: -0.5,
    );

    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _onWillPopOnboarding,
      child: Listener(
        // Pause auto-advance while the user is touching the screen
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _progress.stop(),
      onPointerUp: (_) {
        if (!_isLast && _progress.status != AnimationStatus.completed) {
          _progress.forward();
        }
      },
      onPointerCancel: (_) {
        if (!_isLast) _progress.forward();
      },
      child: ValueListenableBuilder<double>(
        valueListenable: _pv,
        builder: (_, p, child) => Scaffold(
          backgroundColor: _bgAt(p),
          body: child,
        ),
        child: Stack(
          children: [
            // ── Illustration pages ──
            Positioned.fill(
              child: PageView.builder(
                controller: _pc,
                onPageChanged: _onPageChanged,
                itemCount: _kPages.length,
                itemBuilder: (_, i) => _IllustrationPage(
                  index: i,
                  page: _kPages[i],
                  pv: _pv,
                  enter: _enter,
                  float: _float,
                  orbit: _orbit,
                  isCurrent: () => i == _current,
                ),
              ),
            ),

            // ── Skip ──
            Positioned(
              top: topPad + 14,
              right: 20,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _isLast ? 0 : 1,
                child: IgnorePointer(
                  ignoring: _isLast,
                  child: GestureDetector(
                    onTap: _goToLogin,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.90),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.07),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ── Bottom sheet ──
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  boxShadow: [
                    BoxShadow(
                        color: Color(0x18000000),
                        blurRadius: 24,
                        offset: Offset(0, -6)),
                  ],
                ),
                padding: EdgeInsets.fromLTRB(28, 28, 28, bottomPad + 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _reveal(
                      _aTag,
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: data.accent.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          data.tag,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: data.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _reveal(_aT1, Text(lines[0], style: titleStyle)),
                    if (lines.length > 1)
                      _reveal(_aT2, Text(lines[1], style: titleStyle)),
                    const SizedBox(height: 10),
                    _reveal(
                      _aSub,
                      Text(
                        data.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          height: 1.55,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Dots
                        Row(
                          children: List.generate(_kPages.length, (i) {
                            final active = _current == i;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.only(right: 8),
                              height: 8,
                              width: active ? 28 : 8,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: active
                                    ? data.accent
                                    : const Color(0xFFE5E7EB),
                              ),
                            );
                          }),
                        ),
                        // FAB / Get Started
                        ScaleTransition(
                          scale: Tween<double>(begin: 0.6, end: 1).animate(
                              CurvedAnimation(
                                  parent: _aBtn, curve: Curves.elasticOut)),
                          child: GestureDetector(
                            onTap: _onNext,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              transitionBuilder: (c, a) =>
                                  ScaleTransition(scale: a, child: c),
                              child: _isLast
                                  ? _GetStarted(
                                      key: const ValueKey('last'),
                                      color: data.accent,
                                      float: _float)
                                  : _ProgressFab(
                                      key: const ValueKey('arrow'),
                                      color: data.accent,
                                      progress: _progress),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}

// ─── FAB widgets ─────────────────────────────────────────────────────────────

class _GetStarted extends StatelessWidget {
  final Color color;
  final Animation<double> float;
  const _GetStarted({super.key, required this.color, required this.float});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: float,
      builder: (_, child) => Transform.scale(
          scale: 1 + 0.04 * math.sin(float.value * math.pi), child: child),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.35),
                blurRadius: 16,
                offset: const Offset(0, 6)),
          ],
        ),
        child: const Center(
          child: Text(
            'Get Started',
            style: TextStyle(
              fontFamily: 'Manrope',
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressFab extends StatelessWidget {
  final Color color;
  final Animation<double> progress;
  const _ProgressFab({super.key, required this.color, required this.progress});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: progress,
            builder: (_, __) => CustomPaint(
              size: const Size(64, 64),
              painter: _RingPainter(progress.value, color),
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: color.withOpacity(0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 5)),
              ],
            ),
            child: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  _RingPainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color.withOpacity(0.15);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(r, 0, math.pi * 2, false, track);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

// ─── Illustration page ───────────────────────────────────────────────────────

class _IllustrationPage extends StatelessWidget {
  final int index;
  final _Page page;
  final ValueNotifier<double> pv;
  final AnimationController enter, float, orbit;
  final bool Function() isCurrent;

  const _IllustrationPage({
    required this.index,
    required this.page,
    required this.pv,
    required this.enter,
    required this.float,
    required this.orbit,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final ph = h * 0.60;

      return AnimatedBuilder(
        animation: Listenable.merge([pv, enter, float, orbit]),
        builder: (_, __) {
          final delta = index - pv.value; // -1..1
          final t = isCurrent() ? enter.value : 1.0;

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Blobs (drift with the swipe)
              Positioned(
                top: -60,
                right: -60 - delta * 60,
                child: _blob(240, page.accent.withOpacity(0.07),
                    scale: 0.6 +
                        0.4 * Curves.easeOut.transform(math.min(1, t * 2))),
              ),
              Positioned(
                bottom: h * 0.38,
                left: -50 + delta * 80,
                child: _blob(180, page.secondary.withOpacity(0.09),
                    scale: 0.6 +
                        0.4 * Curves.easeOut.transform(math.min(1, t * 2))),
              ),

              // Cards
              for (int i = 0; i < page.items.length; i++)
                _FloatingCard(
                  item: page.items[i],
                  order: i,
                  pageIndex: index,
                  pw: w,
                  ph: ph,
                  t: t,
                  delta: delta,
                  float: float.value,
                  accent: page.accent,
                ),

              // Hero
              Positioned(
                left: w / 2 - 110,
                top: ph * 0.5 - 110 + delta * 0, // hero rides with the page
                width: 220,
                height: 220,
                child: _Hero(
                  page: page,
                  index: index,
                  t: t,
                  float: float.value,
                  orbit: orbit.value,
                ),
              ),
            ],
          );
        },
      );
    });
  }

  Widget _blob(double size, Color color, {double scale = 1}) => Transform.scale(
        scale: scale,
        child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
      );
}

// ─── Hero (center circle + badge) ────────────────────────────────────────────

class _Hero extends StatelessWidget {
  final _Page page;
  final int index;
  final double t, float, orbit;
  const _Hero({
    required this.page,
    required this.index,
    required this.t,
    required this.float,
    required this.orbit,
  });

  Widget _emoji() {
    const style = TextStyle(fontSize: 52);
    final e = Text(page.emoji, style: style);
    switch (index) {
      case 1: // flip
        final f =
            Curves.easeOutBack.transform(((t - 0.2) / 0.5).clamp(0.0, 1.0));
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY((1 - f) * math.pi),
          child: e,
        );
      case 2: // swing like a hanging tag
        final swing = math.sin(t * 18) * 0.5 * (1 - t) +
            0.06 * math.sin(float * math.pi * 2);
        return Transform.rotate(
            angle: swing, alignment: Alignment.topCenter, child: e);
      default:
        return e;
    }
  }

  Widget _badge() {
    final appear = ((t - 0.5) / 0.3).clamp(0.0, 1.0);
    final chip = _BadgeChip(text: page.badge, color: page.accent);

    switch (index) {
      case 0: // orbit
        final a = orbit * math.pi * 2;
        return Align(
          alignment: Alignment(math.cos(a) * 0.95, math.sin(a) * 0.95),
          child: Transform.scale(
              scale: Curves.elasticOut.transform(appear), child: chip),
        );
      case 1: // pulse
        return Align(
          alignment: const Alignment(0.9, -0.8),
          child: Transform.scale(
            scale: Curves.elasticOut.transform(appear) *
                (1 + 0.08 * math.sin(float * math.pi * 2)),
            child: chip,
          ),
        );
      default: // stamp + shake
        final s = ((t - 0.55) / 0.15).clamp(0.0, 1.0);
        final shake = (t > 0.70 && t < 0.85)
            ? math.sin(t * 140) * 4 * (0.85 - t) / 0.15
            : 0.0;
        return Align(
          alignment: const Alignment(0.8, 0.85),
          child: Opacity(
            opacity: s,
            child: Transform.translate(
              offset: Offset(shake, 0),
              child: Transform.rotate(
                angle: -0.2,
                child: Transform.scale(
                    scale: 2.4 - 1.4 * Curves.easeIn.transform(s), child: chip),
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pop = Curves.elasticOut.transform((t / 0.5).clamp(0.0, 1.0));
    final dy = math.sin(float * math.pi * 2) * 8;

    return Transform.translate(
      offset: Offset(0, dy),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: pop,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: page.accent.withOpacity(0.07)),
                ),
                Container(
                  width: 162,
                  height: 162,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      page.secondary.withOpacity(0.18),
                      page.accent.withOpacity(0.06),
                    ]),
                  ),
                ),
                Container(
                  width: 118,
                  height: 118,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                          color: page.accent.withOpacity(0.20),
                          blurRadius: 28,
                          offset: const Offset(0, 10)),
                    ],
                  ),
                  child: Center(child: _emoji()),
                ),
              ],
            ),
          ),
          Positioned.fill(child: _badge()),
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String text;
  final Color color;
  const _BadgeChip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Manrope',
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// ─── Floating card ───────────────────────────────────────────────────────────

class _FloatingCard extends StatefulWidget {
  final _G item;
  final int order, pageIndex;
  final double pw, ph, t, delta, float;
  final Color accent;

  const _FloatingCard({
    required this.item,
    required this.order,
    required this.pageIndex,
    required this.pw,
    required this.ph,
    required this.t,
    required this.delta,
    required this.float,
    required this.accent,
  });

  @override
  State<_FloatingCard> createState() => _FloatingCardState();
}

class _FloatingCardState extends State<_FloatingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tap = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 550));

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cw = 62.0, ch = 70.0;
    final it = widget.item;

    // Staggered entrance (~80ms apart)
    final start = 0.10 + widget.order * 0.09;
    final local = ((widget.t - start) / 0.45).clamp(0.0, 1.0);
    final curve = [
      Curves.easeOutBack,
      Curves.bounceOut,
      Curves.elasticOut
    ][widget.pageIndex];
    final c = curve.transform(local);

    double dx = 0, dy = 0, entryScale = 1;
    switch (widget.pageIndex) {
      case 0: // fly in from the edges
        dx = (it.x - 0.5).sign * widget.pw * 0.8 * (1 - c);
        break;
      case 1: // drop in from the top
        dy = -widget.ph * 0.9 * (1 - c);
        break;
      default: // pop
        entryScale = c;
    }

    // Parallax: bigger cards move faster
    dx += widget.delta * widget.pw * (0.12 + it.s * 0.30);

    // Idle float
    final phase = (it.x * 1.7 + it.y * 2.3).remainder(1.0);
    final ft = widget.float + phase;
    dx += math.cos(ft * math.pi * 2) * 2;
    dy += math.sin(ft * math.pi * 2) * 5;

    return Positioned(
      left: it.x * widget.pw - cw / 2,
      top: it.y * widget.ph - ch / 2,
      child: Transform.translate(
        offset: Offset(dx, dy),
        child: Opacity(
          opacity: local.clamp(0.0, 1.0),
          child: GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              _tap.forward(from: 0);
            },
            child: AnimatedBuilder(
              animation: _tap,
              builder: (_, child) {
                final v = _tap.value;
                final bounce = 1 + 0.25 * math.sin(v * math.pi);
                final wiggle = math.sin(v * math.pi * 4) * 0.15 * (1 - v);
                return Transform.rotate(
                  angle: it.r * math.pi / 180 + wiggle,
                  child: Transform.scale(
                      scale: it.s * entryScale * bounce, child: child),
                );
              },
              child: Container(
                width: cw,
                height: ch,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color: widget.accent.withOpacity(0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 5)),
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 5,
                        offset: const Offset(0, 2)),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(it.e, style: const TextStyle(fontSize: 26)),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        it.l,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
