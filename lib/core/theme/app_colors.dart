import 'package:flutter/material.dart';

class AppColors {
  // Brand Colors matching Freshies Farms Organic Green
  static const Color primary = Color(0xFF0C831F); // Fresh Grocery Green
  static const Color primaryDark = Color(0xFF075E15);
  static const Color primaryLight = Color(0xFFE8F7ED);
  static const Color primaryGradientStart = Color(0xFF0C831F);
  static const Color primaryGradientEnd = Color(0xFF10A82A);

  // Accent Colors
  static const Color accentYellow = Color(0xFFFFC727);
  static const Color accentYellowLight = Color(0xFFFFF8E5);
  static const Color accentOrange = Color(0xFFFF6D00);
  static const Color accentBlue = Color(0xFF1A73E8);
  static const Color accentPurple = Color(0xFF7C3AED);

  // Status Colors
  static const Color success = Color(0xFF00C853);
  static const Color warning = Color(0xFFFF9100);
  static const Color error = Color(0xFFE53935);
  static const Color info = Color(0xFF29B6F6);

  // Neutral Colors
  static const Color background = Color(0xFFF6F8FA);
  static const Color surface = Colors.white;
  static const Color cardBg = Colors.white;
  static const Color divider = Color(0xFFEEF2F6);
  static const Color border = Color(0xFFE0E5EC);

  // Text Colors
  static const Color textPrimary = Color(0xFF1A1D20);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);
  static const Color textLight = Colors.white;

  // Shimmer / Placeholder
  static const Color shimmerBase = Color(0xFFE5E7EB);
  static const Color shimmerHighlight = Color(0xFFF3F4F6);

  // Shadows
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.04),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get elevatedShadow => [
        BoxShadow(
          color: Colors.black.withOpacity(0.08),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  static List<BoxShadow> get primaryGlow => [
        BoxShadow(
          color: primary.withOpacity(0.3),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];
}
