import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// Says what will appear here and offers the action that fills it.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.icon,
    required this.title,
    this.body,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? body;

  /// Usually one `AppButton`.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.s32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Icon(icon, size: 40, color: c.textMuted),
                    PositionedDirectional(
                      top: 18,
                      end: 18,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.signal,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSizes.s20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: context.type.title.copyWith(color: c.textPrimary),
              ),
              if (body != null) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                Text(
                  body!,
                  textAlign: TextAlign.center,
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
              ],
              if (action != null) ...<Widget>[
                const SizedBox(height: AppSizes.s24),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
