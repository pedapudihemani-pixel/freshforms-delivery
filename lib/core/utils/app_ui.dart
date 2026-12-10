import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

enum SnackType { success, error, info, warning }

class AppSnackBar {
  AppSnackBar._();

  static void show(
    BuildContext context, {
    required String message,
    SnackType type = SnackType.info,
  }) {
    final c = switch (type) {
      SnackType.success => (
        bg: const Color(0xFFECFDF5),
        fg: const Color(0xFF065F46),
        icon: Icons.check_circle_rounded,
      ),
      SnackType.error => (
        bg: const Color(0xFFFEF2F2),
        fg: const Color(0xFFDC2626),
        icon: Icons.error_rounded,
      ),
      SnackType.warning => (
        bg: const Color(0xFFFFFBEB),
        fg: const Color(0xFFD97706),
        icon: Icons.warning_rounded,
      ),
      SnackType.info => (
        bg: const Color(0xFFEFF6FF),
        fg: const Color(0xFF2563EB),
        icon: Icons.info_rounded,
      ),
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: c.bg,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: c.fg.withOpacity(0.25)),
            ),
            child: Row(
              children: [
                Icon(c.icon, color: c.fg, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      color: c.fg,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Manrope',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  static void success(BuildContext context, String msg) =>
      show(context, message: msg, type: SnackType.success);
  static void error(BuildContext context, String msg) =>
      show(context, message: msg, type: SnackType.error);
  static void info(BuildContext context, String msg) =>
      show(context, message: msg, type: SnackType.info);
  static void warning(BuildContext context, String msg) =>
      show(context, message: msg, type: SnackType.warning);
}

class AppDialog {
  AppDialog._();

  static Future<bool?> logout(BuildContext context) {
    HapticFeedback.mediumImpact();
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Soft pink header strip with circular red logout icon & title
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              color: const Color(0xFFFFF5F5),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFEE2E2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Log Out',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                ],
              ),
            ),

            // Body text & Stay / Log Out buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Are you sure you want to log out from Freshies Farms?',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF6B7280),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF4B5563),
                              side: const BorderSide(
                                color: Color(0xFFE5E7EB),
                                width: 1.2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Stay',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Log Out',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Future<String?> promptFailureReason(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<String> reasons,
    String confirmLabel = 'Submit',
  }) {
    HapticFeedback.mediumImpact();
    var selected = reasons.first;
    final customCtrl = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subtitle, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 10),
                ...reasons.map(
                  (r) => RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: r,
                    groupValue: selected,
                    title: Text(r, style: const TextStyle(fontSize: 13)),
                    onChanged: (v) {
                      if (v != null) setState(() => selected = v);
                    },
                  ),
                ),
                if (selected == 'Other reason')
                  TextField(
                    controller: customCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Describe reason...',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () {
                final txt = customCtrl.text.trim();
                Navigator.pop(
                  ctx,
                  selected == 'Other reason' && txt.isNotEmpty ? txt : selected,
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
  }
}
