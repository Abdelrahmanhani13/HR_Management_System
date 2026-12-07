import 'package:flutter/painting.dart';
import 'package:hr_management/core/theme/app_colors.dart';

class AppSpacing {
  AppSpacing._();

  static const double xs = 6;
  static const double sm = 12;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 36;
}

class AppRadius {
  AppRadius._();

  static const double sm = 14;
  static const double md = 20;
  static const double lg = 28;
  static const double pill = 999;
}

/// Elevation tokens. Soft, navy-tinted shadows instead of grey ones.
class AppShadows {
  AppShadows._();

  static List<BoxShadow> get soft => [
    BoxShadow(
      color: AppColors.navy.withValues(alpha: 0.06),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> get lifted => [
    BoxShadow(
      color: AppColors.navy.withValues(alpha: 0.12),
      blurRadius: 28,
      offset: const Offset(0, 12),
    ),
  ];

  /// Glow under a brand-gradient surface (selected nav item, primary hero).
  static List<BoxShadow> get brand => [
    BoxShadow(
      color: AppColors.primary.withValues(alpha: 0.28),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
