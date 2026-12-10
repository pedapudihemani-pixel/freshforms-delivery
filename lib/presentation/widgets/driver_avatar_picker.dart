import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_assets.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

enum _PhotoAction { camera, gallery, remove }

class DriverImagePickerResult {
  final String base64Data;
  final String fileName;
  final bool removed;

  const DriverImagePickerResult({
    this.base64Data = '',
    this.fileName = 'driver-photo.jpg',
    this.removed = false,
  });
}

class DriverImagePickerHelper {
  DriverImagePickerHelper._();

  static const MethodChannel _nativeChannel =
      MethodChannel('com.freshfarms.delivery/push_notifications');
  static final ImagePicker _picker = ImagePicker();

  /// Shows the "Change Profile Photo" bottom sheet with:
  /// 1. Take Photo (Camera)
  /// 2. Choose from Gallery
  /// 3. Remove Photo
  static Future<DriverImagePickerResult?> showAndPick(
    BuildContext context,
  ) async {
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Change Profile Photo',
                          style: AppTextStyles.heading2.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose Camera to take a new picture or Gallery to pick from device',
                          style: AppTextStyles.bodySmall.copyWith(
                            fontSize: 13,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => Navigator.pop(ctx),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Take Photo (Camera)
              _OptionTileCard(
                icon: Icons.camera_alt_rounded,
                iconBg: const Color(0xFFE8F5E9),
                iconColor: const Color(0xFF0C831F),
                title: 'Take Photo (Camera)',
                subtitle: 'Open device camera to capture new photo',
                onTap: () => Navigator.pop(ctx, _PhotoAction.camera),
              ),
              const SizedBox(height: 10),

              // 2. Choose from Gallery
              _OptionTileCard(
                icon: Icons.photo_library_rounded,
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF2563EB),
                title: 'Choose from Gallery',
                subtitle: 'Pick existing photo from device storage',
                onTap: () => Navigator.pop(ctx, _PhotoAction.gallery),
              ),
              const SizedBox(height: 10),

              // 3. Remove Photo
              _OptionTileCard(
                icon: Icons.delete_outline_rounded,
                iconBg: const Color(0xFFFEF2F2),
                iconColor: const Color(0xFFDC2626),
                title: 'Remove Photo',
                subtitle: 'Reset to default profile picture',
                onTap: () => Navigator.pop(ctx, _PhotoAction.remove),
              ),
            ],
          ),
        ),
      ),
    );

    if (action == null) return null;
    if (action == _PhotoAction.remove) {
      return const DriverImagePickerResult(removed: true);
    }

    // Small delay after bottom sheet dismiss so Android activity transitions smoothly
    await Future.delayed(const Duration(milliseconds: 140));
    return pickFromSource(
      action == _PhotoAction.camera ? ImageSource.camera : ImageSource.gallery,
      // ignore: use_build_context_synchronously
      context: context.mounted ? context : null,
    );
  }

  static Future<DriverImagePickerResult?> pickFromSource(
    ImageSource source, {
    BuildContext? context,
  }) async {
    // 1. Try Flutter image_picker first
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 82,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final b64 = base64Encode(bytes);
      final name =
          file.name.trim().isNotEmpty ? file.name.trim() : 'driver-photo.jpg';
      final ext = name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      return DriverImagePickerResult(
        base64Data: 'data:image/$ext;base64,$b64',
        fileName: name,
      );
    } catch (_) {
      // 2. Fallback to native MethodChannel picker on Android
      if (!kIsWeb) {
        try {
          final res = await _nativeChannel.invokeMethod('pickImage', {
            'source': source == ImageSource.camera ? 'camera' : 'gallery',
          });
          if (res is Map) {
            final b64 = (res['base64Data'] ?? '').toString();
            final name = (res['fileName'] ?? 'driver-photo.jpg').toString();
            if (b64.isNotEmpty) {
              return DriverImagePickerResult(
                base64Data: b64,
                fileName: name,
              );
            }
          }
          return null;
        } catch (_) {}
      }
      return null;
    }
  }
}

class _OptionTileCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _OptionTileCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 12.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF94A3B8),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circle Avatar widget that renders a driver's `profileImage` (supports
/// `data:image/...;base64,...` data URIs, `http://.../uploads/...` URLs with
/// automatic host resolution, and default Freshies Farms logo fallback) with a camera badge.
class DriverCircleAvatar extends StatelessWidget {
  final String imageUrl;
  final double size;
  final bool isUploading;
  final bool showCameraBadge;
  final Color borderColor;
  final double borderWidth;
  final VoidCallback? onTap;

  const DriverCircleAvatar({
    super.key,
    required this.imageUrl,
    this.size = 64,
    this.isUploading = false,
    this.showCameraBadge = false,
    this.borderColor = Colors.white,
    this.borderWidth = 2.5,
    this.onTap,
  });

  Uint8List? _decodeDataUri(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('data:image/')) return null;
    final commaIdx = trimmed.indexOf(',');
    if (commaIdx < 0 || commaIdx + 1 >= trimmed.length) return null;
    try {
      return base64Decode(trimmed.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  Widget _buildFallback() {
    return Image.asset(
      AppAssets.logo,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Icon(
        Icons.person_rounded,
        size: size * 0.54,
        color: AppColors.primary,
      ),
    );
  }

  Widget _buildImageContent() {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return _buildFallback();

    final memBytes = _decodeDataUri(trimmed);
    if (memBytes != null) {
      return Image.memory(
        memBytes,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }

    final resolvedUrl = ApiClient.instance.resolveMediaUrl(trimmed);
    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => _buildFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgeSize = (size * 0.34).clamp(24.0, 32.0);

    return GestureDetector(
      onTap: isUploading ? null : onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: borderWidth),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipOval(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildImageContent(),
                  if (isUploading)
                    Container(
                      color: Colors.black.withOpacity(0.42),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: size * 0.36,
                        height: size * 0.36,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (showCameraBadge)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.16),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: badgeSize * 0.54,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
