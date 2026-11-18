import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

/// The follow-up policy of one level (clinic, specialty or doctor): mode, days, fee and free limit
/// (specs/visit-flow §3.3). With [inheritLabel] the level may follow the one above (the value is null).
///
/// The fee is one of three: free, a reduced fee (the price of the specialty's follow-up service) or the
/// full fee (the consultation's price). The level that knows the prices passes them as [reducedInfo] and
/// [fullInfo], and offers [onReducedAction] when the reduced price is missing.
class FollowUpFields extends StatefulWidget {
  const FollowUpFields({
    required this.initial,
    required this.onChanged,
    this.inheritLabel,
    this.inheritHint,
    this.enabled = true,
    this.reducedInfo,
    this.reducedWarning = false,
    this.reducedActionLabel,
    this.onReducedAction,
    this.fullInfo,
    super.key,
  });

  /// Shown under "Reduced fee" (the follow-up price, or that it is missing); null = the general hint.
  final String? reducedInfo;

  /// [reducedInfo] says something is missing (shown in the warning colour).
  final bool reducedWarning;

  /// A button under "Reduced fee" (set the follow-up price, or add the follow-up service).
  final String? reducedActionLabel;
  final VoidCallback? onReducedAction;

  /// Shown under "Full fee" (the consultation price); null = the general hint.
  final String? fullInfo;

  /// Null = this level inherits (only offered with [inheritLabel]).
  final FollowUpPolicy? initial;
  final String? inheritLabel;
  final String? inheritHint;
  final bool enabled;

  /// The edited policy (null = inherit) and whether its numbers are valid.
  final void Function(FollowUpPolicy? policy, {required bool valid}) onChanged;

  @override
  State<FollowUpFields> createState() => _FollowUpFieldsState();
}

class _FollowUpFieldsState extends State<FollowUpFields> {
  late FollowUpMode? _mode;
  late FollowUpFee _fee;
  late final TextEditingController _days;
  late final TextEditingController _max;

  @override
  void initState() {
    super.initState();
    final FollowUpPolicy? p = widget.initial;
    final FollowUpPolicy shown = p ?? const FollowUpPolicy();
    _mode = p?.mode ?? (widget.inheritLabel == null ? FollowUpMode.auto : null);
    _fee = shown.fee;
    _days = TextEditingController(text: '${shown.days}');
    _max = TextEditingController(text: shown.maxFree == null ? '' : '${shown.maxFree}');
  }

  @override
  void dispose() {
    _days.dispose();
    _max.dispose();
    super.dispose();
  }

  void _tell() {
    final FollowUpMode? mode = _mode;
    if (mode == null) {
      widget.onChanged(null, valid: true);
      return;
    }
    final int? days = int.tryParse(_days.text.trim());
    final String maxText = _max.text.trim();
    final int? max = maxText.isEmpty ? null : int.tryParse(maxText);
    final bool valid =
        days != null &&
        days >= 0 &&
        days <= 365 &&
        (maxText.isEmpty || (max != null && max >= 0 && max <= 20));
    widget.onChanged(
      FollowUpPolicy(mode: mode, days: days ?? 14, fee: _fee, maxFree: max),
      valid: valid,
    );
  }

  void _setMode(FollowUpMode? m) {
    setState(() => _mode = m);
    _tell();
  }

  Widget _chip(FollowUpMode? m, String label) => AppChip(
    key: ValueKey<String>('fu_mode_${m?.value ?? 'inherit'}'),
    label: label,
    selected: _mode == m,
    onPressed: widget.enabled ? () => _setMode(m) : null,
  );

  @override
  Widget build(BuildContext context) {
    final FollowUpMode? mode = _mode;
    final String hint = switch (mode) {
      null => widget.inheritHint ?? BookingStrings.fuInheritHint.tr(),
      FollowUpMode.auto => BookingStrings.fuAutoHint.tr(),
      FollowUpMode.doctorDecides => BookingStrings.fuDoctorHint.tr(),
      FollowUpMode.none => BookingStrings.fuNoneHint.tr(),
    };
    final bool details = mode != null && mode != FollowUpMode.none;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(BookingStrings.fuMode.tr(), style: context.type.label),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            if (widget.inheritLabel != null) _chip(null, widget.inheritLabel!),
            _chip(FollowUpMode.auto, BookingStrings.fuAuto.tr()),
            _chip(FollowUpMode.doctorDecides, BookingStrings.fuDoctor.tr()),
            _chip(FollowUpMode.none, BookingStrings.fuNone.tr()),
          ],
        ),
        Text(hint, style: context.type.caption),
        if (details) ...<Widget>[
          AppTextField(
            key: const ValueKey<String>('booking_follow_up'),
            controller: _days,
            label: BookingStrings.settingsFollowUp.tr(),
            help: BookingStrings.settingsFollowUpHint.tr(),
            kind: AppTextFieldKind.number,
            enabled: widget.enabled,
            ltr: true,
            onChanged: (_) => _tell(),
          ),
          AppSegmented<FollowUpFee>(
            key: const ValueKey<String>('fu_fee'),
            label: BookingStrings.fuFee.tr(),
            value: _fee,
            onChanged: widget.enabled
                ? (FollowUpFee f) {
                    setState(() => _fee = f);
                    _tell();
                  }
                : (_) {},
            segments: <AppSegment<FollowUpFee>>[
              AppSegment<FollowUpFee>(
                value: FollowUpFee.free,
                label: BookingStrings.fuFeeFree.tr(),
              ),
              AppSegment<FollowUpFee>(
                value: FollowUpFee.paid,
                label: BookingStrings.fuFeePaid.tr(),
              ),
              AppSegment<FollowUpFee>(
                value: FollowUpFee.full,
                label: BookingStrings.fuFeeFull.tr(),
              ),
            ],
          ),
          _FeeNote(
            key: const ValueKey<String>('fu_fee_note'),
            text: switch (_fee) {
              FollowUpFee.free => BookingStrings.fuFeeFreeHint.tr(),
              FollowUpFee.paid => widget.reducedInfo ?? BookingStrings.fuFeeReducedHint.tr(),
              FollowUpFee.full => widget.fullInfo ?? BookingStrings.fuFeeFullHint.tr(),
            },
            warning: _fee == FollowUpFee.paid && widget.reducedWarning,
          ),
          if (_fee == FollowUpFee.paid &&
              widget.reducedActionLabel != null &&
              widget.onReducedAction != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('fu_reduced_action'),
                label: widget.reducedActionLabel!,
                variant: AppButtonVariant.secondary,
                onPressed: widget.enabled ? widget.onReducedAction : null,
              ),
            ),
          if (_fee == FollowUpFee.free)
            AppTextField(
              key: const ValueKey<String>('fu_max_free'),
              controller: _max,
              label: BookingStrings.fuMaxFree.tr(),
              help: BookingStrings.fuMaxFreeHint.tr(),
              kind: AppTextFieldKind.number,
              enabled: widget.enabled,
              ltr: true,
              onChanged: (_) => _tell(),
            ),
        ],
      ],
    );
  }
}

/// One line under the fee choice: what that choice charges.
class _FeeNote extends StatelessWidget {
  const _FeeNote({required this.text, required this.warning, super.key});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Text(
      text,
      style: context.type.caption.copyWith(color: warning ? c.warning : c.textSecondary),
    );
  }
}
