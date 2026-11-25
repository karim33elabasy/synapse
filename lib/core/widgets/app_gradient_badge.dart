import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// A number on the brand gradient: the "now" ticket and similar single highlights. Text is
/// [AppColors.onBrand], in aligned digits, left to right.
class AppGradientBadge extends StatelessWidget {
  const AppGradientBadge({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.brand(c),
          borderRadius: BorderRadius.circular(AppSizes.rMd),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSizes.s12,
            vertical: AppSizes.s4,
          ),
          child: Text(
            text,
            textDirection: TextDirection.ltr,
            style: t.numeric(t.title).copyWith(color: AppColors.onBrand),
          ),
        ),
      ),
    );
  }
}
