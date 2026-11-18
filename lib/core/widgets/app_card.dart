import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// A flat surface with a border (depth level 0).
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSizes.s20),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border),
      ),
      child: child,
    );
  }
}

/// A titled card: section header with an optional action, then content.
class AppSection extends StatelessWidget {
  const AppSection({
    required this.title,
    required this.child,
    this.icon,
    this.action,
    this.help,
    this.description,
    super.key,
  });

  final String title;
  final Widget child;
  final IconData? icon;
  final Widget? action;

  /// The explanation behind the info icon after the title.
  final String? help;

  /// The always-visible line under the title: what this group of settings is used for.
  final String? description;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 18, color: c.textMuted),
                const SizedBox(width: AppSizes.s8),
              ],
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppInfoLabel(
                    label: title,
                    help: help,
                    description: description,
                    style: context.type.subtitle.copyWith(color: c.textPrimary),
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: AppSizes.s16),
          child,
        ],
      ),
    );
  }
}
