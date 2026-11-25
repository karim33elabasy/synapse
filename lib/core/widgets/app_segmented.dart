import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

class AppSegment<T> {
  const AppSegment({required this.value, required this.label});

  final T value;
  final String label;
}

/// A small set of exclusive choices shown side by side (gender, birth date or age).
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    required this.segments,
    required this.value,
    required this.onChanged,
    this.label,
    this.help,
    this.description,
    super.key,
  });

  final List<AppSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final String? label;

  /// The explanation behind the info icon beside the label.
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (label != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4 + 2),
            child: AppInfoLabel(label: label!, help: help, description: description),
          )
        else if (description != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4 + 2),
            child: AppDescription(description!),
          ),
        // Scrolls sideways when the segments are wider than the space (never overflows).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            padding: const EdgeInsets.all(AppSizes.s2),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppSizes.rMd),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final AppSegment<T> s in segments)
                  AppPressable(
                    key: ValueKey<String>('segment_${s.value}'),
                    onPressed: () => onChanged(s.value),
                    radius: AppSizes.rSm,
                    semanticLabel: s.label,
                    builder: (BuildContext context, PressState state) {
                      final bool on = s.value == value;
                      return AnimatedContainer(
                        duration: AppMotion.of(context, AppMotion.instant),
                        height: AppDensity.controlHeight(context) - 8,
                        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? c.primarySoft : AppColors.transparent,
                          borderRadius: BorderRadius.circular(AppSizes.rSm + AppSizes.s2),
                          border: Border.all(
                            color: on ? c.primary.withValues(alpha: 0.35) : AppColors.transparent,
                          ),
                        ),
                        child: Text(
                          s.label,
                          style: context.type.label.copyWith(
                            color: on ? c.primary : c.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
