import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/assignments/assignment_event.dart';
import '../../../blocs/assignments/assignment_state.dart';
import '../../../blocs/driver_profile/driver_profile_bloc.dart';
import '../../../blocs/order_details/order_detail_bloc.dart';
import '../../../blocs/order_details/order_detail_event.dart';
import '../../../blocs/order_details/order_detail_state.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../data/models/delivery_assignment_model.dart';
import '../../../data/models/order_detail_model.dart';
import '../../../data/repositories/chat_repository.dart';
import '../../widgets/delivery_proof_sheet.dart';
import '../../widgets/live_order_tile_map.dart';
import '../../widgets/verify_otp_sheet.dart';
import '../chat/order_chat_screen.dart';

class AssignmentDetailScreen extends StatefulWidget {
  final DeliveryAssignmentModel assignment;

  const AssignmentDetailScreen({super.key, required this.assignment});

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  final _maps = GoogleMapsService.instance;
  final _tileMapCtrl = LiveOrderTileMapController();
  final _chatRepo = ChatRepository();
  StreamSubscription? _gpsSub;
  Timer? _gpsTimer;

  LatLng? _storeLatLng;
  LatLng? _driverLatLng;
  LatLng? _customerLatLng;

  double _bearing = 0.0;
  double? _speedKmh;
  List<LatLng> _routePoints = const [];
  String _storeName = '';
  String _storeAddress = '';
  String _customerAddress = '';
  bool _mapResolved = false;
  int _chatUnreadCount = 0;

  @override
  void initState() {
    super.initState();
    _seedInitialCoordinates();
    _loadData();
    _initMap();
    if (widget.assignment.status.isActive) {
      _gpsTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (mounted) _syncGps(silent: true);
      });
    }
  }

  void _seedInitialCoordinates() {
    final addr = widget.assignment.deliveryAddress;
    if (_maps.isValidCoord(addr.latitude, addr.longitude)) {
      _customerLatLng = LatLng(addr.latitude!, addr.longitude!);
    }
    final profile = context.read<DriverProfileBloc>().state.profile;
    if (_maps.isValidCoord(
        profile?.currentLatitude, profile?.currentLongitude)) {
      _driverLatLng =
          LatLng(profile!.currentLatitude!, profile.currentLongitude!);
    }
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _gpsTimer?.cancel();
    super.dispose();
  }

  void _loadData() {
    context
        .read<AssignmentBloc>()
        .add(LoadAssignmentByIdEvent(widget.assignment.id));
    final oid = widget.assignment.orderId.isNotEmpty
        ? widget.assignment.orderId
        : widget.assignment.orderNumber;
    if (oid.isNotEmpty) {
      context.read<OrderDetailBloc>().add(LoadOrderDetailsEvent(oid));
      _refreshChatUnreadCount(oid);
    }
  }

  Future<void> _refreshChatUnreadCount(String orderId) async {
    if (orderId.trim().isEmpty) return;
    final count = await _chatRepo.getUnreadCount(orderId.trim());
    if (mounted && count != _chatUnreadCount) {
      setState(() => _chatUnreadCount = count);
    }
  }

  Future<void> _openOrderChat({
    required DeliveryAssignmentModel current,
    required String customerName,
    required String customerPhone,
    required String customerProfileImage,
  }) async {
    final oid = current.orderId.isNotEmpty
        ? current.orderId
        : current.orderNumber;
    if (oid.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderChatScreen(
          orderId: oid,
          orderNumber: current.displayOrderNumber,
          customerName: customerName,
          customerPhone: customerPhone,
          customerProfileImage: customerProfileImage,
        ),
      ),
    );
    if (mounted) {
      _refreshChatUnreadCount(oid);
    }
  }

  Future<void> _initMap() async {
    final pos = await _maps.getCurrentPosition();
    if (pos != null && mounted) {
      setState(() {
        _driverLatLng = LatLng(pos.latitude, pos.longitude);
        if (pos.speed > 0) _speedKmh = pos.speed * 3.6;
      });
    }

    await _resolveAndRoute(null);

    _gpsSub =
        _maps.getPositionStream(distanceFilterMeters: 5).listen((p) async {
      if (!mounted) return;
      final prev = _driverLatLng;
      final next = LatLng(p.latitude, p.longitude);
      setState(() {
        _driverLatLng = next;
        _bearing = p.heading != 0
            ? p.heading
            : (prev != null ? _maps.bearingBetween(prev, next) : _bearing);
        if (p.speed > 0) _speedKmh = p.speed * 3.6;
      });
    });
  }

  Future<void> _resolveAndRoute(OrderDetailModel? order) async {
    final res = await _maps.resolveEndpoints(
      assignment: widget.assignment,
      order: order,
      currentStoreLatLng: _storeLatLng,
      currentStoreName: _storeName,
      currentStoreAddress: _storeAddress,
      currentDriverLatLng: _driverLatLng,
    );

    final effectiveDriver = res.driverLatLng ?? _driverLatLng;
    final effectiveCustomer = res.customerLatLng ?? _customerLatLng;
    final effectiveStore = res.storeLatLng ?? _storeLatLng;

    final origin = effectiveDriver ?? effectiveStore;
    final dest = effectiveCustomer;
    List<LatLng> pts = const [];
    if (origin != null &&
        dest != null &&
        origin != dest &&
        _maps.distanceKm(origin, dest) <= 500) {
      pts = await _maps.getRoutePolyline(origin, dest);
    }

    if (!mounted) return;
    setState(() {
      _storeLatLng = effectiveStore;
      if (res.storeName.isNotEmpty) _storeName = res.storeName;
      if (res.storeAddress.isNotEmpty) _storeAddress = res.storeAddress;
      _driverLatLng = effectiveDriver;
      _customerLatLng = effectiveCustomer;
      if (res.customerAddress.isNotEmpty) {
        _customerAddress = res.customerAddress;
      }
      _routePoints = pts;
      if (_bearing == 0.0 && pts.length >= 2) {
        _bearing = _maps.bearingBetween(pts[0], pts[1]);
      }
      _mapResolved = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitMap();
    });
  }

  Future<void> _syncGps({bool silent = true}) async {
    final pos = await _maps.getCurrentPosition();
    if (pos != null && mounted) {
      final next = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _driverLatLng = next;
        if (pos.speed > 0) _speedKmh = pos.speed * 3.6;
      });
    }
    if (_driverLatLng != null && mounted) {
      context.read<AssignmentBloc>().add(
            UpdateDeliveryLocationEvent(
              assignmentId: widget.assignment.id,
              latitude: _driverLatLng!.latitude,
              longitude: _driverLatLng!.longitude,
              accuracy: pos?.accuracy,
              speed: _speedKmh,
              silent: silent,
            ),
          );
    }
    final oid = widget.assignment.orderId;
    if (oid.isNotEmpty && mounted) {
      context.read<OrderDetailBloc>().add(RefreshOrderTrackingEvent(oid));
    }
  }

  void _fitMap() {
    final pts = <LatLng>[
      if (_driverLatLng != null) _driverLatLng!,
      if (_customerLatLng != null) _customerLatLng!,
      if (_storeLatLng != null) _storeLatLng!,
    ];
    if (pts.isNotEmpty) {
      _tileMapCtrl.fitPoints(pts);
    }
  }

  void _focusPoint(LatLng? pt) {
    if (pt != null) {
      _tileMapCtrl.moveTo(pt, zoom: 16.0);
    }
  }

  String _fmtTimelineDate(DateTime? dt) =>
      dt == null ? '' : DateFormat('dd MMM yyyy, hh:mm a').format(dt);

  Widget _card({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AssignmentBloc, AssignmentState>(
      builder: (context, assignState) {
        final current =
            assignState.byId(widget.assignment.id) ?? widget.assignment;
        final isBusy = assignState.isActionInProgress &&
            assignState.activeAssignmentId == current.id;

        return BlocConsumer<OrderDetailBloc, OrderDetailState>(
          listener: (context, orderState) {
            final order = orderState.orderFor(current.orderId) ??
                orderState.orderFor(current.orderNumber);
            if (order != null) _resolveAndRoute(order);
          },
          builder: (context, orderState) {
            final order = orderState.orderFor(current.orderId) ??
                orderState.orderFor(current.orderNumber);
            final customerName = (order?.customerName.isNotEmpty == true)
                ? order!.customerName
                : current.effectiveCustomerName;
            final customerPhone = (order?.customerPhone.isNotEmpty == true)
                ? order!.customerPhone
                : current.effectiveCustomerPhone;
            final customerEmail = (order?.customerEmail.isNotEmpty == true)
                ? order!.customerEmail
                : (order?.tracking.customerEmail.isNotEmpty == true
                    ? order!.tracking.customerEmail
                    : current.customerEmail);
            final customerProfileImage =
                (order?.customerProfileImage.isNotEmpty == true)
                    ? order!.customerProfileImage
                    : (order?.tracking.customerProfileImage.isNotEmpty == true
                        ? order!.tracking.customerProfileImage
                        : current.customerProfileImage);
            final address = current.deliveryAddress.addressLine1.isNotEmpty
                ? current.deliveryAddress
                : (order?.deliveryAddress ?? current.deliveryAddress);
            final readableCustomerAddr = address.fullAddress.isNotEmpty
                ? address.fullAddress
                : _customerAddress;

            final itemCount = order != null
                ? (order.totalItemQuantity > 0
                    ? order.totalItemQuantity
                    : order.items.length)
                : 0;
            final appBarSubtitle = (order != null && order.totalAmount > 0)
                ? '$itemCount ${itemCount == 1 ? 'item' : 'items'} • ${CurrencyFormatter.format(order.totalAmount)}'
                : current.status.displayLabel;

            final orderTitle = current.displayOrderNumber.startsWith('Order')
                ? current.displayOrderNumber
                : 'Order #${current.displayOrderNumber.replaceFirst(RegExp(r'^#'), '')}';

            return Scaffold(
              backgroundColor: const Color(0xFFF8FAFC),
              appBar: AppBar(
                backgroundColor: Colors.white,
                elevation: 0.5,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                  onPressed: () => AppNavigator.safePop(context),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orderTitle,
                      style: AppTextStyles.heading2.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      appBarSubtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              body: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async => _loadData(),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
                  children: [
                    // 1. Top Status Hero Banner
                    _buildStatusHeroBanner(current),
                    const SizedBox(height: 12),

                    // 2. Live Map & Store Hub / Delivering To Card
                    _buildLiveMapCard(
                      current,
                      address,
                      customerName,
                      readableCustomerAddr,
                    ),
                    const SizedBox(height: 12),

                    // 3. Customer Profile & Contact Card
                    _buildCustomerContactCard(
                      current: current,
                      address: address,
                      customerName: customerName,
                      customerPhone: customerPhone,
                      customerEmail: customerEmail,
                      customerProfileImage: customerProfileImage,
                    ),
                    const SizedBox(height: 12),

                    // 4. Order Status Timeline Card
                    _buildOrderStatusTimelineCard(current, order),
                    const SizedBox(height: 12),

                    // 5. Ordered Items & Total Paid Card
                    _buildOrderedItemsCard(order, orderState.isLoading),
                    const SizedBox(height: 12),

                    // 6. Doorstep Delivery Proof Card (Photo / Signature)
                    _buildDoorstepDeliveryProofCard(current, customerName),
                  ],
                ),
              ),
              bottomNavigationBar: current.status.isActive
                  ? _buildBottomBar(current, isBusy)
                  : null,
            );
          },
        );
      },
    );
  }

  Widget _buildStatusHeroBanner(DeliveryAssignmentModel current) {
    final (
      String title,
      String subtitle,
      IconData icon,
      List<Color> gradientColors
    ) = switch (current.status) {
      AssignmentStatus.delivered => (
        'Order Delivered! 🎉',
        'Order successfully delivered. Customer OTP verified.',
        Icons.check_circle_rounded,
        const [Color(0xFF0C831F), Color(0xFF096A19)],
      ),
      AssignmentStatus.outForDelivery => (
        'Out for Delivery',
        'En route to customer address. Verify OTP on arrival.',
        Icons.two_wheeler_rounded,
        const [Color(0xFF0C831F), Color(0xFF096A19)],
      ),
      AssignmentStatus.pickedUp => (
        'Order Picked Up',
        'Items collected from store hub. Start delivery when ready.',
        Icons.inventory_2_rounded,
        const [Color(0xFF0C831F), Color(0xFF096A19)],
      ),
      AssignmentStatus.accepted => (
        'Order Accepted',
        'Proceed to store hub to pick up the order items.',
        Icons.thumb_up_alt_rounded,
        const [Color(0xFF0C831F), Color(0xFF096A19)],
      ),
      AssignmentStatus.assigned => (
        'New Order Assigned',
        'Accept this order to begin pickup & delivery.',
        Icons.assignment_ind_rounded,
        const [Color(0xFF0C831F), Color(0xFF096A19)],
      ),
      AssignmentStatus.rejected || AssignmentStatus.failed => (
        'Order Cancelled',
        'This delivery assignment was cancelled.',
        Icons.cancel_rounded,
        const [Color(0xFFDC2626), Color(0xFFB91C1C)],
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.heading3.copyWith(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Colors.white.withOpacity(0.92),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              current.status.displayLabel.toUpperCase(),
              style: AppTextStyles.bodySmall.copyWith(
                color: gradientColors.first,
                fontWeight: FontWeight.w800,
                fontSize: 9.5,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMapCard(
    DeliveryAssignmentModel current,
    DeliveryAddressSnapshot address,
    String customerName,
    String readableCustomerAddr,
  ) {
    final origin = _driverLatLng ?? _storeLatLng;
    final routeDist = _routePoints.length >= 2
        ? _maps.routeDistanceKm(_routePoints)
        : null;
    final rawDistKm = (routeDist != null && routeDist > 0.01)
        ? routeDist
        : ((origin != null && _customerLatLng != null)
            ? _maps.distanceKm(origin, _customerLatLng!)
            : null);
    final distKm =
        (rawDistKm != null && rawDistKm > 0.01 && rawDistKm < 500)
            ? rawDistKm
            : null;

    final mapCenter = _driverLatLng ??
        _customerLatLng ??
        _storeLatLng ??
        (_mapResolved ? const LatLng(17.6868, 83.2185) : null);

    final storeTitle = _storeName.trim().isNotEmpty
        ? _storeName.trim()
        : 'Freshies Quick Commerce';
    final storeSub = _storeAddress.trim().isNotEmpty
        ? _storeAddress.trim()
        : 'Plot 42, Freshies Hub, Technology Park, Phase 1';

    final addrLabel =
        address.label.trim().isNotEmpty ? address.label.trim() : 'Home';
    final deliverToTitle = customerName.trim().isNotEmpty
        ? '$addrLabel • ${customerName.trim()}'
        : addrLabel;

    return _card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Top Map Status & Icon Actions Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              distKm != null
                                  ? 'LIVE • Updated just now • ${distKm.toStringAsFixed(1)} km'
                                  : 'LIVE • Updated just now',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // 1. Focus Scooter Marker Icon Button
                _mapHeaderIconBtn(
                  icon: Icons.two_wheeler_rounded,
                  accentColor: const Color(0xFFEA580C),
                  onTap: () => _focusPoint(_driverLatLng ?? mapCenter),
                ),
                const SizedBox(width: 6),
                // 2. Fit Route Bounds Icon Button
                _mapHeaderIconBtn(
                  icon: Icons.center_focus_strong_rounded,
                  onTap: _fitMap,
                ),
                const SizedBox(width: 6),
                // 3. Green Directions Icon Button
                InkWell(
                  onTap: () => _maps.openExternalMaps(
                    context: context,
                    origin: origin,
                    dest: _customerLatLng,
                    address: readableCustomerAddr,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.turn_right_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Street-Level Interactive Map (shows only real resolved GPS / geocoded locations)
          SizedBox(
            height: 235,
            width: double.infinity,
            child: mapCenter == null
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : LiveOrderTileMap(
                    controller: _tileMapCtrl,
                    initialCenter: mapCenter,
                    initialZoom: 15.5,
                    storeLatLng: _storeLatLng,
                    driverLatLng: _driverLatLng,
                    customerLatLng: _customerLatLng,
                    routePoints: _routePoints,
                    driverBearing: _bearing,
                  ),
          ),

          // Store Hub & Delivering To Details
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // Store Hub Row
                InkWell(
                  onTap: () => _focusPoint(_storeLatLng ?? mapCenter),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          size: 19,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'STORE HUB  ',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  TextSpan(
                                    text: storeTitle,
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              storeSub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 12.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: Color(0xFFF1F5F9)),
                ),

                // Delivering To Row
                InkWell(
                  onTap: () => _focusPoint(_customerLatLng ?? mapCenter),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          size: 19,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'DELIVERING TO  ',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFDC2626),
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  TextSpan(
                                    text: deliverToTitle,
                                    style: AppTextStyles.bodyLarge.copyWith(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (readableCustomerAddr.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                readableCustomerAddr,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySmall.copyWith(
                                  fontSize: 12.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapHeaderIconBtn({
    required IconData icon,
    required VoidCallback onTap,
    Color? accentColor,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: accentColor ?? const Color(0xFFE2E8F0),
            width: accentColor != null ? 1.3 : 1.0,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: accentColor ?? const Color(0xFF1E293B),
        ),
      ),
    );
  }

  Widget _buildCustomerAvatarWidget(String rawImageUrl) {
    const fallbackIcon = Icon(
      Icons.person_rounded,
      color: AppColors.primary,
      size: 24,
    );
    final trimmed = rawImageUrl.trim();
    if (trimmed.isEmpty) return fallbackIcon;

    if (trimmed.startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx >= 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: 48,
            height: 48,
            errorBuilder: (_, __, ___) => fallbackIcon,
          );
        } catch (_) {
          return fallbackIcon;
        }
      }
    }

    final resolved = ApiClient.instance.resolveMediaUrl(trimmed);
    return Image.network(
      resolved,
      fit: BoxFit.cover,
      width: 48,
      height: 48,
      errorBuilder: (_, __, ___) => fallbackIcon,
    );
  }

  Widget _buildCustomerContactCard({
    required DeliveryAssignmentModel current,
    required DeliveryAddressSnapshot address,
    required String customerName,
    required String customerPhone,
    required String customerEmail,
    required String customerProfileImage,
  }) {
    final addrLabel = address.label.trim().toUpperCase();
    return _card(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.primary.withOpacity(0.35),
                width: 1.5,
              ),
            ),
            child: ClipOval(
              child: _buildCustomerAvatarWidget(customerProfileImage),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'CUSTOMER PROFILE',
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (addrLabel.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          addrLabel,
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  customerName.isNotEmpty ? customerName : 'Customer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.heading3.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                if (customerPhone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    customerPhone,
                    style: AppTextStyles.bodySmall.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
                if (customerEmail.trim().isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    customerEmail.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Chat with Customer Button (with live unread badge)
          Stack(
            clipBehavior: Clip.none,
            children: [
              InkWell(
                onTap: () => _openOrderChat(
                  current: current,
                  customerName: customerName,
                  customerPhone: customerPhone,
                  customerProfileImage: customerProfileImage,
                ),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                  ),
                  child: const Icon(
                    Icons.forum_rounded,
                    color: AppColors.primary,
                    size: 19,
                  ),
                ),
              ),
              if (_chatUnreadCount > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      _chatUnreadCount > 9 ? '9+' : '$_chatUnreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (customerPhone.isNotEmpty) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: () => launchUrl(
                Uri(scheme: 'tel', path: customerPhone.trim()),
              ),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.call_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderStatusTimelineCard(
    DeliveryAssignmentModel current,
    OrderDetailModel? order,
  ) {
    final step = current.status.stepIndex;
    final assignedStr = _fmtTimelineDate(current.assignedAt);
    final pickedStr = _fmtTimelineDate(current.pickedUpAt);
    final deliveredStr = _fmtTimelineDate(current.deliveredAt);

    final timelineSteps =
        <({String title, String subtitle, bool done, bool highlight})>[
      (
        title: 'Assigned',
        subtitle:
            'Order assigned to delivery partner${assignedStr.isNotEmpty ? ' • $assignedStr' : ''}',
        done: step >= 0,
        highlight: step == 0,
      ),
      (
        title: 'Accepted',
        subtitle:
            'Delivery partner accepted the order${assignedStr.isNotEmpty ? ' • $assignedStr' : ''}',
        done: step >= 1,
        highlight: step == 1,
      ),
      (
        title: 'Picked Up',
        subtitle:
            'Order picked up from fulfillment store${pickedStr.isNotEmpty ? ' • $pickedStr' : ''}',
        done: step >= 2,
        highlight: step == 2,
      ),
      (
        title: 'Out for Delivery',
        subtitle:
            'Delivery partner is on the way to customer${pickedStr.isNotEmpty ? ' • $pickedStr' : ''}',
        done: step >= 3,
        highlight: step == 3,
      ),
      (
        title: 'Delivered',
        subtitle:
            'Order successfully delivered. Customer OTP verified.${deliveredStr.isNotEmpty ? ' • $deliveredStr' : ''}',
        done: step >= 4,
        highlight: step == 4,
      ),
    ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Order Status Timeline',
                style: AppTextStyles.heading3.copyWith(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Text(
                'LIVE • Updated just now',
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(timelineSteps.length, (i) {
            final item = timelineSteps[i];
            final isLast = i == timelineSteps.length - 1;
            final nextDone = !isLast && timelineSteps[i + 1].done;

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: item.done
                              ? AppColors.primary
                              : const Color(0xFFE2E8F0),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 14,
                          color:
                              item.done ? Colors.white : const Color(0xFF94A3B8),
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: nextDone
                                ? AppColors.primary
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontSize: 14,
                              fontWeight: item.done
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: item.done
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 12.5,
                              color: item.highlight && item.title == 'Delivered'
                                  ? AppColors.primary
                                  : const Color(0xFF64748B),
                              fontWeight:
                                  item.highlight && item.title == 'Delivered'
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildOrderedItemsCard(OrderDetailModel? order, bool isLoading) {
    final items = order?.items ?? const <OrderItemModel>[];
    final payMethod = (order?.paymentMethod.trim().isNotEmpty == true)
        ? order!.paymentMethod.trim()
        : 'UPI';
    final isCod = order != null && order.isCod && !order.isPaid;
    final totalLabel =
        isCod ? 'Cash to Collect ($payMethod)' : 'Total Paid ($payMethod)';

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ordered Items (${items.length})',
            style: AppTextStyles.heading3.copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          if (isLoading && items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity}x ${item.productName}',
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontSize: 13.5,
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      CurrencyFormatter.format(item.totalPrice),
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (order != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: Color(0xFFF1F5F9)),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  totalLabel,
                  style: AppTextStyles.heading3.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  CurrencyFormatter.format(order.totalAmount),
                  style: AppTextStyles.heading2.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProofImage(String rawUrl, {double? height, BoxFit fit = BoxFit.cover}) {
    final trimmed = rawUrl.trim();
    final fallback = Container(
      height: height,
      width: double.infinity,
      color: const Color(0xFFF1F5F9),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Color(0xFF94A3B8),
        size: 30,
      ),
    );
    if (trimmed.isEmpty) return fallback;

    if (trimmed.startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx >= 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            width: double.infinity,
            height: height,
            fit: fit,
          );
        } catch (_) {}
      }
      return fallback;
    }

    return Image.network(
      ApiClient.instance.resolveMediaUrl(trimmed),
      width: double.infinity,
      height: height,
      fit: fit,
      loadingBuilder: (ctx, child, progress) => progress == null
          ? child
          : Container(
              height: height,
              color: const Color(0xFFF8FAFC),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            ),
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  void _openProofFullScreen(DeliveryProofModel p) {
    if (p.imageUrl.trim().isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      p.proofType.toUpperCase() == 'SIGNATURE'
                          ? 'Customer Signature'
                          : 'Doorstep Photo',
                      style: AppTextStyles.heading3.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 460),
              child: InteractiveViewer(
                child: _buildProofImage(p.imageUrl, fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _proofDetailRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 15, color: const Color(0xFF64748B)),
            const SizedBox(width: 8),
            SizedBox(
              width: 74,
              child: Text(
                label,
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildDoorstepDeliveryProofCard(
    DeliveryAssignmentModel current,
    String customerName,
  ) {
    final proofs = current.proofs.reversed.toList(); // newest first
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      proofs.isEmpty
                          ? 'Doorstep Delivery Proof'
                          : 'Doorstep Delivery Proof (${proofs.length})',
                      style: AppTextStyles.heading3.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Photo or signature at customer doorstep',
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 34,
                child: OutlinedButton.icon(
                  onPressed: () => showDeliveryProofSheet(
                    context,
                    assignmentId: current.id,
                    defaultRecipientName: customerName,
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 15),
                  label: const Text(
                    'Add Proof',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (proofs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                'No delivery proof uploaded yet',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: 12.5,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            )
          else
            ...proofs.map((p) {
              final isSignature = p.proofType.toUpperCase() == 'SIGNATURE';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (p.imageUrl.trim().isNotEmpty)
                      GestureDetector(
                        onTap: () => _openProofFullScreen(p),
                        child: Stack(
                          children: [
                            Container(
                              color: isSignature
                                  ? Colors.white
                                  : const Color(0xFFF1F5F9),
                              child: _buildProofImage(
                                p.imageUrl,
                                height: isSignature ? 110 : 170,
                                fit: isSignature
                                    ? BoxFit.contain
                                    : BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.zoom_out_map_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isSignature
                                          ? Icons.draw_rounded
                                          : Icons.photo_camera_rounded,
                                      size: 12,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isSignature ? 'SIGNATURE' : 'PHOTO',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              InkWell(
                                onTap: () => showDeliveryProofSheet(
                                  context,
                                  assignmentId: current.id,
                                  defaultRecipientName: customerName,
                                  existingProof: p,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.edit_outlined,
                                        size: 13,
                                        color: Color(0xFF2563EB),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'Edit',
                                        style: AppTextStyles.bodySmall.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF2563EB),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (p.id.trim().isNotEmpty) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () => _confirmDeleteProof(
                                    current.id,
                                    p,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF2F2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 13,
                                          color: Color(0xFFDC2626),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          'Delete',
                                          style:
                                              AppTextStyles.bodySmall.copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFFDC2626),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (p.recipientName.trim().isNotEmpty)
                            _proofDetailRow(
                              Icons.person_outline_rounded,
                              'Received by',
                              p.recipientName.trim(),
                            ),
                          if (p.notes.trim().isNotEmpty)
                            _proofDetailRow(
                              Icons.notes_rounded,
                              'Notes',
                              p.notes.trim(),
                            ),
                          if (p.createdAt != null)
                            _proofDetailRow(
                              Icons.schedule_rounded,
                              'Uploaded on',
                              _fmtTimelineDate(p.createdAt),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteProof(
    String assignmentId,
    DeliveryProofModel proof,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text(
          'Delete Delivery Proof?',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to delete this uploaded delivery proof?',
          style: TextStyle(fontSize: 13.5, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<AssignmentBloc>().add(
            DeleteDeliveryProofEvent(
              assignmentId: assignmentId,
              proofId: proof.id,
            ),
          );
    }
  }

  Widget _buildBottomBar(
    DeliveryAssignmentModel current,
    bool isBusy,
  ) {
    final bloc = context.read<AssignmentBloc>();
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: isBusy
          ? const SizedBox(
              height: 46,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          : switch (current.status) {
              AssignmentStatus.assigned => SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => bloc.add(
                      UpdateAssignmentStatusEvent(
                        assignmentId: current.id,
                        status: AssignmentStatus.accepted,
                      ),
                    ),
                    child: const Text('Accept Order'),
                  ),
                ),
              AssignmentStatus.accepted => SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => bloc.add(
                      UpdateAssignmentStatusEvent(
                        assignmentId: current.id,
                        status: AssignmentStatus.pickedUp,
                      ),
                    ),
                    child: const Text('Confirm Pickup'),
                  ),
                ),
              AssignmentStatus.pickedUp => SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => bloc.add(
                      UpdateAssignmentStatusEvent(
                        assignmentId: current.id,
                        status: AssignmentStatus.outForDelivery,
                      ),
                    ),
                    child: const Text('Start Out for Delivery'),
                  ),
                ),
              AssignmentStatus.outForDelivery => SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () async {
                      final ok = await showVerifyOtpSheet(
                        context,
                        assignmentId: current.id,
                        orderId: current.orderId,
                        orderNumber: current.displayOrderNumber,
                        customerName: current.effectiveCustomerName,
                      );
                      if (ok == true && mounted) _loadData();
                    },
                    child: const Text('Enter OTP & Deliver'),
                  ),
                ),
              _ => const SizedBox.shrink(),
            },
    );
  }
}
