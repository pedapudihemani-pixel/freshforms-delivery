import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/assignments/assignment_bloc.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_event.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../blocs/driver_profile/driver_profile_bloc.dart';
import '../../../blocs/driver_profile/driver_profile_event.dart';
import '../../../blocs/driver_profile/driver_profile_state.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/app_ui.dart';
import '../../../core/utils/page_transitions.dart';
import '../../widgets/driver_avatar_picker.dart';
import '../auth/change_password_screen.dart';
import '../auth/login_screen.dart';
import 'edit_driver_profile_screen.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    context.read<AuthBloc>().add(LoadProfileEvent());
    final authState = context.read<AuthBloc>().state;
    final id = authState is AuthenticatedState
        ? authState.user.effectiveDriverId
        : '';
    context.read<DriverProfileBloc>().add(LoadDriverProfileEvent(id));
  }

  Future<void> _pickAndUploadAvatar(String driverId) async {
    final picked = await DriverImagePickerHelper.showAndPick(context);
    if (picked == null || !mounted) return;
    if (picked.removed) {
      context
          .read<DriverProfileBloc>()
          .add(RemoveDriverProfileImageEvent(driverId));
      return;
    }
    context.read<DriverProfileBloc>().add(
          UploadDriverProfileImageEvent(
            base64Data: picked.base64Data,
            fileName: picked.fileName,
            driverId: driverId,
          ),
        );
  }

  Future<void> _pickAndUploadAddressProof(
    String driverId, {
    required bool isEdit,
  }) async {
    final picked = await DriverImagePickerHelper.showAndPick(context);
    if (picked == null || !mounted) return;
    if (picked.removed) {
      context
          .read<DriverProfileBloc>()
          .add(DeleteDriverAddressProofEvent(driverId));
      return;
    }
    if (picked.base64Data.isEmpty) return;
    context.read<DriverProfileBloc>().add(
          UploadDriverAddressProofEvent(
            base64Data: picked.base64Data,
            fileName: picked.fileName.isNotEmpty
                ? picked.fileName
                : 'aadhaar-kyc.jpg',
            isEdit: isEdit,
            driverId: driverId,
          ),
        );
  }

  Future<void> _confirmDeleteAddressProof(String driverId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text(
          'Delete Address Proof?',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to remove your uploaded KYC address proof document?',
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
      context
          .read<DriverProfileBloc>()
          .add(DeleteDriverAddressProofEvent(driverId));
    }
  }

  void _previewDocumentImage(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: const Color(0xFFF8FAFC),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Address Proof Document',
                    style: AppTextStyles.heading3.copyWith(fontSize: 15),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: InteractiveViewer(
                child: _buildProofImageWidget(trimmed, height: 320),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProofImageWidget(String raw, {double height = 140}) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx >= 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            width: double.infinity,
            height: height,
            fit: BoxFit.cover,
          );
        } catch (_) {}
      }
    }
    final resolved = ApiClient.instance.resolveMediaUrl(trimmed);
    return Image.network(
      resolved,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        height: height,
        color: const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        child: const Icon(
          Icons.badge_outlined,
          size: 38,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Future<void> _logout() async {
    if (await AppDialog.logout(context) == true && mounted) {
      context.read<AuthBloc>().add(LogoutEvent());
      Navigator.pushAndRemoveUntil(
        context,
        FadeScalePageRoute(page: const LoginScreen(), routeName: '/login'),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          'Profile',
          style: AppTextStyles.heading2.copyWith(fontSize: 18),
        ),
      ),
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) =>
            BlocBuilder<DriverProfileBloc, DriverProfileState>(
          builder: (context, driverState) {
            final user =
                authState is AuthenticatedState ? authState.user : null;
            final driver = driverState.profile;
            final driverId = driver?.id.isNotEmpty == true
                ? driver!.id
                : (user?.effectiveDriverId ?? '');
            final name = driver?.fullName.isNotEmpty == true
                ? driver!.fullName
                : (user?.name ?? '');
            final phone = driver?.phone.isNotEmpty == true
                ? driver!.phone
                : (user?.phone ?? '');
            final email = driver?.email.isNotEmpty == true
                ? driver!.email
                : (user?.email ?? '');
            final profileImage = driver?.profileImage ?? '';
            final addressProof = driver?.addressProof ?? '';
            final vehicleType = driver?.vehicleType ?? '';
            final vehicleNumber = driver?.vehicleNumber ?? '';
            final status = driver?.status.isNotEmpty == true
                ? driver!.status
                : (user?.status ?? '');
            final completedCount = context
                .watch<AssignmentBloc>()
                .state
                .completedAssignments
                .length;
            final deliveredTotal =
                (driver?.totalDeliveredOrders ?? 0) > completedCount
                    ? driver!.totalDeliveredOrders
                    : completedCount;

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async => _refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0C831F), Color(0xFF085E16)],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        DriverCircleAvatar(
                          imageUrl: profileImage,
                          size: 66,
                          showCameraBadge: true,
                          isUploading: driverState.isUploadingImage,
                          onTap: () => _pickAndUploadAvatar(driverId),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (name.isNotEmpty)
                                Text(
                                  name,
                                  style: AppTextStyles.heading2.copyWith(
                                    fontSize: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              if (phone.isNotEmpty)
                                Text(
                                  phone,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: Colors.white.withOpacity(0.9),
                                  ),
                                ),
                              if (email.isNotEmpty)
                                Text(
                                  email,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: Colors.white.withOpacity(0.8),
                                  ),
                                ),
                              if (status.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    status,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => AppNavigator.pushUnique(
                            context,
                            page: const EditDriverProfileScreen(),
                            routeName: '/edit-profile',
                          ),
                          icon: const Icon(
                            Icons.edit_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _metric(
                            'Vehicle',
                            vehicleType,
                            Icons.electric_moped_rounded,
                          ),
                        ),
                        Expanded(
                          child: _metric(
                            'Plate',
                            vehicleNumber,
                            Icons.pin_rounded,
                          ),
                        ),
                        Expanded(
                          child: _metric(
                            'Delivered',
                            '$deliveredTotal',
                            Icons.check_circle_outline_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // KYC / Address Proof (Aadhaar / Driving License) Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.badge_outlined,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Address Proof (KYC)',
                                    style: AppTextStyles.heading3.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Aadhaar Card / Driving License',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (addressProof.trim().isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.verified_rounded,
                                      size: 13,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'UPLOADED',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (addressProof.trim().isNotEmpty) ...[
                          GestureDetector(
                            onTap: () => _previewDocumentImage(addressProof),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Stack(
                                children: [
                                  _buildProofImageWidget(
                                    addressProof,
                                    height: 135,
                                  ),
                                  if (driverState.isUploadingAddressProof)
                                    Positioned.fill(
                                      child: Container(
                                        color: Colors.black38,
                                        alignment: Alignment.center,
                                        child: const CircularProgressIndicator(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (addressProof.trim().isNotEmpty)
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 40,
                                  child: OutlinedButton.icon(
                                    onPressed: driverState.isUploadingAddressProof
                                        ? null
                                        : () => _pickAndUploadAddressProof(
                                              driverId,
                                              isEdit: true,
                                            ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                          color: AppColors.primary),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    icon: const Icon(Icons.edit_outlined,
                                        size: 16),
                                    label: Text(
                                      driverState.isUploadingAddressProof
                                          ? 'Updating...'
                                          : 'Edit Proof',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 40,
                                  child: OutlinedButton.icon(
                                    onPressed: driverState.isUploadingAddressProof
                                        ? null
                                        : () =>
                                            _confirmDeleteAddressProof(driverId),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                      side: const BorderSide(
                                          color: AppColors.error),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Delete'),
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: OutlinedButton.icon(
                              onPressed: driverState.isUploadingAddressProof
                                  ? null
                                  : () => _pickAndUploadAddressProof(
                                        driverId,
                                        isEdit: false,
                                      ),
                              style: OutlinedButton.styleFrom(
                                side:
                                    const BorderSide(color: AppColors.primary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              icon: const Icon(
                                Icons.cloud_upload_outlined,
                                size: 17,
                              ),
                              label: Text(
                                driverState.isUploadingAddressProof
                                    ? 'Uploading Document...'
                                    : 'Upload Address Proof',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.manage_accounts_outlined,
                            color: AppColors.primary,
                          ),
                          title: const Text('Edit Profile'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => AppNavigator.pushUnique(
                            context,
                            page: const EditDriverProfileScreen(),
                            routeName: '/edit-profile',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: const Icon(
                            Icons.lock_outline_rounded,
                            color: AppColors.primary,
                          ),
                          title: const Text('Change Password'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => AppNavigator.pushUnique(
                            context,
                            page: const ChangePasswordScreen(),
                            routeName: '/change-password',
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: AppColors.error,
                          ),
                          title: const Text(
                            'Log Out',
                            style: TextStyle(color: AppColors.error),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _logout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _metric(String label, String val, IconData icon) => Column(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(height: 6),
          if (val.isNotEmpty)
            Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              fontSize: 10.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
      );
}
