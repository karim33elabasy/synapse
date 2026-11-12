import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// One label and its value, for read-only facts (This PC). The label is on the start side,
/// the value on the end side. [ltrValue] keeps codes and version numbers left-to-right.
class AppInfoRow extends StatelessWidget {
  const AppInfoRow({required this.label, required this.value, this.ltrValue = false, super.key});

  final String label;
  final String value;
  final bool ltrValue;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.s48),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
      decoration: BoxDecoration(
        border: BorderDirectional(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(label, style: t.label.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(width: AppSizes.s16),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              textDirection: ltrValue ? TextDirection.ltr : null,
              style: (ltrValue ? t.numeric(t.body) : t.body).copyWith(color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
