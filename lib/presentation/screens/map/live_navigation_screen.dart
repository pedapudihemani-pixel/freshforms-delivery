import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/assignments/assignment_event.dart';
import '../../../blocs/assignments/assignment_state.dart';
import '../../../blocs/order_details/order_detail_bloc.dart';
import '../../../blocs/order_details/order_detail_event.dart';
import '../../../blocs/order_details/order_detail_state.dart';
import '../../../core/services/google_maps_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_animations.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../data/models/delivery_assignment_model.dart';
import '../../../data/models/order_detail_model.dart';
import '../../widgets/live_order_tile_map.dart';
import '../../widgets/verify_otp_sheet.dart';

class LiveNavigationScreen extends StatefulWidget {
  final DeliveryAssignmentModel assignment;
  final OrderDetailModel? order;

  const LiveNavigationScreen({
    super.key,
    required this.assignment,
    this.order,
  });

  @override
  State<LiveNavigationScreen> createState() => _LiveNavigationScreenState();
}

class _LiveNavigationScreenState extends State<LiveNavigationScreen> {
  final _maps = GoogleMapsService.instance;
  final _tileMapCtrl = LiveOrderTileMapController();
  StreamSubscription? _gpsSub;
  Timer? _pollTimer;

  LatLng? _storeLatLng;
  LatLng? _driverLatLng;
  LatLng? _customerLatLng;

  String _storeName = '';
  String _storeAddress = '';
  String _driverAddress = '';
  String _customerAddress = '';
  List<LatLng> _routePoints = const [];

  double? _distanceKm;
  double? _speedKmh;
  double? _accuracyM;
  double _bearing = 0.0;
  bool _followDriver = true;
  bool _mapResolved = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) _syncLocation(silent: true);
    });
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final oid = widget.assignment.orderId.isNotEmpty
        ? widget.assignment.orderId
        : widget.assignment.orderNumber;
    if (oid.isNotEmpty && mounted) {
      context.read<OrderDetailBloc>().add(LoadOrderDetailsEvent(oid));
    }

    final pos = await _maps.getCurrentPosition(
      context: mounted ? context : null,
    );
    if (pos != null && mounted) {
      _driverLatLng = LatLng(pos.latitude, pos.longitude);
      if (pos.speed > 0) _speedKmh = pos.speed * 3.6;
      if (pos.accuracy > 0) _accuracyM = pos.accuracy;
    }

    await _resolveAndRoute(widget.order);

    _gpsSub = _maps.getPositionStream(distanceFilterMeters: 5).listen((p) async {
      if (!mounted) return;
      final prev = _driverLatLng;
      final next = LatLng(p.latitude, p.longitude);
      final heading = p.heading != 0
          ? p.heading
          : (prev != null ? _maps.bearingBetween(prev, next) : _bearing);
      setState(() {
        _driverLatLng = next;
        _bearing = heading;
        if (p.speed > 0) _speedKmh = p.speed * 3.6;
        if (p.accuracy > 0) _accuracyM = pos?.accuracy ?? p.accuracy;
        if (_customerLatLng != null) {
          _distanceKm = _maps.distanceKm(next, _customerLatLng!);
        }
      });
      if (_followDriver) {
        _tileMapCtrl.moveTo(next, zoom: 16.0);
      }
      _broadcastGps(next, silent: true);
      if (prev == null || _maps.distanceKm(prev, next) > 0.03) {
        final place = await _maps.reverseGeocode(next.latitude, next.longitude);
        if (mounted && place != null && place.formattedAddress.isNotEmpty) {
          setState(() => _driverAddress = place.formattedAddress);
        }
      }
    });
  }

  Future<void> _resolveAndRoute(OrderDetailModel? order) async {
    final resolved = await _maps.resolveEndpoints(
      assignment: widget.assignment,
      order: order,
      currentStoreLatLng: _storeLatLng,
      currentStoreName: _storeName,
      currentStoreAddress: _storeAddress,
      currentDriverLatLng: _driverLatLng,
    );

    final origin = resolved.driverLatLng ?? resolved.storeLatLng;
    final dest = resolved.customerLatLng;
    List<LatLng> poly = const [];
    double? dist;
    if (origin != null && dest != null && origin != dest) {
      poly = await _maps.getRoutePolyline(origin, dest);
      dist = _maps.distanceKm(origin, dest);
    }

    if (!mounted) return;
    setState(() {
      _storeLatLng = resolved.storeLatLng;
      _storeName = resolved.storeName;
      _storeAddress = resolved.storeAddress;
      _driverLatLng = resolved.driverLatLng;
      if (resolved.driverAddress.isNotEmpty) {
        _driverAddress = resolved.driverAddress;
      }
      _customerLatLng = resolved.customerLatLng;
      if (resolved.customerAddress.isNotEmpty) {
        _customerAddress = resolved.customerAddress;
      }
      _routePoints = poly;
      _distanceKm = dist;
      _mapResolved = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitAll();
    });
  }

  void _broadcastGps(LatLng pos, {bool silent = true}) {
    if (!mounted) return;
    context.read<AssignmentBloc>().add(
          UpdateDeliveryLocationEvent(
            assignmentId: widget.assignment.id,
            latitude: pos.latitude,
            longitude: pos.longitude,
            accuracy: _accuracyM,
            speed: _speedKmh,
            silent: silent,
          ),
        );
  }

  Future<void> _syncLocation({bool silent = true}) async {
    final pos = await _maps.getCurrentPosition(
      context: silent ? null : context,
    );
    if (pos != null && mounted) {
      final next = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _driverLatLng = next;
        if (pos.speed > 0) _speedKmh = pos.speed * 3.6;
        if (pos.accuracy > 0) _accuracyM = pos.accuracy;
      });
      final place = await _maps.reverseGeocode(next.latitude, next.longitude);
      if (mounted && place != null && place.formattedAddress.isNotEmpty) {
        setState(() => _driverAddress = place.formattedAddress);
      }
    }
    if (_driverLatLng != null) _broadcastGps(_driverLatLng!, silent: silent);
    final oid = widget.assignment.orderId;
    if (oid.isNotEmpty && mounted) {
      context.read<OrderDetailBloc>().add(RefreshOrderTrackingEvent(oid));
    }
  }

  void _fitAll() {
    final pts = <LatLng>[
      if (_driverLatLng != null) _driverLatLng!,
      if (_customerLatLng != null) _customerLatLng!,
      if (_storeLatLng != null) _storeLatLng!,
    ];
    if (pts.isNotEmpty) _tileMapCtrl.fitPoints(pts);
  }

  void _focus(LatLng? pt) {
    if (pt == null) return;
    setState(() => _followDriver = false);
    _tileMapCtrl.moveTo(pt, zoom: 16.0);
  }

  Future<void> _handleCancel(DeliveryAssignmentModel current) async {
    if (!current.status.canCancel) return;
    final reason = await AppDialog.promptFailureReason(
      context,
      title: 'Cancel Order Assignment?',
      subtitle: 'Select the reason for cancelling this order:',
      reasons: const [
        'Vehicle breakdown / Heavy traffic',
        'Currently handling another far route',
        'Shift ending soon',
        'Other reason',
      ],
      confirmLabel: 'Cancel Order',
    );
    if (reason != null && mounted) {
      context.read<AssignmentBloc>().add(
            CancelAssignmentEvent(
              assignmentId: current.id,
              reason: reason,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OrderDetailBloc, OrderDetailState>(
      listenWhen: (p, c) => p.ordersById != c.ordersById,
      listener: (context, state) {
        final order = state.orderFor(widget.assignment.orderId) ??
            state.orderFor(widget.assignment.orderNumber);
        if (order != null) _resolveAndRoute(order);
      },
      child: BlocBuilder<AssignmentBloc, AssignmentState>(
        builder: (context, assignState) {
          final current =
              assignState.byId(widget.assignment.id) ?? widget.assignment;
          return BlocBuilder<OrderDetailBloc, OrderDetailState>(
            builder: (context, orderState) {
              final order = orderState.orderFor(current.orderId) ??
                  orderState.orderFor(current.orderNumber) ??
                  widget.order;
              final addr = current.deliveryAddress.addressLine1.isNotEmpty
                  ? current.deliveryAddress
                  : (order?.deliveryAddress ?? current.deliveryAddress);
              final readableCustomerAddr = addr.fullAddress.isNotEmpty
                  ? addr.fullAddress
                  : _customerAddress;
              final phone = (order?.customerPhone.isNotEmpty == true)
                  ? order!.customerPhone
                  : current.effectiveCustomerPhone;
              final target = _driverLatLng ??
                  _customerLatLng ??
                  _storeLatLng ??
                  (_mapResolved ? const LatLng(17.6868, 83.2185) : null);
              final eta = _distanceKm != null
                  ? (_distanceKm! * 3.0).clamp(2, 60).round()
                  : null;

              return Scaffold(
                backgroundColor: AppColors.background,
                appBar: AppBar(
                  backgroundColor: Colors.white,
                  elevation: 0.5,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                    onPressed: () => AppNavigator.safePop(context),
                  ),
                  title: Text(
                    '${current.displayOrderNumber} • ${current.status.displayLabel}',
                    style: AppTextStyles.heading3.copyWith(fontSize: 15.5),
                  ),
                  actions: [
                    IconButton(
                      onPressed: () => _syncLocation(silent: false),
                      tooltip: 'Update Current Location',
                      icon: const Icon(Icons.my_location_rounded,
                          color: AppColors.primary),
                    ),
                  ],
                ),
                body: Stack(
                  children: [
                    Positioned.fill(
                      child: target == null
                          ? const Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.primary),
                            )
                          : LiveOrderTileMap(
                              controller: _tileMapCtrl,
                              initialCenter: target,
                              initialZoom: 15.5,
                              storeLatLng: _storeLatLng,
                              driverLatLng: _driverLatLng,
                              customerLatLng: _customerLatLng,
                              routePoints: _routePoints,
                              driverBearing: _bearing,
                            ),
                    ),
                    // Top ETA & Current Location Banner
                    Positioned(
                      top: 12,
                      left: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                PulseBadge(
                                  pulseSize: 0.14,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _distanceKm != null && eta != null
                                        ? '${_distanceKm!.toStringAsFixed(1)} km • $eta mins'
                                        : current.status.displayLabel,
                                    style: AppTextStyles.heading3
                                        .copyWith(fontSize: 14.5),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _fitAll,
                                  icon: const Icon(
                                      Icons.center_focus_strong_rounded,
                                      size: 16),
                                  label: const Text('Fit Route'),
                                ),
                              ],
                            ),
                            if (_driverAddress.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.electric_moped_rounded,
                                      size: 14, color: Color(0xFFEA580C)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Current: $_driverAddress',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySmall
                                          .copyWith(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Bottom Route & Navigation Sheet
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 18,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppColors.elevatedShadow,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_storeName.isNotEmpty ||
                                _storeAddress.isNotEmpty) ...[
                              InkWell(
                                onTap: () => _focus(_storeLatLng),
                                child: Row(
                                  children: [
                                    const Icon(Icons.storefront_rounded,
                                        color: AppColors.primary, size: 18),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Pickup: ${_storeName.isNotEmpty ? _storeName : _storeAddress}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodyMedium
                                            .copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 16),
                            ],
                            InkWell(
                              onTap: () => _focus(_customerLatLng),
                              child: Row(
                                children: [
                                  const Icon(Icons.location_on_rounded,
                                      color: AppColors.error, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (current
                                            .effectiveCustomerName.isNotEmpty)
                                          Text(
                                            current.effectiveCustomerName,
                                            style: AppTextStyles.heading3
                                                .copyWith(fontSize: 14.5),
                                          ),
                                        if (readableCustomerAddr.isNotEmpty)
                                          Text(
                                            readableCustomerAddr,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodySmall
                                                .copyWith(fontSize: 11.5),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (phone.isNotEmpty)
                                    IconButton(
                                      onPressed: () => launchUrl(
                                          Uri(scheme: 'tel', path: phone)),
                                      icon: const Icon(Icons.call_rounded,
                                          color: AppColors.primary),
                                    ),
                                  ElevatedButton.icon(
                                    onPressed: () => _maps.openExternalMaps(
                                      context: context,
                                      origin: _driverLatLng ?? _storeLatLng,
                                      dest: _customerLatLng,
                                      address: readableCustomerAddr,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.accentBlue,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                    ),
                                    icon: const Icon(Icons.navigation_rounded,
                                        size: 16),
                                    label: const Text('Start Navigation',
                                        style: TextStyle(fontSize: 12)),
                                  ),
                                ],
                              ),
                            ),
                            if (current.status.isActive) ...[
                              const SizedBox(height: 12),
                              _buildActionRow(current),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildActionRow(DeliveryAssignmentModel current) {
    final bloc = context.read<AssignmentBloc>();
    return switch (current.status) {
      AssignmentStatus.assigned => Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _handleCancel(current),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                child: const Text('Cancel Order'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () => bloc.add(UpdateAssignmentStatusEvent(
                  assignmentId: current.id,
                  status: AssignmentStatus.accepted,
                )),
                child: const Text('Accept Assignment'),
              ),
            ),
          ],
        ),
      AssignmentStatus.accepted => Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _handleCancel(current),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                child: const Text('Cancel Order'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () => bloc.add(UpdateAssignmentStatusEvent(
                  assignmentId: current.id,
                  status: AssignmentStatus.pickedUp,
                )),
                child: const Text('Confirm Pickup'),
              ),
            ),
          ],
        ),
      AssignmentStatus.pickedUp => SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => bloc.add(UpdateAssignmentStatusEvent(
              assignmentId: current.id,
              status: AssignmentStatus.outForDelivery,
            )),
            child: const Text('Start Out for Delivery'),
          ),
        ),
      AssignmentStatus.outForDelivery => SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () async {
              final ok = await showVerifyOtpSheet(
                context,
                assignmentId: current.id,
                orderId: current.orderId,
                orderNumber: current.displayOrderNumber,
                customerName: current.effectiveCustomerName,
              );
              if (ok == true && mounted) AppNavigator.safePop(context);
            },
            icon: const Icon(Icons.verified_user_rounded, size: 18),
            label: const Text('Enter 4-Digit OTP & Deliver'),
          ),
        ),
      _ => const SizedBox.shrink(),
    };
  }
}
