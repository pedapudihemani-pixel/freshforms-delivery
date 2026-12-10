import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_event.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../blocs/driver_profile/driver_profile_bloc.dart';
import '../../../blocs/driver_profile/driver_profile_event.dart';
import '../../../blocs/driver_profile/driver_profile_state.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/page_transitions.dart';
import '../../widgets/driver_avatar_picker.dart';

class EditDriverProfileScreen extends StatefulWidget {
  const EditDriverProfileScreen({super.key});

  @override
  State<EditDriverProfileScreen> createState() =>
      _EditDriverProfileScreenState();
}

class _EditDriverProfileScreenState extends State<EditDriverProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _vehicleTypeCtrl;
  late final TextEditingController _vehicleNoCtrl;
  String? _pickedBase64Image;
  String? _pickedAddressProofBase64;
  bool _photoRemoved = false;
  bool _addressProofRemoved = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthBloc>().state;
    final user = auth is AuthenticatedState ? auth.user : null;
    final d = context.read<DriverProfileBloc>().state.profile;

    _firstCtrl = TextEditingController(
      text: d?.firstName.isNotEmpty == true
          ? d!.firstName
          : (user?.firstName ?? ''),
    )..addListener(() => setState(() {}));
    _lastCtrl = TextEditingController(
      text:
          d?.lastName.isNotEmpty == true ? d!.lastName : (user?.lastName ?? ''),
    )..addListener(() => setState(() {}));
    _phoneCtrl = TextEditingController(
      text: d?.phone.isNotEmpty == true ? d!.phone : (user?.phone ?? ''),
    );
    _emailCtrl = TextEditingController(
      text: d?.email.isNotEmpty == true ? d!.email : (user?.email ?? ''),
    )..addListener(() => setState(() {}));
    _vehicleTypeCtrl = TextEditingController(text: d?.vehicleType ?? '');
    _vehicleNoCtrl = TextEditingController(text: d?.vehicleNumber ?? '');
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _vehicleTypeCtrl.dispose();
    _vehicleNoCtrl.dispose();
    super.dispose();
  }

  String _resolveDriverId() {
    final auth = context.read<AuthBloc>().state;
    final d = context.read<DriverProfileBloc>().state.profile;
    if (d != null && d.id.isNotEmpty) return d.id;
    return auth is AuthenticatedState ? auth.user.effectiveDriverId : '';
  }

  Future<void> _pickAndUploadPhoto() async {
    final picked = await DriverImagePickerHelper.showAndPick(context);
    if (picked == null || !mounted) return;
    if (picked.removed) {
      setState(() {
        _pickedBase64Image = null;
        _photoRemoved = true;
      });
      context
          .read<DriverProfileBloc>()
          .add(RemoveDriverProfileImageEvent(_resolveDriverId()));
      return;
    }
    setState(() {
      _pickedBase64Image = picked.base64Data;
      _photoRemoved = false;
    });
    context.read<DriverProfileBloc>().add(
          UploadDriverProfileImageEvent(
            base64Data: picked.base64Data,
            fileName: picked.fileName,
            driverId: _resolveDriverId(),
          ),
        );
  }

  Future<void> _pickAndUploadAddressProof({required bool isEdit}) async {
    final picked = await DriverImagePickerHelper.showAndPick(context);
    if (picked == null || !mounted) return;
    if (picked.removed) {
      setState(() {
        _pickedAddressProofBase64 = null;
        _addressProofRemoved = true;
      });
      context
          .read<DriverProfileBloc>()
          .add(DeleteDriverAddressProofEvent(_resolveDriverId()));
      return;
    }
    if (picked.base64Data.isEmpty) return;
    setState(() {
      _pickedAddressProofBase64 = picked.base64Data;
      _addressProofRemoved = false;
    });
    context.read<DriverProfileBloc>().add(
          UploadDriverAddressProofEvent(
            base64Data: picked.base64Data,
            fileName: picked.fileName.isNotEmpty
                ? picked.fileName
                : 'aadhaar-kyc.jpg',
            isEdit: isEdit,
            driverId: _resolveDriverId(),
          ),
        );
  }

  Future<void> _confirmDeleteAddressProof() async {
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
      setState(() {
        _pickedAddressProofBase64 = null;
        _addressProofRemoved = true;
      });
      context
          .read<DriverProfileBloc>()
          .add(DeleteDriverAddressProofEvent(_resolveDriverId()));
    }
  }

  Widget _buildAddressProofPreview(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('data:image/')) {
      final commaIdx = trimmed.indexOf(',');
      if (commaIdx >= 0 && commaIdx + 1 < trimmed.length) {
        try {
          final bytes = base64Decode(trimmed.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            width: double.infinity,
            height: 130,
            fit: BoxFit.cover,
          );
        } catch (_) {}
      }
    }
    final resolved = ApiClient.instance.resolveMediaUrl(trimmed);
    return Image.network(
      resolved,
      width: double.infinity,
      height: 130,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        height: 130,
        color: const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        child: const Icon(
          Icons.badge_outlined,
          size: 36,
          color: AppColors.primary,
        ),
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final id = _resolveDriverId();

    FocusScope.of(context).unfocus();
    context.read<DriverProfileBloc>().add(
          UpdateDriverProfileEvent(
            driverId: id,
            firstName: _firstCtrl.text.trim(),
            lastName: _lastCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            vehicleType: _vehicleTypeCtrl.text.trim(),
            vehicleNumber: _vehicleNoCtrl.text.trim(),
            profileImage: _pickedBase64Image,
            addressProof: _pickedAddressProofBase64,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<DriverProfileBloc, DriverProfileState>(
      listenWhen: (p, c) => p.isSaving && !c.isSaving,
      listener: (context, state) {
        if (state.successMessage != null && state.profile != null) {
          context.read<AuthBloc>().add(
                SyncUserFromDriverProfileEvent(
                  firstName: state.profile!.firstName,
                  lastName: state.profile!.lastName,
                  email: state.profile!.email,
                  phone: state.profile!.phone,
                  deliveryPersonnelId: state.profile!.id,
                ),
              );
          AppNavigator.safePop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => AppNavigator.safePop(context),
          ),
          title: Text(
            'Edit Profile',
            style: AppTextStyles.heading2.copyWith(fontSize: 18),
          ),
        ),
        body: BlocBuilder<DriverProfileBloc, DriverProfileState>(
          builder: (context, state) {
            final currentAvatar = _photoRemoved
                ? ''
                : ((_pickedBase64Image != null &&
                        _pickedBase64Image!.isNotEmpty)
                    ? _pickedBase64Image!
                    : (state.profile?.profileImage ?? ''));

            final currentAddressProof = _addressProofRemoved
                ? ''
                : ((_pickedAddressProofBase64 != null &&
                        _pickedAddressProofBase64!.isNotEmpty)
                    ? _pickedAddressProofBase64!
                    : (state.profile?.addressProof ?? ''));

            final displayName = [
              _firstCtrl.text.trim(),
              _lastCtrl.text.trim(),
            ].where((s) => s.isNotEmpty).join(' ');
            final displayEmail = _emailCtrl.text.trim();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // 1. Circle Avatar & Image Picker Header Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          DriverCircleAvatar(
                            imageUrl: currentAvatar,
                            size: 96,
                            showCameraBadge: true,
                            isUploading: state.isUploadingImage,
                            borderColor: AppColors.primary,
                            borderWidth: 2.5,
                            onTap: _pickAndUploadPhoto,
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: state.isUploadingImage
                                ? null
                                : _pickAndUploadPhoto,
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.edit_rounded,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    state.isUploadingImage
                                        ? 'Uploading...'
                                        : 'Change Photo',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (displayName.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.heading2.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                          if (displayEmail.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              displayEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 13,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 2. Profile Fields Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _field(
                            'First Name',
                            _firstCtrl,
                            Icons.person_outline_rounded,
                            required: true,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Last Name',
                            _lastCtrl,
                            Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Phone Number',
                            _phoneCtrl,
                            Icons.phone_outlined,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Email Address',
                            _emailCtrl,
                            Icons.email_outlined,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Vehicle Type',
                            _vehicleTypeCtrl,
                            Icons.electric_moped_rounded,
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Vehicle Plate Number',
                            _vehicleNoCtrl,
                            Icons.pin_outlined,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 3. Address Proof (KYC / Aadhaar / Driving License) Card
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
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(
                                  Icons.badge_outlined,
                                  color: AppColors.primary,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Address Proof (KYC Document)',
                                      style: AppTextStyles.heading3.copyWith(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'Aadhaar Card or Driving License photo',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (currentAddressProof.trim().isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Stack(
                                children: [
                                  _buildAddressProofPreview(currentAddressProof),
                                  if (state.isUploadingAddressProof)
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
                            const SizedBox(height: 10),
                          ],
                          if (currentAddressProof.trim().isNotEmpty)
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 40,
                                    child: OutlinedButton.icon(
                                      onPressed: state.isUploadingAddressProof
                                          ? null
                                          : () => _pickAndUploadAddressProof(
                                                isEdit: true,
                                              ),
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                            color: AppColors.primary),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                      ),
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 16),
                                      label: Text(
                                        state.isUploadingAddressProof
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
                                      onPressed: state.isUploadingAddressProof
                                          ? null
                                          : _confirmDeleteAddressProof,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                        side: const BorderSide(
                                            color: AppColors.error),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(4),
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
                                onPressed: state.isUploadingAddressProof
                                    ? null
                                    : () => _pickAndUploadAddressProof(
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
                                  state.isUploadingAddressProof
                                      ? 'Uploading Address Proof...'
                                      : 'Upload Address Proof',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: (state.isSaving ||
                                state.isUploadingImage ||
                                state.isUploadingAddressProof)
                            ? null
                            : _save,
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: Text(
                          state.isSaving ? 'Saving...' : 'Save Changes',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl,
    IconData icon, {
    bool required = false,
  }) =>
      TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 19, color: AppColors.primary),
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
            : null,
      );
}
