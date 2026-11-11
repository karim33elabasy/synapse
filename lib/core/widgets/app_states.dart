import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Placeholder rows while a list loads for the first time. It appears only when
/// loading takes longer than 200 ms, so fast local loads never flash.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({this.rows = 6, super.key});

  final int rows;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _delay = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..forward();

  @override
  void dispose() {
    _delay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final double row = AppDensity.rowHeight(context);
    return AnimatedBuilder(
      animation: _delay,
      builder: (BuildContext context, Widget? child) {
        return Opacity(opacity: _delay.isCompleted ? 1 : 0, child: child);
      },
      child: Column(
        children: <Widget>[
          for (int i = 0; i < widget.rows; i++)
            Container(
              height: row,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSizes.s16,
              ),
              decoration: BoxDecoration(
                border: BorderDirectional(bottom: BorderSide(color: c.border)),
              ),
              child: Row(
                children: <Widget>[
                  _bar(c, 3),
                  const SizedBox(width: AppSizes.s24),
                  _bar(c, 2),
                  const SizedBox(width: AppSizes.s24),
                  _bar(c, 2),
                  const Spacer(flex: 2),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(AppColors c, int flex) {
    return Expanded(
      flex: flex,
      child: Container(
        height: 12,
        decoration: BoxDecoration(
          color: c.surfaceSunken,
          borderRadius: BorderRadius.circular(AppSizes.r6),
        ),
      ),
    );
  }
}

/// Something failed and there is nothing to show: a plain sentence and "Try again".
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
    super.key,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: AppIcons.error,
      title: message,
      action: AppButton(
        label: retryLabel,
        variant: AppButtonVariant.secondary,
        onPressed: onRetry,
      ),
    );
  }
}

/// Inline notice at the top of the content it concerns.
class AppBanner extends StatelessWidget {
  const AppBanner({
    required this.message,
    required this.icon,
    required this.fg,
    required this.bg,
    this.action,
    super.key,
  });

  final String message;
  final IconData icon;
  final Color fg;
  final Color bg;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSizes.r8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSizes.s8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: fg),
            ),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(width: AppSizes.s8),
            action!,
          ],
        ],
      ),
    );
  }
}
