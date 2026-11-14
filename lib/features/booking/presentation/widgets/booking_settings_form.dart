import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';

/// The booking fields of a doctor or of the clinic defaults (specs/004 ui-contract "Booking tab").
/// Edits stay in the form until [onSave]; [readOnly] shows the values only.
class BookingSettingsForm extends StatefulWidget {
  const BookingSettingsForm({
    required this.initial,
    required this.readOnly,
    required this.actions,
    this.followUpInherits = false,
    super.key,
  });

  /// A doctor's form: the follow-up rule may follow the specialty or the clinic.
  final bool followUpInherits;

  final BookingSettings initial;
  final bool readOnly;

  /// Buttons under the form; each gets the edited settings (null when a number is not valid).
  final List<Widget> Function(BookingSettings? Function() current) actions;

  @override
  State<BookingSettingsForm> createState() => _BookingSettingsFormState();
}

class _BookingSettingsFormState extends State<BookingSettingsForm> {
  late BookingMode _mode;
  late QueueRule _rule;
  late bool _allowOver;
  late final TextEditingController _minutes;
  late final TextEditingController _max;
  late final TextEditingController _late;
  FollowUpPolicy? _followUp;
  bool _followUpValid = true;

  @override
  void initState() {
    super.initState();
    final BookingSettings s = widget.initial;
    _mode = s.mode;
    _rule = s.queueRule;
    _allowOver = s.allowOver;
    _minutes = TextEditingController(text: '${s.defaultMinutes}');
    _max = TextEditingController(text: s.maxPerPeriod == null ? '' : '${s.maxPerPeriod}');
    _late = TextEditingController(text: '${s.lateAfterMin}');
    final FollowUpMode? fm = FollowUpMode.fromValue(s.followUpMode);
    _followUp = fm == null && widget.followUpInherits
        ? null
        : FollowUpPolicy(
            mode: fm ?? FollowUpMode.auto,
            days: s.followUpDays,
            fee: FollowUpFee.fromValue(s.followUpFee) ?? FollowUpFee.free,
            maxFree: s.followUpMaxFree,
          );
  }

  @override
  void dispose() {
    _minutes.dispose();
    _max.dispose();
    _late.dispose();
    super.dispose();
  }

  BookingSettings? _current() {
    final int? minutes = int.tryParse(_minutes.text.trim());
    final String maxText = _max.text.trim();
    final int? max = maxText.isEmpty ? null : int.tryParse(maxText);
    final int? late = int.tryParse(_late.text.trim());
    final FollowUpPolicy? fu = _followUp;
    if (minutes == null || late == null || !_followUpValid || (maxText.isNotEmpty && max == null)) {
      return null;
    }
    return BookingSettings(
      mode: _mode,
      queueRule: _rule,
      defaultMinutes: minutes,
      maxPerPeriod: max,
      allowOver: _allowOver,
      lateAfterMin: late,
      followUpDays: fu?.days ?? widget.initial.followUpDays,
      followUpMode: fu?.mode.value,
      followUpFee: fu?.fee.value ?? 'free',
      followUpMaxFree: fu?.maxFree,
    );
  }

  Widget _rule1(QueueRule r, String label, String hint) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppChip(
          key: ValueKey<String>('rule_${r.value}'),
          label: label.tr(),
          selected: _rule == r,
          onPressed: widget.readOnly ? null : () => setState(() => _rule = r),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSizes.s8, top: AppSizes.s4),
          child: Text(hint.tr(), style: context.type.caption),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bool enabled = !widget.readOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppSegmented<BookingMode>(
          key: const ValueKey<String>('booking_mode'),
          label: BookingStrings.settingsMode.tr(),
          value: _mode,
          onChanged: enabled ? (BookingMode m) => setState(() => _mode = m) : (_) {},
          segments: <AppSegment<BookingMode>>[
            AppSegment<BookingMode>(
              value: BookingMode.fixedTime,
              label: BookingStrings.modeFixed.tr(),
            ),
            AppSegment<BookingMode>(
              value: BookingMode.walkIn,
              label: BookingStrings.modeWalkIn.tr(),
            ),
            AppSegment<BookingMode>(value: BookingMode.mixed, label: BookingStrings.modeMixed.tr()),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(BookingStrings.settingsQueueRule.tr(), style: context.type.label),
            const SizedBox(height: AppSizes.s8),
            _rule1(
              QueueRule.firstDue,
              BookingStrings.ruleFirstDue,
              BookingStrings.ruleFirstDueHint,
            ),
            _rule1(
              QueueRule.bookedWhenDue,
              BookingStrings.ruleBookedWhenDue,
              BookingStrings.ruleBookedWhenDueHint,
            ),
            _rule1(
              QueueRule.bookedAlways,
              BookingStrings.ruleBookedAlways,
              BookingStrings.ruleBookedAlwaysHint,
            ),
          ],
        ),
        AppTextField(
          key: const ValueKey<String>('booking_minutes'),
          controller: _minutes,
          label: BookingStrings.settingsMinutes.tr(),
          help: BookingStrings.settingsMinutesHint.tr(),
          kind: AppTextFieldKind.number,
          enabled: enabled,
          ltr: true,
        ),
        AppTextField(
          key: const ValueKey<String>('booking_max'),
          controller: _max,
          label: BookingStrings.settingsMax.tr(),
          help: BookingStrings.settingsMaxHint.tr(),
          kind: AppTextFieldKind.number,
          enabled: enabled,
          ltr: true,
        ),
        AppCheckbox(
          key: const ValueKey<String>('booking_allow_over'),
          value: _allowOver,
          label: BookingStrings.settingsAllowOver.tr(),
          onChanged: enabled ? (bool? v) => setState(() => _allowOver = v ?? false) : null,
        ),
        AppTextField(
          key: const ValueKey<String>('booking_late'),
          controller: _late,
          label: BookingStrings.settingsLate.tr(),
          help: BookingStrings.settingsLateHint.tr(),
          kind: AppTextFieldKind.number,
          enabled: enabled,
          ltr: true,
        ),
        FollowUpFields(
          initial: _followUp,
          enabled: enabled,
          inheritLabel: widget.followUpInherits ? BookingStrings.fuInherit.tr() : null,
          onChanged: (FollowUpPolicy? p, {required bool valid}) {
            _followUp = p;
            _followUpValid = valid;
          },
        ),
        if (enabled)
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            alignment: WrapAlignment.end,
            children: widget.actions(_current),
          ),
      ],
    );
  }
}
