import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/assignments/assignment_event.dart';
import '../../../blocs/notification/notification_bloc.dart';
import '../../../blocs/notification/notification_event.dart';
import '../../../blocs/notification/notification_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_animations.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../data/models/delivery_assignment_model.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/repositories/delivery_assignment_repository.dart';
import '../assignments/assignment_detail_screen.dart';
import '../chat/order_chat_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<NotificationBloc>().add(LoadNotificationsEvent());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 300) {
      context.read<NotificationBloc>().add(LoadMoreNotificationsEvent());
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<NotificationBloc>();
    bloc.add(LoadNotificationsEvent());
    context
        .read<AssignmentBloc>()
        .add(const LoadMyAssignmentsEvent(silent: true));
    await bloc.stream.firstWhere((s) => !s.isLoading);
  }

  Future<void> _onTap(NotificationModel n) async {
    context.read<NotificationBloc>().add(MarkNotificationReadEvent(n.id));

    final isChatNotif = n.type.toUpperCase() == 'ORDER_CHAT_MESSAGE' ||
        (n.metadata['screen'] ?? '').toString().toUpperCase() == 'CHAT_SCREEN' ||
        (n.metadata['route'] ?? '').toString() == '/order-chat';
    if (isChatNotif) {
      final chatOrderId =
          (n.orderId ?? n.metadata['orderId'] ?? '').toString().trim();
      if (chatOrderId.isNotEmpty && mounted) {
        final orderNum = (n.metadata['orderNumber'] ?? '').toString().trim();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OrderChatScreen(
              orderId: chatOrderId,
              orderNumber: orderNum,
            ),
          ),
        );
        return;
      }
    }

    final targetId = n.assignmentId ?? n.orderId;
    if (targetId == null || targetId.isEmpty) return;

    final assignBloc = context.read<AssignmentBloc>();
    DeliveryAssignmentModel? match = assignBloc.state.byId(targetId);

    if (match == null && n.orderId != null) {
      for (final a in assignBloc.state.assignments) {
        if (a.orderId == n.orderId || a.orderNumber == n.orderId) {
          match = a;
          break;
        }
      }
    }

    if (match == null) {
      try {
        final repo = DeliveryAssignmentRepository();
        if (n.assignmentId != null && n.assignmentId!.isNotEmpty) {
          match = await repo.getAssignmentById(n.assignmentId!);
        } else {
          final res = await repo.getMyAssignments(limit: 50);
          for (final a in res.items) {
            if (a.id == targetId ||
                a.orderId == targetId ||
                a.orderNumber == targetId) {
              match = a;
              break;
            }
          }
        }
      } catch (_) {}
    }

    if (match != null && mounted) {
      AppNavigator.pushUnique(
        context,
        page: AssignmentDetailScreen(assignment: match),
        routeName: '/assignment/${match.id}',
      );
    }
  }

  List<Object> _buildRows(List<NotificationModel> items) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    String sectionOf(DateTime d) {
      final day = DateTime(d.year, d.month, d.day);
      if (!day.isBefore(today)) return 'Today';
      if (!day.isBefore(yesterday)) return 'Yesterday';
      return 'Earlier';
    }

    final rows = <Object>[];
    String? current;
    for (final n in items) {
      final section = sectionOf(n.createdAt);
      if (section != current) {
        rows.add(section);
        current = section;
      }
      rows.add(n);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                onPressed: () => AppNavigator.safePop(context),
              )
            : null,
        title: Text(
          'Notifications',
          style: AppTextStyles.heading2.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          BlocBuilder<NotificationBloc, NotificationState>(
            buildWhen: (p, c) =>
                p.unreadCount != c.unreadCount ||
                p.notifications.length != c.notifications.length,
            builder: (context, state) {
              if (state.notifications.isEmpty) return const SizedBox.shrink();
              return TextButton(
                onPressed: state.unreadCount == 0
                    ? null
                    : () {
                        context
                            .read<NotificationBloc>()
                            .add(MarkAllNotificationsReadEvent());
                        AppSnackBar.success(
                            context, 'All notifications marked as read');
                      },
                child: Text(
                  'Mark all read',
                  style: AppTextStyles.button.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: BlocBuilder<NotificationBloc, NotificationState>(
        builder: (context, state) {
          if (!state.hasLoaded ||
              (state.isLoading && state.notifications.isEmpty)) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (state.notifications.isEmpty) {
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 120),
                children: [
                  Center(
                    child: Text(
                      'No Data Found',
                      style: AppTextStyles.heading3.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final rows = _buildRows(state.notifications);
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: rows.length + (state.isLoadingMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= rows.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  );
                }
                final row = rows[index];
                if (row is String) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(2, 14, 2, 10),
                    child: Text(
                      row.toUpperCase(),
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        letterSpacing: 0.7,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  );
                }
                final n = row as NotificationModel;
                return StaggeredItem(
                  index: index,
                  child: Dismissible(
                    key: ValueKey('notif_${n.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: Colors.white),
                    ),
                    onDismissed: (_) => context
                        .read<NotificationBloc>()
                        .add(DeleteNotificationEvent(n.id)),
                    child: _NotificationTile(
                      notification: n,
                      onTap: () => _onTap(n),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  static String _timeAgo(DateTime t) {
    final diff = DateTime.now().difference(t);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('dd MMM').format(t);
  }

  /// Resolves the status icon & soft background color based on notification status/type.
  static ({IconData icon, Color bg, Color fg}) _statusVisual(
      NotificationModel n) {
    final combined = [
      n.type,
      (n.metadata['status'] ?? '').toString(),
      n.title,
      n.body,
    ].join(' ').toLowerCase();

    if (combined.contains('out for delivery') ||
        combined.contains('out_for_delivery') ||
        combined.contains('on the way')) {
      return (
        icon: Icons.electric_moped_rounded,
        bg: const Color(0xFFE0E7FF),
        fg: const Color(0xFF4F46E5),
      );
    }
    if (combined.contains('delivered')) {
      return (
        icon: Icons.check_circle_rounded,
        bg: const Color(0xFFD1FAE5),
        fg: const Color(0xFF059669),
      );
    }
    if (combined.contains('cancel') ||
        combined.contains('reject') ||
        combined.contains('fail')) {
      return (
        icon: Icons.cancel_rounded,
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFDC2626),
      );
    }
    if (combined.contains('picked') ||
        combined.contains('accepted') ||
        combined.contains('placed')) {
      return (
        icon: Icons.shopping_bag_rounded,
        bg: const Color(0xFFDCFCE7),
        fg: const Color(0xFF15803D),
      );
    }
    if (combined.contains('assign')) {
      return (
        icon: Icons.sports_motorsports_rounded,
        bg: const Color(0xFFE0F2F1),
        fg: const Color(0xFF00796B),
      );
    }
    return (
      icon: Icons.sports_motorsports_rounded,
      bg: const Color(0xFFE0F2F1),
      fg: const Color(0xFF00796B),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final unread = !n.isRead;
    final visual = _statusVisual(n);
    final orderLabel =
        (n.metadata['orderNumber'] ?? n.metadata['orderId'] ?? '').toString();

    String description = NotificationModel.stripTotalAmount(n.body.trim());
    if (description.isEmpty && orderLabel.isNotEmpty) {
      description = 'Freshies order #$orderLabel';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: unread ? const Color(0xFFF3FAF5) : Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: unread
                  ? const Color(0xFFB7E4C7)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status-Based Icon Box (No Logo)
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.bg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(
                  visual.icon,
                  color: visual.fg,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight:
                                  unread ? FontWeight.w800 : FontWeight.w600,
                              fontSize: 14.5,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                          height: 1.38,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _timeAgo(n.createdAt),
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 12,
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View order',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
