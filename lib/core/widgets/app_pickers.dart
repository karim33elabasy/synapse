import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// A month calendar in a dialog. [weekStart] is the clinic's first day (ISO, 6 = Saturday).
/// Days outside [firstDate]–[lastDate] cannot be chosen. Returns the day, or null when closed.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  DateTime? initial,
  DateTime? firstDate,
  DateTime? lastDate,
  int weekStart = DateTime.saturday,
}) {
  return showDialog<DateTime>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext _) => _DatePicker(
      initial: initial == null ? null : _day(initial),
      firstDate: firstDate == null ? null : _day(firstDate),
      lastDate: lastDate == null ? null : _day(lastDate),
      weekStart: weekStart,
    ),
  );
}

class _DatePicker extends StatefulWidget {
  const _DatePicker({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
    required this.weekStart,
  });

  final DateTime? initial;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final int weekStart;

  @override
  State<_DatePicker> createState() => _DatePickerState();
}

class _DatePickerState extends State<_DatePicker> {
  late DateTime _month = DateTime(
    (widget.initial ?? DateTime.now()).year,
    (widget.initial ?? DateTime.now()).month,
  );

  bool _allowed(DateTime d) =>
      !(widget.firstDate != null && d.isBefore(widget.firstDate!)) &&
      !(widget.lastDate != null && d.isAfter(widget.lastDate!));

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final DateTime today = _day(DateTime.now());
    final int lead = (_month.weekday - widget.weekStart + 7) % 7;
    final int days = DateTime(_month.year, _month.month + 1, 0).day;
    final List<DateTime?> cells = <DateTime?>[
      for (int i = 0; i < lead; i++) null,
      for (int d = 1; d <= days; d++) DateTime(_month.year, _month.month, d),
    ];
    return AppDialog(
      title: TimeStrings.pickDate.tr(),
      body: SizedBox(
        width: 7 * 44,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                AppIconButton(
                  key: const ValueKey<String>('date_prev'),
                  icon: AppIcons.chevronStart(context),
                  tooltip: TimeStrings.prevMonth.tr(),
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                ),
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy', lang).format(_month),
                    textAlign: TextAlign.center,
                    style: context.type.subtitle,
                  ),
                ),
                AppIconButton(
                  key: const ValueKey<String>('date_next'),
                  icon: AppIcons.chevronEnd(context),
                  tooltip: TimeStrings.nextMonth.tr(),
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.s8),
            Row(
              children: <Widget>[
                for (int i = 0; i < 7; i++)
                  Expanded(
                    child: Text(
                      TimeStrings.weekday((widget.weekStart - 1 + i) % 7 + 1).tr(),
                      textAlign: TextAlign.center,
                      style: context.type.caption.copyWith(color: c.textMuted),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.s4),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: <Widget>[
                for (final DateTime? d in cells)
                  if (d == null) const SizedBox.shrink() else _dayCell(context, d, today),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        if (_allowed(today))
          AppButton(
            key: const ValueKey<String>('date_today'),
            label: TimeStrings.today.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(today),
          ),
      ],
    );
  }

  Widget _dayCell(BuildContext context, DateTime d, DateTime today) {
    final AppColors c = context.colors;
    final bool allowed = _allowed(d);
    final bool selected = widget.initial == d;
    final bool isToday = d == today;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: AppPressable(
        key: ValueKey<String>('date_${d.year}_${d.month}_${d.day}'),
        radius: AppSizes.s20,
        onPressed: allowed ? () => Navigator.of(context).pop(d) : null,
        builder: (BuildContext _, PressState s) => Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.primary : (s.hovered && allowed ? c.surfaceSunken : null),
            shape: BoxShape.circle,
            border: isToday && !selected ? Border.all(color: c.primary) : null,
          ),
          child: Text(
            d.day.toString(),
            style: context.type.body.copyWith(
              color: selected ? c.onPrimary : (allowed ? c.textPrimary : c.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Times of day as a grid of chips every [step] minutes, grouped by part of the day. Returns
/// minutes since midnight, or null when closed.
Future<int?> showAppTimePicker(BuildContext context, {int? initial, int step = 15}) {
  return showDialog<int>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) {
      final AppColors c = context.colors;
      String label(int m) =>
          TimeInput.clock(m, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());
      final List<(String, int, int)> parts = <(String, int, int)>[
        (TimeStrings.partMorning, 6 * 60, 12 * 60),
        (TimeStrings.partAfternoon, 12 * 60, 17 * 60),
        (TimeStrings.partEvening, 17 * 60, 24 * 60),
        (TimeStrings.partNight, 0, 6 * 60),
      ];
      return AppDialog(
        title: TimeStrings.pickTime.tr(),
        body: SizedBox(
          width: 520,
          height: 420,
          child: ListView(
            children: <Widget>[
              for (final (String name, int from, int to) in parts) ...<Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSizes.s8, bottom: AppSizes.s4),
                  child: Text(name.tr(), style: context.type.label),
                ),
                Wrap(
                  spacing: AppSizes.s4,
                  runSpacing: AppSizes.s4,
                  children: <Widget>[
                    for (int m = from; m < to; m += step)
                      AppPressable(
                        key: ValueKey<String>('time_$m'),
                        radius: AppSizes.rSm,
                        onPressed: () => Navigator.of(dialog).pop(m),
                        builder: (BuildContext _, PressState s) => Container(
                          width: 76,
                          padding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: m == initial
                                ? c.primary
                                : (s.hovered ? c.surfaceSunken : c.surface),
                            borderRadius: BorderRadius.circular(AppSizes.rSm),
                            border: Border.all(color: m == initial ? c.primary : c.border),
                          ),
                          child: Text(
                            label(m),
                            style: context.type.caption.copyWith(
                              color: m == initial ? c.onPrimary : c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(dialog).pop(),
          ),
        ],
      );
    },
  );
}
