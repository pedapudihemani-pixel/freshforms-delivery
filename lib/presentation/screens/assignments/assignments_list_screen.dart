import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/assignments/assignment_event.dart';
import '../../../blocs/assignments/assignment_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_animations.dart';
import '../../../core/utils/page_transitions.dart';
import '../../../data/models/delivery_assignment_model.dart';
import '../../widgets/assignment_card.dart';
import '../../widgets/verify_otp_sheet.dart';
import 'assignment_detail_screen.dart';

class AssignmentsListScreen extends StatefulWidget {
  const AssignmentsListScreen({super.key});

  @override
  State<AssignmentsListScreen> createState() => _AssignmentsListScreenState();
}

class _AssignmentsListScreenState extends State<AssignmentsListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  AssignmentStatus? _selectedStatus;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    context.read<AssignmentBloc>().add(const LoadMyAssignmentsEvent());
    await Future.delayed(const Duration(milliseconds: 400));
  }

  int _countForStatus(AssignmentState s, AssignmentStatus? status) {
    if (status == null) return s.assignments.length;
    if (status == AssignmentStatus.rejected) {
      return s.assignments
          .where((a) =>
              a.status == AssignmentStatus.rejected ||
              a.status == AssignmentStatus.failed)
          .length;
    }
    return s.assignments.where((a) => a.status == status).length;
  }

  List<DeliveryAssignmentModel> _filtered(AssignmentState s) {
    final base = _selectedStatus == null
        ? s.assignments
        : (_selectedStatus == AssignmentStatus.rejected
            ? s.assignments
                .where((a) =>
                    a.status == AssignmentStatus.rejected ||
                    a.status == AssignmentStatus.failed)
                .toList()
            : s.assignments
                .where((a) => a.status == _selectedStatus)
                .toList());

    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return base;
    return base
        .where((a) =>
            a.displayOrderNumber.toLowerCase().contains(q) ||
            a.effectiveCustomerName.toLowerCase().contains(q) ||
            a.effectiveCustomerPhone.toLowerCase().contains(q) ||
            a.deliveryAddress.fullAddress.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    const statusTabs = <(AssignmentStatus?, String)>[
      (null, 'All Orders'),
      (AssignmentStatus.assigned, 'Assigned'),
      (AssignmentStatus.accepted, 'Accepted'),
      (AssignmentStatus.pickedUp, 'Picked Up'),
      (AssignmentStatus.outForDelivery, 'Out for Delivery'),
      (AssignmentStatus.delivered, 'Delivered'),
      (AssignmentStatus.rejected, 'Cancelled'),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Deliveries',
          style: AppTextStyles.heading2.copyWith(fontSize: 18),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
        ],
      ),
      body: BlocBuilder<AssignmentBloc, AssignmentState>(
        builder: (context, state) {
          final items = _filtered(state);
          return Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  children: [
                    SizedBox(
                      height: 42,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Search by Order #, Customer, or Address...',
                          prefixIcon: const Icon(Icons.search_rounded,
                              size: 19, color: AppColors.primary),
                          filled: true,
                          fillColor: const Color(0xFFF3F4F6),
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: statusTabs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final tab = statusTabs[i];
                          final count = _countForStatus(state, tab.$1);
                          return _statusTab(
                            status: tab.$1,
                            label: '${tab.$2} ($count)',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: (state.isLoading && !state.hasLoaded)
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      )
                    : items.isEmpty
                        ? Center(
                            child: Text(
                              'No Data Found',
                              style: AppTextStyles.heading3
                                  .copyWith(color: AppColors.textMuted),
                            ),
                          )
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: _refresh,
                            child: ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 14, 16, 100),
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                final bloc = context.read<AssignmentBloc>();
                                return StaggeredItem(
                                  index: index,
                                  child: AssignmentCard(
                                    assignment: item,
                                    isBusy: state.isActionInProgress &&
                                        state.activeAssignmentId == item.id,
                                    onTap: () => AppNavigator.pushUnique(
                                      context,
                                      page: AssignmentDetailScreen(
                                          assignment: item),
                                      routeName: '/assignment/${item.id}',
                                    ),
                                    onAccept: () => bloc.add(
                                      UpdateAssignmentStatusEvent(
                                        assignmentId: item.id,
                                        status: AssignmentStatus.accepted,
                                      ),
                                    ),
                                    onPickUp: () => bloc.add(
                                      UpdateAssignmentStatusEvent(
                                        assignmentId: item.id,
                                        status: AssignmentStatus.pickedUp,
                                      ),
                                    ),
                                    onStartDelivery: () => bloc.add(
                                      UpdateAssignmentStatusEvent(
                                        assignmentId: item.id,
                                        status: AssignmentStatus.outForDelivery,
                                      ),
                                    ),
                                    onVerifyOtp: () async {
                                      final ok = await showVerifyOtpSheet(
                                        context,
                                        assignmentId: item.id,
                                        orderId: item.orderId,
                                        orderNumber: item.displayOrderNumber,
                                        customerName:
                                            item.effectiveCustomerName,
                                      );
                                      if (ok == true && mounted) _refresh();
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _statusTab({
    required AssignmentStatus? status,
    required String label,
  }) {
    final sel = _selectedStatus == status;
    return GestureDetector(
      onTap: () => setState(() => _selectedStatus = status),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: sel ? AppColors.primary : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: sel ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: sel ? Colors.white : AppColors.textPrimary,
            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
