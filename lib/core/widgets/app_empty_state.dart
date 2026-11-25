import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';

/// Says what will appear here and offers the action that fills it.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.figure,
    this.figurePlays = false,
    this.figurePlate,
    super.key,
  });

  /// The icon in its soft circle; replaced by [figure] when one is given.
  final IconData icon;
  final String title;
  final String? body;

  /// Usually one `AppButton`.
  final Widget? action;

  /// A Hairline line figure instead of the icon circle (specs/020 FR-041): for a screen whose
  /// emptiness is the whole story (no flows yet, WhatsApp not connected), never for "no results"
  /// and never on a screen that shows data.
  final HairlineFigureKind? figure;

  /// The figure walks through its answer by itself (sections' first use only; the default is
  /// that it rests and answers the pointer).
  final bool figurePlays;

  /// The solid colour of the surface beneath, which the figure's plates are filled with; the
  /// card surface when null.
  final Color? figurePlate;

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
              if (figure != null)
                HairlineFigure(
                  kind: figure!,
                  play: figurePlays,
                  plate: figurePlate ?? c.surface,
                  maxWidth: 280,
                )
              else
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Icon(icon, size: 40, color: c.primary),
                      PositionedDirectional(
                        top: 18,
                        end: 18,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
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
              if (action != null) ...<Widget>[const SizedBox(height: AppSizes.s24), action!],
            ],
          ),
        ),
      ),
    );
  }
}
