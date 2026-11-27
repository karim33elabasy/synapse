import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';

/// A ready-made time offered at the top of the clock picker («بداية مواعيده 6:00 م», «دلوقتي»).
class TimeSuggestion {
  const TimeSuggestion({required this.label, required this.minutes});

  final String label;
  final int minutes;
}

/// The phase 2 clock picker: the suggestions, then the hour (1–12 with ص / م, or 0–23 on a 24-hour clinic),
/// then the minutes in 5-minute steps. It opens on [initial], else the start of [window].
Future<int?> showAppClockPicker(
  BuildContext context, {
  int? initial,
  ({int start, int end})? window,
  List<TimeSuggestion> suggestions = const <TimeSuggestion>[],
}) {
  return showDialog<int>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) =>
        _ClockPicker(initial: initial, window: window, suggestions: suggestions),
  );
}

class _ClockPicker extends StatefulWidget {
  const _ClockPicker({required this.initial, required this.window, required this.suggestions});

  final int? initial;
  final ({int start, int end})? window;
  final List<TimeSuggestion> suggestions;

  @override
  State<_ClockPicker> createState() => _ClockPickerState();
}

class _ClockPickerState extends State<_ClockPicker> {
  late int _hour24 =
      ((widget.initial ?? (widget.window?.start ?? TimeInput.clinicHours.start)) ~/ 60) % 24;
  late int _minute = ((widget.initial ?? 0) % 60) ~/ 5 * 5;

  int get _value => _hour24 * 60 + _minute;

  String _clock(int m) =>
      TimeInput.clock(m, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  @override
  Widget build(BuildContext context) {
    final bool pm = _hour24 >= 12;
    final bool h24 = TimeInput.use24h;
    final AppColors c = context.colors;
    return AppDialog(
      title: TimeStrings.pickTime.tr(),
      body: SizedBox(
        width: AppSizes.s16 * 26,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            if (widget.suggestions.isNotEmpty)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (final TimeSuggestion s in widget.suggestions)
                    AppChip(
                      key: ValueKey<String>('clock_suggest_${s.minutes}'),
                      label: s.label,
                      onPressed: () => Navigator.of(context).pop(s.minutes),
                    ),
                ],
              ),
            Text(TimeStrings.hour.tr(), style: context.type.label),
            Wrap(
              spacing: AppSizes.s4,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                for (final int h
                    in h24
                        ? List<int>.generate(24, (int i) => i)
                        : List<int>.generate(12, (int i) => i + 1))
                  () {
                    final int as24 = h24 ? h : (h % 12) + (pm ? 12 : 0);
                    return AppChip(
                      key: ValueKey<String>('clock_hour_$h'),
                      label: '$h',
                      selected: as24 == _hour24,
                      onPressed: () => setState(() => _hour24 = as24),
                    );
                  }(),
              ],
            ),
            if (!h24)
              AppSegmented<bool>(
                key: const ValueKey<String>('clock_half'),
                value: pm,
                onChanged: (bool v) => setState(() => _hour24 = _hour24 % 12 + (v ? 12 : 0)),
                segments: <AppSegment<bool>>[
                  AppSegment<bool>(value: false, label: TimeStrings.amLong.tr()),
                  AppSegment<bool>(value: true, label: TimeStrings.pmLong.tr()),
                ],
              ),
            Text(TimeStrings.minute.tr(), style: context.type.label),
            Wrap(
              spacing: AppSizes.s4,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                for (int m = 0; m < 60; m += 5)
                  AppChip(
                    key: ValueKey<String>('clock_minute_$m'),
                    label: m.toString().padLeft(2, '0'),
                    selected: m == _minute,
                    onPressed: () => setState(() => _minute = m),
                  ),
              ],
            ),
            Text(
              _clock(_value),
              key: const ValueKey<String>('clock_value'),
              style: context.type.subtitle.copyWith(color: c.textPrimary),
              textAlign: TextAlign.center,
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
        AppButton(
          key: const ValueKey<String>('clock_ok'),
          label: TimeStrings.pickThis.tr(),
          onPressed: () => Navigator.of(context).pop(_value),
        ),
      ],
    );
  }
}
