import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_event.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';
import '../main_navigation_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

const double _logoAspect = 1.0;

const List<Offset> _pts = [
  Offset(0.185, 0.355),
  Offset(0.235, 0.265),
  Offset(0.305, 0.200),
  Offset(0.385, 0.165),
  Offset(0.455, 0.155),
  Offset(0.505, 0.155),
];
const double _ballR = 0.0136;

const double _totalMs = 6400;
const double _logoFadeAt = 500;
const double _heroAt = 1500;
const double _heroMs = 3510;
const double _celebrateAt = _heroAt + _heroMs;

const double _fallMs = 700;
const double _relaxMs = 90;
const double _finalRelaxMs = 110;
const List<double> _hopMs = [420, 380, 400, 400, 650];
const List<double> _hopH = [0.20, 0.10, 0.13, 0.10, 0.28];
const List<double> _landAt = [700, 1210, 1680, 2170, 2660];

const List<Color> _ballCols = [
  Color(0xFF0F9D4A),
  Color(0xFF8BC34A),
  Color(0xFFF5D90A),
  Color(0xFF0F7A3D),
  Color(0xFFC6E03A),
];

double _lerp(double a, double b, double t) => a + (b - a) * t;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _identifierFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;

  late final AnimationController _animCtrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  late final AnimationController _ballCtrl;
  late final AnimationController _floatCtrl;
  late final List<_LoginSpark> _sparks;

  static const _popEmoji = ['🛵', '📦', '🥕', '🍅', '⚡'];
  List<TextPainter> _popTp = [];
  double _lastLogoW = 0;
  bool _ballDone = false;
  DateTime? _lastBackPressTime;

  Future<bool> _onWillPopLogin() async {
    final nav = Navigator.of(context);
    if (nav.canPop()) return true;

    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      HapticFeedback.lightImpact();
      AppSnackBar.info(context, 'Press back again to exit');
      return false;
    }
    await SystemNavigator.pop();
    return true;
  }

  @override
  void initState() {
    super.initState();

    _animCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 550));
    _fade = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward();

    _ballCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6400),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          setState(() => _ballDone = true);
          _floatCtrl.repeat(reverse: true);
        }
      });

    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    final rnd = math.Random(42);
    _sparks = List.generate(
        12,
        (i) => _LoginSpark(
              angle: i / 12 * 2 * math.pi,
              distFrac: 0.07 + rnd.nextDouble() * 0.06,
              sizeFrac: 0.5 + rnd.nextDouble() * 0.5,
              color: _ballCols[i % 5],
            ));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      precacheImage(const AssetImage(AppAssets.logoSplash), context)
          .catchError((_) {})
          .whenComplete(() {
        if (mounted) _ballCtrl.forward();
      });
    });
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    _identifierFocus.dispose();
    _passwordFocus.dispose();
    _animCtrl.dispose();
    _ballCtrl.dispose();
    _floatCtrl.dispose();
    for (final t in _popTp) {
      t.dispose();
    }
    super.dispose();
  }

  void _ensurePopPainters(double logoW) {
    if ((logoW - _lastLogoW).abs() < 0.5 && _popTp.isNotEmpty) return;
    for (final t in _popTp) {
      t.dispose();
    }
    _lastLogoW = logoW;
    _popTp = _popEmoji.map((e) => _makeLoginTp(e, logoW * 0.06)).toList();
  }

  void _onLogin() {
    final identifier = _identifierCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (identifier.isEmpty || password.isEmpty) {
      AppSnackBar.error(
          context, 'Please enter your email/phone and password');
      return;
    }

    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
          LoginWithCredentialsEvent(
            identifier: identifier,
            password: password,
          ),
        );
  }

  Widget _buildLogoArea() {
    return LayoutBuilder(builder: (context, box) {
      final logoW = math.min(box.maxWidth, 124.0);
      final logoH = logoW / _logoAspect;
      _ensurePopPainters(logoW);

      return AnimatedBuilder(
        animation: Listenable.merge([_ballCtrl, _floatCtrl]),
        builder: (context, _) {
          final ms = _ballCtrl.value * _totalMs;

          double floatDy = 0;
          if (_ballDone && _floatCtrl.isAnimating) {
            final pe = Curves.easeInOut.transform(_floatCtrl.value);
            floatDy = pe < 0.5
                ? _lerp(0, -7, pe / 0.5)
                : _lerp(-7, 0, (pe - 0.5) / 0.5);
          }

          final fe = Curves.easeOut
              .transform(((ms - _logoFadeAt) / 700).clamp(0.0, 1.0));

          double pulse = 1.0;
          final pp = (ms - _celebrateAt) / 550;
          if (pp > 0 && pp < 1) {
            final pe = Curves.easeOut.transform(pp);
            pulse = pe < 0.5
                ? _lerp(1.0, 1.05, pe / 0.5)
                : _lerp(1.05, 1.0, (pe - 0.5) / 0.5);
          }

          Widget logoImg = Image.asset(
            AppAssets.logo,
            width: logoW,
            height: logoH,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(Icons.electric_moped_rounded,
                  size: 58, color: AppColors.primary),
            ),
          );

          final sp = (ms - _celebrateAt - 300) / 1000;
          if (sp > 0 && sp < 1) {
            final bx =
                _lerp(-logoW, 2 * logoW, Curves.easeInOut.transform(sp));
            logoImg = ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) {
                final c = Offset(bx, r.height / 2);
                final d = const Offset(0.966, 0.259) * (logoW * 0.2);
                return ui.Gradient.linear(
                  c - d,
                  c + d,
                  [
                    Colors.white.withOpacity(0.0),
                    Colors.white.withOpacity(0.75),
                    Colors.white.withOpacity(0.0),
                  ],
                  const [0.0, 0.5, 1.0],
                );
              },
              child: logoImg,
            );
          }

          return SizedBox(
            width: logoW,
            height: logoH + 14,
            child: Transform.translate(
              offset: Offset(0, floatDy),
              child: Transform.scale(
                scale: pulse,
                child: SizedBox(
                  width: logoW,
                  height: logoH,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Opacity(
                        opacity: fe,
                        child: Transform.scale(
                          scale: 0.9 + 0.1 * fe,
                          child: logoImg,
                        ),
                      ),
                      CustomPaint(
                        size: Size(logoW, logoH),
                        painter: _LogoLoginFxPainter(
                          ms: ms,
                          popTp: _popTp,
                          sparks: _sparks,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _onWillPopLogin,
      child: BlocListener<AuthBloc, AuthState>(
        listenWhen: (prev, curr) =>
            ModalRoute.of(context)?.isCurrent == true && prev != curr,
        listener: (context, state) {
          if (state is AuthenticatedState) {
            AppSnackBar.success(
                context, 'Welcome back, ${state.user.name}! 🛵');
            Navigator.pushAndRemoveUntil(
              context,
              FadeScalePageRoute(
                page: const MainNavigationScreen(),
                routeName: '/dashboard',
              ),
              (route) => false,
            );
          } else if (state is RegistrationSuccessState) {
            AppSnackBar.success(context, state.message);
          } else if (state is PasswordResetRequestedState) {
            AppSnackBar.success(context, state.message);
          } else if (state is PasswordResetSuccessState) {
            AppSnackBar.success(context, state.message);
          } else if (state is AuthErrorState) {
            AppSnackBar.error(context, state.message);
          }
        },
        child: Scaffold(
        backgroundColor: Colors.white,
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: SafeArea(
            child: FadeTransition(
              opacity: _fade,
              child: SlideTransition(
                position: _slide,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),

                      // Brand Header with Logo
                      Center(
                        child: Column(
                          children: [
                            _buildLogoArea(),
                            const SizedBox(height: 10),
                            Text(
                              'Freshies Farms',
                              style: AppTextStyles.heading1.copyWith(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Delivery Partner',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 36),

                      Text(
                        'Welcome back',
                        style: AppTextStyles.heading1.copyWith(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sign in to continue',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 28),

                      const _FieldLabel(text: 'Email or Phone Number'),
                      const SizedBox(height: 6),
                      _InputField(
                        controller: _identifierCtrl,
                        focusNode: _identifierFocus,
                        textInputAction: TextInputAction.next,
                        hint: 'Enter your email or phone number',
                        icon: Icons.person_outline_rounded,
                        onSubmitted: (_) {
                          FocusScope.of(context).requestFocus(_passwordFocus);
                        },
                      ),

                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const _FieldLabel(text: 'Password'),
                          GestureDetector(
                            onTap: () {
                              AppNavigator.pushUnique(
                                context,
                                page: ForgotPasswordScreen(
                                  initialIdentifier:
                                      _identifierCtrl.text.trim(),
                                ),
                                routeName: '/forgot-password',
                              );
                            },
                            child: Text(
                              'Forgot Password?',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _InputField(
                        controller: _passwordCtrl,
                        focusNode: _passwordFocus,
                        textInputAction: TextInputAction.done,
                        hint: 'Enter your password',
                        icon: Icons.lock_outline_rounded,
                        obscureText: _obscurePassword,
                        onSubmitted: (_) => _onLogin(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                        ),
                      ),

                      const SizedBox(height: 26),

                      BlocBuilder<AuthBloc, AuthState>(
                        builder: (context, authState) {
                          final isLoading = authState is AuthLoading;
                          return SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: isLoading ? null : _onLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              icon: isLoading
                                  ? const SizedBox.shrink()
                                  : const Icon(Icons.login_rounded, size: 19),
                              label: isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Sign In',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'New delivery partner? ',
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              AppNavigator.pushUnique(
                                context,
                                page: const RegisterScreen(),
                                routeName: '/register',
                              );
                            },
                            child: Text(
                              'Create Account',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }
}

class _LoginSpark {
  final double angle, distFrac, sizeFrac;
  final Color color;
  const _LoginSpark({
    required this.angle,
    required this.distFrac,
    required this.sizeFrac,
    required this.color,
  });
}

class _LoginHs {
  final double x, y, sx, sy;
  const _LoginHs(this.x, this.y, this.sx, this.sy);
}

TextPainter _makeLoginTp(String s, double fs) => TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: fs)),
      textDirection: TextDirection.ltr,
    )..layout();

void _drawLoginEmoji(Canvas c, TextPainter tp, double x, double y, double sc,
    double rot, double op) {
  if (op <= 0) return;
  c.save();
  c.translate(x, y);
  c.rotate(rot);
  c.scale(sc);
  final off = Offset(-tp.width / 2, -tp.height / 2);
  if (op < 0.999) {
    c.saveLayer(
      Rect.fromLTWH(off.dx - 4, off.dy - 4, tp.width + 8, tp.height + 8),
      Paint()..color = Colors.white.withOpacity(op),
    );
    tp.paint(c, off);
    c.restore();
  } else {
    tp.paint(c, off);
  }
  c.restore();
}

class _LogoLoginFxPainter extends CustomPainter {
  final double ms;
  final List<TextPainter> popTp;
  final List<_LoginSpark> sparks;

  const _LogoLoginFxPainter({
    required this.ms,
    required this.popTp,
    required this.sparks,
  });

  static _LoginHs _relax(Offset p, double u, double r) => _LoginHs(
      p.dx, p.dy + r * 0.35 * (1 - u), _lerp(1.35, 1, u), _lerp(0.7, 1, u));

  static _LoginHs _heroState(
      double tl, List<Offset> p, double w, double h, double r) {
    final f0 = Offset(p[0].dx - w * 0.06, -h * 0.55);
    if (tl < _fallMs) {
      final u = tl / _fallMs;
      return _LoginHs(
          _lerp(f0.dx, p[0].dx, u), _lerp(f0.dy, p[0].dy, u * u), 1, 1);
    }

    var t = tl - _fallMs;
    for (var k = 0; k < 5; k++) {
      if (t < _relaxMs) return _relax(p[k], t / _relaxMs, r);
      t -= _relaxMs;
      if (t < _hopMs[k]) {
        final u = t / _hopMs[k];
        final s = math.sin(u * math.pi);
        return _LoginHs(
          _lerp(p[k].dx, p[k + 1].dx, u),
          _lerp(p[k].dy, p[k + 1].dy, u) - h * _hopH[k] * 4 * u * (1 - u),
          1 - 0.08 * s,
          1 + 0.12 * s,
        );
      }
      t -= _hopMs[k];
    }
    if (t < _finalRelaxMs) return _relax(p[5], t / _finalRelaxMs, r);
    return _LoginHs(p[5].dx, p[5].dy, 1, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, r = _ballR * w;
    final p = _pts.map((e) => Offset(e.dx * w, e.dy * h)).toList();

    final tl = ms - _heroAt;
    if (tl >= 0) {
      final s = _heroState(tl, p, w, h, r);
      final ballPaint = Paint()
        ..shader = ui.Gradient.radial(
          Offset(-0.3 * r, -0.4 * r),
          1.91 * r,
          const [Color(0xFFFFF9B0), Color(0xFFF7DC1C), Color(0xFFE0B800)],
          const [0.0, 0.55, 1.0],
        );
      final fade = (tl / 120).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(s.x, s.y);
      canvas.scale(s.sx, s.sy);
      if (fade < 1) {
        canvas.saveLayer(
          Rect.fromCircle(center: Offset.zero, radius: r + 2),
          Paint()..color = Colors.white.withOpacity(fade),
        );
        canvas.drawCircle(Offset.zero, r, ballPaint);
        canvas.restore();
      } else {
        canvas.drawCircle(Offset.zero, r, ballPaint);
      }
      canvas.restore();
    }

    if (popTp.length == 5) {
      for (var k = 0; k < 5; k++) {
        final pr = (ms - _heroAt - _landAt[k]) / 1100;
        if (pr <= 0 || pr >= 1) continue;
        final pe = Curves.easeOut.transform(pr);
        final sg = k.isOdd ? 1.0 : -1.0;
        final a = p[k];
        double x, y, sc, rot, op;
        if (pe < 0.5) {
          final u = pe / 0.5;
          x = a.dx + sg * w * 0.03 * u;
          y = a.dy - h * 0.22 * u;
          sc = _lerp(0.2, 1.2, u);
          rot = sg * 20 * u;
          op = u;
        } else {
          final u = (pe - 0.5) / 0.5;
          x = _lerp(a.dx + sg * w * 0.03, a.dx + sg * w * 0.05, u);
          y = _lerp(a.dy - h * 0.22, a.dy - h * 0.12, u);
          sc = _lerp(1.2, 0.8, u);
          rot = _lerp(sg * 20, sg * 40, u);
          op = 1 - u;
        }
        _drawLoginEmoji(canvas, popTp[k], x, y, sc, rot * math.pi / 180, op);
      }
    }

    final tc = ms - _celebrateAt;
    if (tc > 0) {
      final d = p[5];
      for (var i = 0; i < 2; i++) {
        final pr = (tc - i * 200) / 900;
        if (pr <= 0 || pr >= 1) continue;
        final pe = Curves.easeOut.transform(pr);
        final sc = _lerp(1, 5, pe);
        canvas.drawCircle(
          d,
          (r - 1) * sc,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * sc
            ..color = const Color(0xFFF5D90A).withOpacity(_lerp(0.9, 0.0, pe)),
        );
      }

      final pr = tc / 800;
      if (pr < 1) {
        final pe = const Cubic(0.2, 0.8, 0.3, 1.0).transform(pr);
        for (final sp in sparks) {
          final dist = w * sp.distFrac * pe;
          final pos =
              d + Offset(math.cos(sp.angle), math.sin(sp.angle)) * dist;
          canvas.drawCircle(
            pos,
            r * sp.sizeFrac / 2 * _lerp(1, 0.2, pe),
            Paint()..color = sp.color.withOpacity(1 - pe),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LogoLoginFxPainter old) =>
      old.ms != ms || old.popTp != popTp;
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTextStyles.bodySmall.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        fontSize: 13,
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final Widget? suffixIcon;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const _InputField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.suffixIcon,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      obscureText: obscureText,
      style: AppTextStyles.bodyLarge
          .copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTextStyles.bodySmall
            .copyWith(color: AppColors.textMuted, fontSize: 14),
        prefixIcon:
            Icon(icon, color: AppColors.primary.withOpacity(0.75), size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: AppColors.primary.withOpacity(0.25)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        isDense: true,
      ),
    );
  }
}
