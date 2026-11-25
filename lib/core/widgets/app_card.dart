import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// The coloured square behind a section's icon: tells the sections apart at a glance.
class AppSectionIcon extends StatelessWidget {
  const AppSectionIcon(this.icon, {this.tone, super.key});

  final IconData icon;

  /// Icon colour on its soft fill; null is the primary colour.
  final TagColors? tone;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TagColors t = tone ?? (fg: c.primary, bg: c.primarySoft);
    return Container(
      width: AppSizes.s32,
      height: AppSizes.s32,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(AppSizes.rMd)),
      child: Icon(icon, size: AppSizes.iconDesktop, color: t.fg),
    );
  }
}

/// A section's header: icon badge, title, what is beside it, and a line under it, so where one
/// section starts and what it is about is clear from across the desk.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({required this.title, this.icon, this.tone, this.trailing, super.key});

  final Widget title;
  final IconData? icon;
  final TagColors? tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            if (icon != null) AppSectionIcon(icon!, tone: tone),
            Expanded(child: title),
            ?trailing,
          ],
        ),
        const SizedBox(height: AppSizes.s12),
        Container(height: 1, color: c.border),
      ],
    );
  }
}

/// A surface with a border and a soft shadow (depth level 1), raised off the page.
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
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: c.shadow.withValues(alpha: 0.06),
            blurRadius: AppSizes.s12,
            offset: const Offset(0, 2),
          ),
        ],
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
          AppSectionHeader(
            icon: icon,
            trailing: action,
            title: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppInfoLabel(
                label: title,
                help: help,
                description: description,
                style: context.type.subtitle.copyWith(color: c.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s16),
          child,
        ],
      ),
    );
  }
}
