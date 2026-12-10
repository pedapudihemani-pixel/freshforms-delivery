import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/assignments/assignment_bloc.dart';
import '../../blocs/assignments/assignment_event.dart';
import '../../data/models/delivery_assignment_model.dart';
import '../../data/models/notification_model.dart';
import '../../data/repositories/delivery_assignment_repository.dart';
import '../../main.dart';
import '../../presentation/screens/assignments/assignment_detail_screen.dart';
import '../constants/app_assets.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/page_transitions.dart';

/// Handles both Native Android System Push Notifications
/// (`MethodChannel('com.freshfarms.delivery/push_notifications')`) and
/// Rapido-style Incoming Order Banner + Ringtone (`soundreality-telephone-ring-129620.mp3`).
class OrderAlertService {
  OrderAlertService._();
  static final OrderAlertService instance = OrderAlertService._();

  static const MethodChannel _pushChannel =
      MethodChannel('com.freshfarms.delivery/push_notifications');

  final AudioPlayer _ringPlayer = AudioPlayer();
  final Set<String> _alertedAssignedKeys = <String>{};
  final Set<String> _alertedNotificationIds = <String>{};

  bool _channelInitialized = false;
  bool _permissionRequested = false;
  bool _initialNotificationsSeeded = false;
  DateTime? _lastRingStartedAt;
  BuildContext? _dialogContext;
  Timer? _bannerTimer;

  /// Initializes the native Android push notification channel & tap listeners
  /// without prompting for notification permission (requested on the home page).
  Future<void> initPushNotifications() async {
    if (_channelInitialized || kIsWeb) return;
    _channelInitialized = true;

    _pushChannel.setMethodCallHandler((call) async {
      if (call.method == 'onNotificationTapped' && call.arguments is Map) {
        final map = Map<String, dynamic>.from(call.arguments as Map);
        await _openOrderFromPushTap(
          assignmentId: (map['assignmentId'] ?? '').toString(),
          orderId: (map['orderId'] ?? '').toString(),
        );
      }
    });

    try {
      final initial = await _pushChannel.invokeMethod('getInitialPayload');
      if (initial is Map) {
        final map = Map<String, dynamic>.from(initial);
        Future.delayed(const Duration(milliseconds: 900), () {
          _openOrderFromPushTap(
            assignmentId: (map['assignmentId'] ?? '').toString(),
            orderId: (map['orderId'] ?? '').toString(),
          );
        });
      }
    } catch (_) {}
  }

  /// Requests Android 13+ notification permission once the driver reaches the home page.
  Future<void> requestNotificationPermission() async {
    if (_permissionRequested || kIsWeb) return;
    _permissionRequested = true;
    try {
      await _pushChannel.invokeMethod('requestPermission');
    } catch (_) {}
  }

  Future<void> _openOrderFromPushTap({
    required String assignmentId,
    required String orderId,
  }) async {
    await stopRingAndDismiss();
    final ctx = appNavigatorKey.currentContext;
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;

    DeliveryAssignmentModel? match;
    if (ctx != null && ctx.mounted) {
      final state = ctx.read<AssignmentBloc>().state;
      if (assignmentId.isNotEmpty) {
        match = state.byId(assignmentId);
      }
      if (match == null && orderId.isNotEmpty) {
        for (final a in state.assignments) {
          if (a.orderId == orderId || a.orderNumber == orderId) {
            match = a;
            break;
          }
        }
      }
    }

    if (match == null) {
      try {
        final repo = DeliveryAssignmentRepository();
        if (assignmentId.isNotEmpty) {
          match = await repo.getAssignmentById(assignmentId);
        } else if (orderId.isNotEmpty) {
          final res = await repo.getMyAssignments(limit: 50);
          for (final a in res.items) {
            if (a.id == orderId ||
                a.orderId == orderId ||
                a.orderNumber == orderId) {
              match = a;
              break;
            }
          }
        }
      } catch (_) {}
    }

    if (match != null) {
      AppNavigator.pushUniqueWithState(
        nav,
        page: AssignmentDetailScreen(assignment: match),
        routeName: '/assignment/${match.id}',
      );
    }
  }

  Future<void> _sendSystemPushNotification({
    required String id,
    required String title,
    required String body,
    String assignmentId = '',
    String orderId = '',
  }) async {
    if (kIsWeb) return;
    try {
      await _pushChannel.invokeMethod('showOrderNotification', {
        'id': id,
        'title': title,
        'body': body,
        'assignmentId': assignmentId,
        'orderId': orderId,
      });
    } catch (_) {}
  }

  void reset() {
    _alertedAssignedKeys.clear();
    _alertedNotificationIds.clear();
    _initialNotificationsSeeded = false;
    stopRingAndDismiss();
  }

  /// Stops the incoming order ringtone and dismisses active dialogs/notifications.
  Future<void> stopRingAndDismiss() async {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    final dlgCtx = _dialogContext;
    _dialogContext = null;
    if (dlgCtx != null && dlgCtx.mounted) {
      try {
        Navigator.of(dlgCtx, rootNavigator: true).pop();
      } catch (_) {}
    }
    try {
      await _ringPlayer.stop();
    } catch (_) {}
    if (!kIsWeb) {
      try {
        await _pushChannel.invokeMethod('cancelNotification');
      } catch (_) {}
    }
  }

  String _keyFor(DeliveryAssignmentModel a) =>
      '${a.id}_${a.assignedAt?.millisecondsSinceEpoch ?? 0}';

  /// Called whenever assignments are loaded from `GET /api/v1/delivery-assignments/my-assignments`.
  void onAssignmentsUpdated(List<DeliveryAssignmentModel> assignments) {
    final currentAssignedKeys = <String>{};
    DeliveryAssignmentModel? newlyAssigned;

    for (final a in assignments) {
      if (a.status == AssignmentStatus.assigned) {
        final key = _keyFor(a);
        currentAssignedKeys.add(key);
        if (a.orderId.isNotEmpty) currentAssignedKeys.add(a.orderId);
        if (a.orderNumber.isNotEmpty) currentAssignedKeys.add(a.orderNumber);

        final alreadyAlerted = _alertedAssignedKeys.contains(key) ||
            (a.orderId.isNotEmpty &&
                _alertedAssignedKeys.contains(a.orderId)) ||
            (a.orderNumber.isNotEmpty &&
                _alertedAssignedKeys.contains(a.orderNumber));

        if (!alreadyAlerted) {
          _alertedAssignedKeys.add(key);
          if (a.orderId.isNotEmpty) _alertedAssignedKeys.add(a.orderId);
          if (a.orderNumber.isNotEmpty) _alertedAssignedKeys.add(a.orderNumber);
          newlyAssigned ??= a;
        }
      }
    }

    _alertedAssignedKeys.retainAll(currentAssignedKeys);

    if (currentAssignedKeys.isEmpty) {
      stopRingAndDismiss();
      return;
    }

    if (newlyAssigned != null) {
      _triggerAssignmentBanner(newlyAssigned);
    }
  }

  /// Called whenever notifications are loaded from `GET /api/v1/notifications`.
  void onNotificationsUpdated(
    List<NotificationModel> notifications, {
    required List<DeliveryAssignmentModel> currentAssignments,
    required VoidCallback onNewAssignmentDetected,
  }) {
    if (!_initialNotificationsSeeded) {
      _initialNotificationsSeeded = true;
      for (final n in notifications) {
        _alertedNotificationIds.add(n.id);
      }
      return;
    }

    for (final n in notifications) {
      if (_alertedNotificationIds.contains(n.id)) continue;
      _alertedNotificationIds.add(n.id);
      if (n.isRead) continue;

      onNewAssignmentDetected();

      final orderKey = (n.orderId ?? n.assignmentId ?? '').trim();
      if (orderKey.isNotEmpty && _alertedAssignedKeys.contains(orderKey)) {
        continue;
      }
      if (orderKey.isNotEmpty) _alertedAssignedKeys.add(orderKey);

      DeliveryAssignmentModel? matched;
      for (final a in currentAssignments) {
        if (a.id == n.assignmentId ||
            a.orderId == n.orderId ||
            a.orderNumber == n.orderId) {
          matched = a;
          break;
        }
      }

      if (matched != null) {
        _alertedAssignedKeys.add(_keyFor(matched));
        _triggerAssignmentBanner(matched);
      } else {
        final addr = (n.metadata['deliveryAddress'] ??
                n.metadata['address'] ??
                'Tap to view pickup & delivery details')
            .toString();
        final title =
            n.title.isNotEmpty ? n.title : 'New Delivery Order Assigned';
        _sendSystemPushNotification(
          id: orderKey.isNotEmpty ? orderKey : n.id,
          title: title,
          body: [if (n.body.isNotEmpty) n.body, addr].join('\n'),
          assignmentId: n.assignmentId ?? '',
          orderId: n.orderId ?? '',
        );
        _showBanner(
          orderTitle: title,
          customerInfo: n.body,
          addressInfo: addr,
          onTap: () {
            stopRingAndDismiss();
            if ((n.assignmentId ?? '').isNotEmpty ||
                (n.orderId ?? '').isNotEmpty) {
              _openOrderFromPushTap(
                assignmentId: n.assignmentId ?? '',
                orderId: n.orderId ?? '',
              );
            } else {
              onNewAssignmentDetected();
            }
          },
        );
      }
    }
  }

  void _triggerAssignmentBanner(DeliveryAssignmentModel a) {
    final customerLine = [
      if (a.effectiveCustomerName.isNotEmpty) a.effectiveCustomerName,
      if (a.effectiveCustomerPhone.isNotEmpty) a.effectiveCustomerPhone,
    ].join(' • ');

    final addressLine = a.deliveryAddress.fullAddress.isNotEmpty
        ? 'Deliver to: ${a.deliveryAddress.fullAddress}'
        : 'Pickup from Freshies Hub • Tap for route details';

    final title = 'New Order Assigned • ${a.displayOrderNumber}';
    final body = [
      if (customerLine.isNotEmpty) 'Customer: $customerLine',
      addressLine,
    ].join('\n');

    _sendSystemPushNotification(
      id: a.orderId.isNotEmpty ? a.orderId : a.id,
      title: title,
      body: body,
      assignmentId: a.id,
      orderId: a.orderId,
    );

    _showBanner(
      orderTitle: title,
      customerInfo:
          customerLine.isNotEmpty ? customerLine : 'New customer delivery order',
      addressInfo: addressLine,
      assignment: a,
      onTap: () {
        stopRingAndDismiss();
        final nav = appNavigatorKey.currentState;
        if (nav != null) {
          AppNavigator.pushUniqueWithState(
            nav,
            page: AssignmentDetailScreen(assignment: a),
            routeName: '/assignment/${a.id}',
          );
        }
      },
    );
  }

  Future<void> _playRapidoOrderRing() async {
    final now = DateTime.now();
    if (_lastRingStartedAt != null &&
        now.difference(_lastRingStartedAt!).inMilliseconds < 3000) {
      return;
    }
    _lastRingStartedAt = now;
    try {
      HapticFeedback.heavyImpact();
      await _ringPlayer.stop();
      await _ringPlayer.setReleaseMode(ReleaseMode.stop);
      await _ringPlayer.setVolume(1.0);
      await _ringPlayer.play(AssetSource(AppAssets.orderAssignedRingAsset));
    } catch (_) {}
  }

  void _showBanner({
    required String orderTitle,
    required String customerInfo,
    required String addressInfo,
    required VoidCallback onTap,
    DeliveryAssignmentModel? assignment,
  }) {
    _playRapidoOrderRing();

    final navCtx = appNavigatorKey.currentContext;
    if (navCtx == null || !navCtx.mounted) return;

    _bannerTimer?.cancel();
    final existingDlgCtx = _dialogContext;
    _dialogContext = null;
    if (existingDlgCtx != null && existingDlgCtx.mounted) {
      try {
        Navigator.of(existingDlgCtx, rootNavigator: true).pop();
      } catch (_) {}
    }

    final orderNumberLabel = (assignment != null &&
            assignment.displayOrderNumber.trim().isNotEmpty)
        ? assignment.displayOrderNumber.trim()
        : orderTitle;
    final customerName = (assignment != null &&
            assignment.effectiveCustomerName.trim().isNotEmpty)
        ? assignment.effectiveCustomerName.trim()
        : customerInfo.trim();
    final customerPhone = (assignment != null &&
            assignment.effectiveCustomerPhone.trim().isNotEmpty)
        ? assignment.effectiveCustomerPhone.trim()
        : '';
    final cleanAddress = addressInfo
        .replaceFirst(RegExp(r'^Deliver to:\s*', caseSensitive: false), '')
        .trim();
    final canAccept = assignment != null &&
        assignment.status == AssignmentStatus.assigned;

    showDialog<void>(
      context: navCtx,
      barrierDismissible: true,
      barrierColor: const Color(0x880F172A),
      useRootNavigator: true,
      builder: (ctx) {
        _dialogContext = ctx;
        return _IncomingOrderDialog(
          orderNumberLabel: orderNumberLabel,
          customerName: customerName,
          customerPhone: customerPhone,
          addressInfo: cleanAddress,
          canAccept: canAccept,
          duration: const Duration(seconds: 13),
          onClose: stopRingAndDismiss,
          onViewOrder: onTap,
          onAccept: canAccept
              ? () {
                  stopRingAndDismiss();
                  final blocCtx = appNavigatorKey.currentContext;
                  if (blocCtx != null && blocCtx.mounted) {
                    blocCtx.read<AssignmentBloc>().add(
                          UpdateAssignmentStatusEvent(
                            assignmentId: assignment.id,
                            status: AssignmentStatus.accepted,
                          ),
                        );
                  }
                }
              : null,
        );
      },
    ).whenComplete(() {
      _dialogContext = null;
      _bannerTimer?.cancel();
      _bannerTimer = null;
      try {
        _ringPlayer.stop();
      } catch (_) {}
    });

    _bannerTimer = Timer(const Duration(seconds: 13), stopRingAndDismiss);
  }
}

class _IncomingOrderDialog extends StatefulWidget {
  final String orderNumberLabel;
  final String customerName;
  final String customerPhone;
  final String addressInfo;
  final bool canAccept;
  final Duration duration;
  final VoidCallback onClose;
  final VoidCallback onViewOrder;
  final VoidCallback? onAccept;

  const _IncomingOrderDialog({
    required this.orderNumberLabel,
    required this.customerName,
    required this.customerPhone,
    required this.addressInfo,
    required this.canAccept,
    required this.duration,
    required this.onClose,
    required this.onViewOrder,
    this.onAccept,
  });

  @override
  State<_IncomingOrderDialog> createState() => _IncomingOrderDialogState();
}

class _IncomingOrderDialogState extends State<_IncomingOrderDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countdownController;

  @override
  void initState() {
    super.initState();
    _countdownController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();
  }

  @override
  void dispose() {
    _countdownController.dispose();
    super.dispose();
  }

  String get _customerInitial {
    final name = widget.customerName.trim();
    if (name.isEmpty) return '';
    return name[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      elevation: 16,
      shadowColor: const Color(0x400F172A),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Branded green gradient header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF15803D),
                    AppColors.primary,
                  ],
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                        width: 1.2,
                      ),
                    ),
                    child: const Icon(
                      Icons.delivery_dining_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'NEW DELIVERY ORDER',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            color: Color(0xFFD1FAE5),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.orderNumberLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.heading3.copyWith(
                            fontFamily: 'Manrope',
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedBuilder(
                    animation: _countdownController,
                    builder: (_, __) {
                      final secsLeft = (widget.duration.inSeconds *
                              (1.0 - _countdownController.value))
                          .ceil()
                          .clamp(0, widget.duration.inSeconds);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${secsLeft}s',
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onClose,
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(5),
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Body content
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Customer info row
                  if (widget.customerName.isNotEmpty ||
                      widget.customerPhone.isNotEmpty) ...[
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Color(0xFFECFDF5),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: _customerInitial.isNotEmpty
                              ? Text(
                                  _customerInitial,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Color(0xFF15803D),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  color: Color(0xFF15803D),
                                  size: 20,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (widget.customerName.isNotEmpty)
                                Text(
                                  widget.customerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Color(0xFF111827),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              if (widget.customerPhone.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.phone_rounded,
                                        size: 13,
                                        color: Color(0xFF6B7280),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          widget.customerPhone,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: 'Manrope',
                                            color: Color(0xFF6B7280),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(
                        height: 1,
                        color: Color(0xFFF1F5F9),
                      ),
                    ),
                  ],

                  // Pickup -> Drop route card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  margin: const EdgeInsets.only(top: 4),
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Container(
                                  width: 1.5,
                                  height: 24,
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PICKUP',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      color: Color(0xFF64748B),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Freshies Farms Hub',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      color: Color(0xFF111827),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 4),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEA580C),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'DROP LOCATION',
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      color: Color(0xFF64748B),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.addressInfo.isNotEmpty
                                        ? widget.addressInfo
                                        : 'Tap View Details for delivery address',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Manrope',
                                      color: Color(0xFF1F2937),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            onPressed: widget.onViewOrder,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF374151),
                              side: const BorderSide(
                                color: Color(0xFFE5E7EB),
                                width: 1.3,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'View Details',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (widget.canAccept && widget.onAccept != null) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton.icon(
                              onPressed: widget.onAccept,
                              icon: const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Accept Order',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Bottom live countdown bar
            AnimatedBuilder(
              animation: _countdownController,
              builder: (_, __) {
                return LinearProgressIndicator(
                  value: 1.0 - _countdownController.value,
                  minHeight: 3.5,
                  backgroundColor: const Color(0xFFE6EFE3),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.primary,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
