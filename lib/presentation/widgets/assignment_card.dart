import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/app_animations.dart';
import '../../data/models/delivery_assignment_model.dart';

class AssignmentCard extends StatelessWidget {
  final DeliveryAssignmentModel assignment;
  final VoidCallback onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onPickUp;
  final VoidCallback? onStartDelivery;
  final VoidCallback? onVerifyOtp;
  final bool isBusy;

  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.onTap,
    this.onAccept,
    this.onPickUp,
    this.onStartDelivery,
    this.onVerifyOtp,
    this.isBusy = false,
  });

  static ({Color bg, Color fg, IconData icon}) statusStyle(AssignmentStatus s) =>
      switch (s) {
        AssignmentStatus.assigned => (
          bg: AppColors.accentYellowLight,
          fg: const Color(0xFFB78103),
          icon: Icons.assignment_ind_rounded,
        ),
        AssignmentStatus.accepted => (
          bg: const Color(0xFFEFF6FF),
          fg: AppColors.accentBlue,
          icon: Icons.thumb_up_alt_rounded,
        ),
        AssignmentStatus.pickedUp => (
          bg: const Color(0xFFF5F3FF),
          fg: const Color(0xFF7C3AED),
          icon: Icons.inventory_2_rounded,
        ),
        AssignmentStatus.outForDelivery => (
          bg: AppColors.primaryLight,
          fg: AppColors.primaryDark,
          icon: Icons.delivery_dining_rounded,
        ),
        AssignmentStatus.delivered => (
          bg: AppColors.primaryLight,
          fg: AppColors.primaryDark,
          icon: Icons.check_circle_rounded,
        ),
        AssignmentStatus.rejected || AssignmentStatus.failed => (
          bg: const Color(0xFFFFEBEE),
          fg: AppColors.error,
          icon: Icons.cancel_rounded,
        ),
      };

  Future<void> _call(String phone) async {
    if (phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final style = statusStyle(assignment.status);
    final phone = assignment.effectiveCustomerPhone;
    final customerName = assignment.effectiveCustomerName;

    return PressableScale(
      pressScale: 0.99,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Number, Date & Status Row
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(style.icon, color: style.fg, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        assignment.displayOrderNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.heading3.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (assignment.assignedAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('dd MMM yyyy • hh:mm a')
                              .format(assignment.assignedAt!),
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: style.fg.withOpacity(0.25)),
                  ),
                  child: Text(
                    assignment.status.displayLabel.toUpperCase(),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: style.fg,
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),

            // Customer Details Row (unified inside the same card)
            if (customerName.isNotEmpty || phone.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 11),
                child: Divider(height: 1, color: Color(0xFFF1F5F9)),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (customerName.isNotEmpty)
                          Text(
                            customerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        if (phone.isNotEmpty)
                          Text(
                            phone,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (phone.isNotEmpty)
                    InkWell(
                      onTap: () => _call(phone),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.call_rounded,
                              size: 14,
                              color: AppColors.primaryDark,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Call',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],

            // Single Primary Action Button (no Cancel button on card)
            if (assignment.status.isActive) ...[
              const SizedBox(height: 12),
              _buildPrimaryAction(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryAction() {
    if (isBusy) {
      return const Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }

    final (String label, VoidCallback? action) = switch (assignment.status) {
      AssignmentStatus.assigned => ('Accept Order', onAccept ?? onTap),
      AssignmentStatus.accepted => ('Confirm Pickup', onPickUp ?? onTap),
      AssignmentStatus.pickedUp =>
        ('Out for Delivery', onStartDelivery ?? onTap),
      AssignmentStatus.outForDelivery =>
        ('Verify OTP', onVerifyOtp ?? onTap),
      _ => ('', null),
    };

    if (label.isEmpty) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.centerRight,
      child: SizedBox(
        height: 30,
        child: ElevatedButton(
          onPressed: action,
          style: ElevatedButton.styleFrom(
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: AppTextStyles.bodySmall.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
        ),
      ),
    );
  }
}
