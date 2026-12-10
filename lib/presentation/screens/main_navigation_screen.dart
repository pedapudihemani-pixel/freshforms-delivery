import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/assignments/assignment_bloc.dart';
import '../../blocs/assignments/assignment_event.dart';
import '../../blocs/assignments/assignment_state.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/auth/auth_state.dart';
import '../../blocs/driver_profile/driver_profile_bloc.dart';
import '../../blocs/driver_profile/driver_profile_event.dart';
import '../../blocs/notification/notification_bloc.dart';
import '../../blocs/notification/notification_event.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_ui.dart';
import 'assignments/assignments_list_screen.dart';
import 'home/driver_dashboard_screen.dart';
import 'profile/driver_profile_screen.dart';

// ─── Nav item model (3 Tabs Only: Home, Deliveries, Profile) ─────────────────

class _CurvedNavItem {
  final IconData activeIcon;
  final IconData inactiveIcon;
  final String label;

  const _CurvedNavItem({
    required this.activeIcon,
    required this.inactiveIcon,
    required this.label,
  });
}

const _kCurvedNavItems = [
  _CurvedNavItem(
    activeIcon: Icons.home_rounded,
    inactiveIcon: Icons.home_outlined,
    label: 'Home',
  ),
  _CurvedNavItem(
    activeIcon: Icons.local_shipping_rounded,
    inactiveIcon: Icons.local_shipping_outlined,
    label: 'Deliveries',
  ),
  _CurvedNavItem(
    activeIcon: Icons.person_rounded,
    inactiveIcon: Icons.person_outline_rounded,
    label: 'Profile',
  ),
];

// ─── Main Navigation Screen ───────────────────────────────────────────────────

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  final List<int> _tabHistory = <int>[0];
  DateTime? _lastBackPressTime;
  Timer? _assignmentPollTimer;

  // Animation controller for the gliding notch position (matching Customer App)
  late final AnimationController _notchController;
  late Animation<double> _notchAnimation;
  double _prevIndex = 0.0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _kCurvedNavItems.length - 1);
    if (_currentIndex != 0) {
      _tabHistory.add(_currentIndex);
    }
    _prevIndex = _currentIndex.toDouble();

    _notchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _notchAnimation = Tween<double>(begin: _prevIndex, end: _prevIndex).animate(
      CurvedAnimation(parent: _notchController, curve: Curves.easeInOutCubic),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bootstrapDriverData();
    });

    _assignmentPollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        context
            .read<AssignmentBloc>()
            .add(const LoadMyAssignmentsEvent(silent: true));
      }
    });
  }

  @override
  void dispose() {
    _assignmentPollTimer?.cancel();
    _notchController.dispose();
    super.dispose();
  }

  void _bootstrapDriverData() {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthenticatedState) {
      context
          .read<DriverProfileBloc>()
          .add(LoadDriverProfileEvent(authState.user.effectiveDriverId));
    }
    context.read<AssignmentBloc>().add(const LoadMyAssignmentsEvent());
    context.read<NotificationBloc>().add(StartNotificationsEvent());
  }

  void _selectScreen(int newIndex, {bool recordHistory = true}) {
    final target = newIndex.clamp(0, _kCurvedNavItems.length - 1);
    if (target == _currentIndex) return;

    if (recordHistory) {
      if (target == 0) {
        _tabHistory
          ..clear()
          ..add(0);
      } else {
        _tabHistory.remove(target);
        _tabHistory.add(target);
      }
    }

    if (target == 1) {
      context
          .read<AssignmentBloc>()
          .add(const LoadMyAssignmentsEvent(silent: true));
    }

    HapticFeedback.lightImpact();

    _notchAnimation = Tween<double>(
      begin: _currentIndex.toDouble(),
      end: target.toDouble(),
    ).animate(
      CurvedAnimation(parent: _notchController, curve: Curves.easeInOutCubic),
    );

    _notchController.forward(from: 0.0);

    setState(() {
      _currentIndex = target;
    });
  }

  Future<bool> _onWillPop() async {
    // 1. If not on Dashboard/Home tab, navigate back through tab history to Home
    if (_currentIndex != 0) {
      if (_tabHistory.length > 1) {
        _tabHistory.removeLast();
        final prevTab = _tabHistory.last;
        _selectScreen(prevTab, recordHistory: false);
      } else {
        _tabHistory
          ..clear()
          ..add(0);
        _selectScreen(0, recordHistory: false);
      }
      return false;
    }

    // 2. On Dashboard/Home tab: require double-back within 2 seconds to exit app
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
  Widget build(BuildContext context) {
    final screens = [
      DriverDashboardScreen(onSwitchTab: _selectScreen),
      const AssignmentsListScreen(),
      const DriverProfileScreen(),
    ];

    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: IndexedStack(
          index: _currentIndex,
          children: screens,
        ),
        bottomNavigationBar: AnimatedBuilder(
          animation: _notchAnimation,
          builder: (context, _) {
            return _CurvedBottomNav(
              activeIndex: _currentIndex,
              animatedIndex: _notchAnimation.value,
              onTap: _selectScreen,
            );
          },
        ),
      ),
    );
  }
}

// ─── Curved Bottom Navigation Bar (3 Icons Only) ──────────────────────────────

class _CurvedBottomNav extends StatelessWidget {
  final int activeIndex;
  final double animatedIndex;
  final ValueChanged<int> onTap;

  const _CurvedBottomNav({
    required this.activeIndex,
    required this.animatedIndex,
    required this.onTap,
  });

  int _badgeForIndex(int index, AssignmentState assignState) {
    if (index == 1) return assignState.activeAssignments.length;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final totalBarHeight = 64.0 + bottomPadding;
    final itemCount = _kCurvedNavItems.length;

    return BlocBuilder<AssignmentBloc, AssignmentState>(
      builder: (context, assignState) {
        final activeBadge = _badgeForIndex(activeIndex, assignState);

        return SizedBox(
          height: totalBarHeight + 16,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalWidth = constraints.maxWidth;
              final itemWidth = totalWidth / itemCount;
              final circleCenterX = (animatedIndex + 0.5) * itemWidth;

              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  // ─── Curved White Bar with Scoop Notch ──────────────────────
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: CustomPaint(
                      painter: _CurvedNotchPainter(
                        notchCenterX: circleCenterX,
                        barHeight: totalBarHeight,
                      ),
                      child: SizedBox(
                        height: totalBarHeight,
                        child: SafeArea(
                          top: false,
                          child: SizedBox(
                            height: 64,
                            child: Row(
                              children: List.generate(itemCount, (index) {
                                final item = _kCurvedNavItems[index];
                                final isSelected = activeIndex == index;
                                final badgeCount =
                                    _badgeForIndex(index, assignState);

                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => onTap(index),
                                    behavior: HitTestBehavior.opaque,
                                    child: Center(
                                      child: isSelected
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                  top: 36),
                                              child: Text(
                                                item.label,
                                                style: const TextStyle(
                                                  fontFamily: 'Manrope',
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            )
                                          : Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    Icon(
                                                      item.inactiveIcon,
                                                      size: 22,
                                                      color: const Color(
                                                          0xFF64748B),
                                                    ),
                                                    if (badgeCount > 0)
                                                      Positioned(
                                                        right: -5,
                                                        top: -3,
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(2.5),
                                                          decoration:
                                                              BoxDecoration(
                                                            color:
                                                                AppColors.error,
                                                            shape:
                                                                BoxShape.circle,
                                                            border: Border.all(
                                                              color:
                                                                  Colors.white,
                                                              width: 1.2,
                                                            ),
                                                          ),
                                                          constraints:
                                                              const BoxConstraints(
                                                            minWidth: 14,
                                                            minHeight: 14,
                                                          ),
                                                          child: Text(
                                                            badgeCount > 9
                                                                ? '9+'
                                                                : '$badgeCount',
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontSize: 7.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w900,
                                                            ),
                                                            textAlign: TextAlign
                                                                .center,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  item.label,
                                                  style: const TextStyle(
                                                    fontFamily: 'Manrope',
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ─── Elevated Circular Floating Button ──────────────────────
                  Positioned(
                    bottom: totalBarHeight - 24,
                    left: circleCenterX - 27,
                    child: GestureDetector(
                      onTap: () => onTap(activeIndex),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFF1F5F9),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.20),
                              blurRadius: 14,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              _kCurvedNavItems[activeIndex].activeIcon,
                              color: AppColors.primary,
                              size: 26,
                            ),
                            if (activeBadge > 0)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: AppColors.error,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                    minHeight: 16,
                                  ),
                                  child: Text(
                                    activeBadge > 9 ? '9+' : '$activeBadge',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

// ─── Smooth Curved Scoop Notch Custom Painter ─────────────────────────────────

class _CurvedNotchPainter extends CustomPainter {
  final double notchCenterX;
  final double barHeight;

  _CurvedNotchPainter({
    required this.notchCenterX,
    required this.barHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const notchRadius = 32.0;
    const depth = 28.0;
    final cx = notchCenterX;

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.06)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

    final path = Path();

    path.moveTo(0, 0);

    final leftStart = cx - notchRadius - 16;
    path.lineTo(leftStart, 0);

    path.cubicTo(
      cx - notchRadius - 6,
      0,
      cx - notchRadius,
      depth * 0.65,
      cx - notchRadius * 0.5,
      depth,
    );

    path.cubicTo(
      cx - notchRadius * 0.25,
      depth * 1.08,
      cx + notchRadius * 0.25,
      depth * 1.08,
      cx + notchRadius * 0.5,
      depth,
    );

    path.cubicTo(
      cx + notchRadius,
      depth * 0.65,
      cx + notchRadius + 6,
      0,
      cx + notchRadius + 16,
      0,
    );

    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawPath(path, shadowPaint);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CurvedNotchPainter oldDelegate) {
    return oldDelegate.notchCenterX != notchCenterX ||
        oldDelegate.barHeight != barHeight;
  }
}
