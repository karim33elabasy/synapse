import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/plans_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_segmented.dart';

/// FDI tooth numbers (two digits: quadrant, then position from the midline).
abstract class ToothNumbers {
  /// Permanent teeth as seen facing the patient: upper right 18..11, upper left 21..28, lower right 48..41,
  /// lower left 31..38.
  static const List<int> permanentUpper = <int>[
    18, 17, 16, 15, 14, 13, 12, 11, //
    21, 22, 23, 24, 25, 26, 27, 28,
  ];
  static const List<int> permanentLower = <int>[
    48, 47, 46, 45, 44, 43, 42, 41, //
    31, 32, 33, 34, 35, 36, 37, 38,
  ];

  /// Milk teeth: 55..51 61..65 / 85..81 71..75.
  static const List<int> primaryUpper = <int>[55, 54, 53, 52, 51, 61, 62, 63, 64, 65];
  static const List<int> primaryLower = <int>[85, 84, 83, 82, 81, 71, 72, 73, 74, 75];

  static bool isValid(int n) {
    final int q = n ~/ 10;
    final int p = n % 10;
    return (q >= 1 && q <= 4 && p >= 1 && p <= 8) || (q >= 5 && q <= 8 && p >= 1 && p <= 5);
  }

  /// "11,21" → {11, 21}; anything that is not a tooth number is left out.
  static Set<int> parse(String? site) => <int>{
    for (final String part in (site ?? '').split(RegExp(r'[,\s]+')))
      if (int.tryParse(part) case final int n when isValid(n)) n,
  };

  /// {21, 11} → "11,21".
  static String format(Set<int> teeth) => (teeth.toList()..sort()).join(',');
}

/// A tooth chart to pick teeth (FDI), permanent or milk teeth, upper and lower rows. Used on treatment plan steps
/// and visit recording.
class AppToothChart extends StatefulWidget {
  const AppToothChart({
    required this.selected,
    required this.onChanged,
    this.primary = false,
    super.key,
  });

  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  /// Starts on the milk teeth (a child).
  final bool primary;

  @override
  State<AppToothChart> createState() => _AppToothChartState();
}

class _AppToothChartState extends State<AppToothChart> {
  late bool _primary = widget.primary || widget.selected.any((int n) => n ~/ 10 >= 5);

  void _toggle(int n) {
    final Set<int> next = <int>{...widget.selected};
    if (!next.remove(n)) {
      next.add(n);
    }
    widget.onChanged(next);
  }

  Widget _row(List<int> teeth) {
    return Directionality(
      // The chart is drawn as the dentist sees the mouth, the same in Arabic and English.
      textDirection: ui.TextDirection.ltr,
      child: Wrap(
        spacing: AppSizes.s4,
        runSpacing: AppSizes.s4,
        alignment: WrapAlignment.center,
        children: <Widget>[
          for (final int n in teeth) _Tooth(n, widget.selected.contains(n), _toggle),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppSegmented<bool>(
          value: _primary,
          onChanged: (bool v) => setState(() => _primary = v),
          segments: <AppSegment<bool>>[
            AppSegment<bool>(value: false, label: PlansStrings.permanent.tr()),
            AppSegment<bool>(value: true, label: PlansStrings.primary.tr()),
          ],
        ),
        Text(PlansStrings.upper.tr(), style: context.type.caption.copyWith(color: c.textMuted)),
        _row(_primary ? ToothNumbers.primaryUpper : ToothNumbers.permanentUpper),
        _row(_primary ? ToothNumbers.primaryLower : ToothNumbers.permanentLower),
        Text(PlansStrings.lower.tr(), style: context.type.caption.copyWith(color: c.textMuted)),
      ],
    );
  }
}

class _Tooth extends StatelessWidget {
  const _Tooth(this.number, this.selected, this.onTap);

  final int number;
  final bool selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Tooltip(
      message: PlansStrings.toothTip.tr(args: <String>['$number']),
      child: Semantics(
        button: true,
        selected: selected,
        label: PlansStrings.toothTip.tr(args: <String>['$number']),
        child: InkWell(
          key: ValueKey<String>('tooth_$number'),
          onTap: () => onTap(number),
          borderRadius: BorderRadius.circular(AppSizes.rSm),
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? c.primary : c.surface,
              borderRadius: BorderRadius.circular(AppSizes.rSm),
              border: Border.all(color: selected ? c.primary : c.border),
            ),
            child: Text(
              '$number',
              style: context.type.caption.copyWith(color: selected ? c.onPrimary : c.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
