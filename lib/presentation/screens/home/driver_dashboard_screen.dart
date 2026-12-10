import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/assignments/assignment_event.dart';
import '../../../blocs/assignments/assignment_state.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../blocs/driver_profile/driver_profile_bloc.dart';
import '../../../blocs/driver_profile/driver_profile_event.dart';
import '../../../blocs/driver_profile/driver_profile_state.dart';
import '../../../blocs/notification/notification_bloc.dart';
import '../../../blocs/notification/notification_state.dart';
import '../../../core/constants/app_assets.dart';
import '../../../core/services/order_alert_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_animations.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../data/models/delivery_assignment_model.dart';
import '../../widgets/assignment_card.dart';
import '../../widgets/verify_otp_sheet.dart';
import '../assignments/assignment_detail_screen.dart';
import '../notifications/notifications_screen.dart';

class DriverDashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const DriverDashboardScreen({super.key, this.onSwitchTab});

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen> {
  static const _deepGreen = Color(0xFF053B1C);
  static const _midGreen = Color(0xFF0A612E);
  static const _emerald = Color(0xFF0E7A39);
  static const _gold = Color(0xFFF5C451);
  static const _goldBright = Color(0xFFF7CE68);
  static const _sapphire = Color(0xFF3730A3);

  DateTime? _lastBackPressedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final authState = context.read<AuthBloc>().state;
        final driverId =
            authState is AuthenticatedState ? authState.user.effectiveDriverId : '';
        context
            .read<DriverProfileBloc>()
            .add(LoadDriverAvailabilityEvent(driverId));
      }
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) {
          OrderAlertService.instance.requestNotificationPermission();
        }
      });
    });
  }

  Future<bool> _onWillPopDashboard() async {
    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      HapticFeedback.lightImpact();
      AppSnackBar.info(context, 'Press back again to exit');
      return false;
    }
    await SystemNavigator.pop();
    return true;
  }

  Future<void> _refreshAll() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthenticatedState) {
      final driverId = authState.user.effectiveDriverId;
      context.read<DriverProfileBloc>()
        ..add(LoadDriverProfileEvent(driverId))
        ..add(LoadDriverAvailabilityEvent(driverId));
    }
    context.read<AssignmentBloc>().add(const LoadMyAssignmentsEvent());
    await Future.delayed(const Duration(milliseconds: 450));
  }

  void _openDetail(DeliveryAssignmentModel item) => AppNavigator.pushUnique(
        context,
        page: AssignmentDetailScreen(assignment: item),
        routeName: '/assignment/${item.id}',
      );

  Future<void> _handleVerifyOtp(DeliveryAssignmentModel item) async {
    final ok = await showVerifyOtpSheet(
      context,
      assignmentId: item.id,
      orderId: item.orderId,
      orderNumber: item.displayOrderNumber,
      customerName: item.effectiveCustomerName,
    );
    if (ok == true && mounted) _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final todayStr = DateFormat('EEE, dd MMM').format(DateTime.now());

    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: _onWillPopDashboard,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        body: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _PageAmbientBubblePainter()),
              ),
            ),
            RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refreshAll,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader(topPad, todayStr)),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildKpiAndGraphSection(),
                        const SizedBox(height: 18),
                        _buildDeliveriesSections(),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(double topPad, String todayStr) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        return BlocConsumer<DriverProfileBloc, DriverProfileState>(
          listenWhen: (prev, curr) =>
              prev.isTogglingAvailability && !curr.isTogglingAvailability,
          listener: (context, driverState) {
            if (driverState.errorMessage != null) {
              AppSnackBar.error(context, driverState.errorMessage!);
            } else if (driverState.successMessage != null) {
              AppSnackBar.success(context, driverState.successMessage!);
            }
          },
          builder: (context, driverState) {
            final user =
                authState is AuthenticatedState ? authState.user : null;
            final name = driverState.profile?.fullName.isNotEmpty == true
                ? driverState.profile!.fullName
                : (user?.name ?? '');
            final vehicleType = (driverState.profile?.vehicleType ?? '').trim();
            final vehicleNo = (driverState.profile?.vehicleNumber ?? '').trim();
            final contact = (user?.phone ?? '').trim().isNotEmpty
                ? user!.phone.trim()
                : (user?.email ?? '').trim();

            return Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_deepGreen, _midGreen, _emerald],
                  stops: [0.0, 0.55, 1.0],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x29053B1C),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(4)),
                child: CustomPaint(
                  painter: const _HeaderBubblePatternPainter(),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: const LinearGradient(
                                  colors: [_goldBright, _gold],
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                padding: const EdgeInsets.all(2),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.asset(
                                    AppAssets.logo,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.eco_outlined,
                                      color: _midGreen,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'FRESHIES FARMS FLEET',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: _gold,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  if (name.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.heading1.copyWith(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            _buildDutyToggle(
                              context,
                              isOnDuty: driverState.isAvailable,
                              isBusy: driverState.isTogglingAvailability,
                              driverId: driverState.profile?.id ??
                                  (user?.effectiveDriverId ?? ''),
                            ),
                            const SizedBox(width: 8),
                            BlocBuilder<NotificationBloc, NotificationState>(
                              builder: (context, notifState) => GestureDetector(
                                onTap: () => AppNavigator.pushUnique(
                                  context,
                                  page: const NotificationsScreen(),
                                  routeName: '/notifications',
                                ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.13),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.22),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.notifications_none_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    if (notifState.unreadCount > 0)
                                      Positioned(
                                        right: -3,
                                        top: -3,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: _gold,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            border: Border.all(
                                                color: _deepGreen, width: 1.5),
                                          ),
                                          child: Text(
                                            notifState.unreadCount > 9
                                                ? '9+'
                                                : '${notifState.unreadCount}',
                                            style: const TextStyle(
                                              color: Color(0xFF1A1D20),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () => widget.onSwitchTab?.call(2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.18)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(
                                    Icons.electric_moped_outlined,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        vehicleType.isNotEmpty
                                            ? vehicleType
                                            : (contact.isNotEmpty
                                                ? contact
                                                : todayStr),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            AppTextStyles.bodyMedium.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        todayStr,
                                        style: AppTextStyles.bodySmall.copyWith(
                                          color: Colors.white.withOpacity(0.80),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (vehicleNo.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                          colors: [_goldBright, _gold]),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      vehicleNo,
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: const Color(0xFF1A1D20),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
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
      },
    );
  }

  Widget _buildDutyToggle(
    BuildContext context, {
    required bool isOnDuty,
    required bool isBusy,
    required String driverId,
  }) {
    return GestureDetector(
      onTap: isBusy
          ? null
          : () {
              HapticFeedback.mediumImpact();
              context.read<DriverProfileBloc>().add(
                    ToggleDriverAvailabilityEvent(
                      driverId: driverId,
                      isAvailable: !isOnDuty,
                    ),
                  );
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: isOnDuty
              ? const Color(0xFF16A34A).withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isOnDuty
                ? const Color(0xFF4ADE80)
                : Colors.white.withValues(alpha: 0.28),
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isOnDuty ? 'ON DUTY' : 'OFF DUTY',
              style: TextStyle(
                fontFamily: 'Manrope',
                color: isOnDuty ? Colors.white : Colors.white.withValues(alpha: 0.78),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 30,
              height: 17,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: isOnDuty
                    ? const Color(0xFF22C55E)
                    : Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment:
                    isOnDuty ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: isBusy
                      ? const Padding(
                          padding: EdgeInsets.all(2),
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: AppColors.primary,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiAndGraphSection() {
    return BlocBuilder<AssignmentBloc, AssignmentState>(
      builder: (context, s) {
        final all = s.assignments;
        final assignedCount =
            all.where((a) => a.status == AssignmentStatus.assigned).length;
        final acceptedCount =
            all.where((a) => a.status == AssignmentStatus.accepted).length;
        final pickedUpCount =
            all.where((a) => a.status == AssignmentStatus.pickedUp).length;
        final outCount = all
            .where((a) => a.status == AssignmentStatus.outForDelivery)
            .length;
        final deliveredCount =
            all.where((a) => a.status == AssignmentStatus.delivered).length;
        final activeCount = s.activeAssignments.length;
        final totalCount = all.isEmpty ? 1 : all.length;

        return Column(
          children: [
            // 1. 3-Column KPI Cards with Mini Sparkline Bars (Zero Overflow)
            Row(
              children: [
                Expanded(
                  child: _BubbleKpiCard(
                    title: 'In Progress',
                    value: '$activeCount',
                    ratio: (activeCount / totalCount).clamp(0.12, 1.0),
                    bars: const [0.35, 0.55, 0.45, 0.75, 1.0],
                    icon: Icons.local_shipping_outlined,
                    color: const Color(0xFF0C831F),
                    softBg: const Color(0xFFE6F6EC),
                    onTap: () => widget.onSwitchTab?.call(1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BubbleKpiCard(
                    title: 'Assigned',
                    value: '$assignedCount',
                    ratio: (assignedCount / totalCount).clamp(0.12, 1.0),
                    bars: const [0.40, 0.70, 0.50, 0.85, 0.65],
                    icon: Icons.assignment_ind_outlined,
                    color: const Color(0xFFB45309),
                    softBg: const Color(0xFFFEF3C7),
                    onTap: () => widget.onSwitchTab?.call(1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _BubbleKpiCard(
                    title: 'Delivered',
                    value: '$deliveredCount',
                    ratio: (deliveredCount / totalCount).clamp(0.12, 1.0),
                    bars: const [0.30, 0.50, 0.65, 0.80, 1.0],
                    icon: Icons.workspace_premium_outlined,
                    color: _sapphire,
                    softBg: const Color(0xFFEEF2FF),
                    onTap: () => widget.onSwitchTab?.call(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 2. Delivery Status Breakdown Graph Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFE8ECEF)),
                boxShadow: AppColors.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Icon(
                              Icons.bar_chart_rounded,
                              size: 16,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Delivery Status Analytics',
                            style: AppTextStyles.heading3.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${all.length} Total Orders',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 86,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _StatusGraphBar(
                          label: 'Assigned',
                          count: assignedCount,
                          total: totalCount,
                          color: const Color(0xFFD97706),
                        ),
                        _StatusGraphBar(
                          label: 'Accepted',
                          count: acceptedCount,
                          total: totalCount,
                          color: AppColors.accentBlue,
                        ),
                        _StatusGraphBar(
                          label: 'Picked Up',
                          count: pickedUpCount,
                          total: totalCount,
                          color: const Color(0xFF7C3AED),
                        ),
                        _StatusGraphBar(
                          label: 'On Way',
                          count: outCount,
                          total: totalCount,
                          color: const Color(0xFF059669),
                        ),
                        _StatusGraphBar(
                          label: 'Delivered',
                          count: deliveredCount,
                          total: totalCount,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDeliveriesSections() {
    return BlocBuilder<AssignmentBloc, AssignmentState>(
      builder: (context, state) {
        final active = state.activeAssignments;
        final recent = state.completedAssignments;

        if (state.isLoading && !state.hasLoaded) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text('Active Deliveries',
                        style: AppTextStyles.heading2.copyWith(fontSize: 16)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F6EC),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${active.length}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: const Color(0xFF0C831F),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.onSwitchTab != null)
                  GestureDetector(
                    onTap: () => widget.onSwitchTab!(1),
                    child: Text(
                      'View All',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: const Color(0xFF6B7280),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (active.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 56),
                child: Center(
                  child: Text(
                    'No Data Found',
                    style: AppTextStyles.heading3.copyWith(
                      fontSize: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              )
            else
              ...List.generate(active.length, (i) {
                final item = active[i];
                final bloc = context.read<AssignmentBloc>();
                return StaggeredItem(
                  index: i,
                  child: AssignmentCard(
                    assignment: item,
                    isBusy: state.isActionInProgress &&
                        state.activeAssignmentId == item.id,
                    onTap: () => _openDetail(item),
                    onAccept: () => bloc.add(UpdateAssignmentStatusEvent(
                      assignmentId: item.id,
                      status: AssignmentStatus.accepted,
                    )),
                    onPickUp: () => bloc.add(UpdateAssignmentStatusEvent(
                      assignmentId: item.id,
                      status: AssignmentStatus.pickedUp,
                    )),
                    onStartDelivery: () => bloc.add(UpdateAssignmentStatusEvent(
                      assignmentId: item.id,
                      status: AssignmentStatus.outForDelivery,
                    )),
                    onVerifyOtp: () => _handleVerifyOtp(item),
                  ),
                );
              }),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Completed Deliveries',
                  style: AppTextStyles.heading2.copyWith(fontSize: 16)),
              const SizedBox(height: 10),
              ...recent.take(5).map((item) {
                final isFailed = item.status == AssignmentStatus.failed ||
                    item.status == AssignmentStatus.rejected;
                final dt =
                    item.deliveredAt ?? item.pickedUpAt ?? item.assignedAt;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PressableScale(
                    onTap: () => _openDetail(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFE8ECEF)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isFailed
                                  ? const Color(0xFFFFEBEE)
                                  : const Color(0xFFE6F6EC),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Icon(
                              isFailed
                                  ? Icons.close_rounded
                                  : Icons.check_rounded,
                              color: isFailed
                                  ? AppColors.error
                                  : const Color(0xFF0C831F),
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.displayOrderNumber,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyLarge.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5),
                                ),
                                if (dt != null)
                                  Text(
                                    '${item.status.displayLabel} · ${DateFormat('h:mm a').format(dt)}',
                                    style: AppTextStyles.bodySmall
                                        .copyWith(fontSize: 11.5),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isFailed
                                  ? const Color(0xFFFFEBEE)
                                  : const Color(0xFFE6F6EC),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.status.displayLabel.toUpperCase(),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: isFailed
                                    ? AppColors.error
                                    : const Color(0xFF0C831F),
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}

class _BubbleKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final double ratio;
  final List<double> bars;
  final IconData icon;
  final Color color;
  final Color softBg;
  final VoidCallback onTap;

  const _BubbleKpiCard({
    required this.title,
    required this.value,
    required this.ratio,
    required this.bars,
    required this.icon,
    required this.color,
    required this.softBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFFE8ECEF)),
          boxShadow: AppColors.cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: CustomPaint(
            painter: _CardCornerBubblePainter(color: color),
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: softBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Icon(icon, color: color, size: 16),
                      ),
                      // Mini Sparkline Bar Graph (Zero Overflow)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(bars.length, (i) {
                          final h = 7.0 + 13.0 * bars[i] * ratio;
                          return Container(
                            width: 3.2,
                            height: h.clamp(5.0, 20.0),
                            margin: const EdgeInsets.only(left: 2),
                            decoration: BoxDecoration(
                              color: i == bars.length - 1
                                  ? color
                                  : color.withOpacity(0.28),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.heading1.copyWith(fontSize: 21),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusGraphBar extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;

  const _StatusGraphBar({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final frac = total <= 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    final barHeight = count == 0 ? 6.0 : (14.0 + 36.0 * frac);

    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            '$count',
            style: AppTextStyles.bodySmall.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: count > 0 ? color : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 24,
            height: barHeight,
            decoration: BoxDecoration(
              color: count > 0 ? color : const Color(0xFFE5E7EB),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBubblePatternPainter extends CustomPainter {
  const _HeaderBubblePatternPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final softWhite = Paint()..color = Colors.white.withOpacity(0.06);
    final softGold = Paint()..color = const Color(0xFFF5C451).withOpacity(0.09);
    final softMint = Paint()..color = const Color(0xFF34D399).withOpacity(0.08);
    final goldRing = Paint()
      ..color = const Color(0xFFF5C451).withOpacity(0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawCircle(Offset(w * 0.88, h * 0.14), 56, softGold);
    canvas.drawCircle(Offset(w * 0.88, h * 0.14), 56, goldRing);
    canvas.drawCircle(Offset(w * 0.74, h * 0.26), 26, softWhite);
    canvas.drawCircle(Offset(w * 0.94, h * 0.52), 34, softMint);
    canvas.drawCircle(Offset(w * 0.10, h * 0.88), 48, softWhite);
    canvas.drawCircle(Offset(w * 0.48, h * 0.86), 28, softGold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CardCornerBubblePainter extends CustomPainter {
  final Color color;
  const _CardCornerBubblePainter({required this.color});

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawCircle(
      Offset(s.width - 8, s.height - 6),
      34,
      Paint()..color = color.withOpacity(0.05),
    );
    canvas.drawCircle(
      Offset(s.width - 38, s.height - 22),
      16,
      Paint()..color = color.withOpacity(0.03),
    );
  }

  @override
  bool shouldRepaint(covariant _CardCornerBubblePainter old) =>
      old.color != color;
}

class _PageAmbientBubblePainter extends CustomPainter {
  const _PageAmbientBubblePainter();

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawCircle(
      Offset(s.width * 0.92, s.height * 0.42),
      64,
      Paint()..color = const Color(0xFF0C831F).withOpacity(0.028),
    );
    canvas.drawCircle(
      Offset(s.width * 0.08, s.height * 0.58),
      52,
      Paint()..color = const Color(0xFFF5C451).withOpacity(0.04),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
