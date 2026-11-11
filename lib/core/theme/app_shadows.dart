import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';

/// Depth levels 0 to 3 (docs/DESIGN_SYSTEM.md section 4). Level 0 is a border, no shadow.
abstract class AppShadows {
  static List<BoxShadow> level1(AppColors c) => <BoxShadow>[
    BoxShadow(
      color: c.shadow.withValues(alpha: 0.06),
      blurRadius: 2,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> level2(AppColors c) => <BoxShadow>[
    BoxShadow(
      color: c.shadow.withValues(alpha: 0.12),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];

  static List<BoxShadow> level3(AppColors c) => <BoxShadow>[
    BoxShadow(
      color: c.shadow.withValues(alpha: 0.18),
      blurRadius: 48,
      offset: const Offset(0, 24),
    ),
  ];
}
