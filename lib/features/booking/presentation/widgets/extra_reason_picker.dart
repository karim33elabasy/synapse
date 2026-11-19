import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Why an extra patient is being added to a full period.
typedef ExtraReason = ({String code, String? text});

/// Reason codes, in the order they are offered.
const List<String> extraReasonCodes = <String>[
  'vip',
  'emergency',
  'doctor_asked',
  'follow_up',
  'other',
];

const int extraReasonMaxLength = 200;

/// Whether [code] with [text] is a complete reason: `other` needs 1–200 characters of text.
bool extraReasonValid(String? code, String text) {
  if (code == null || !extraReasonCodes.contains(code)) {
    return false;
  }
  final String t = text.trim();
  if (t.length > extraReasonMaxLength) {
    return false;
  }
  return code != 'other' || t.isNotEmpty;
}

String extraReasonLabelKey(String code) => switch (code) {
  'vip' => BookingStrings.bookingExtraVip,
  'emergency' => BookingStrings.bookingExtraEmergency,
  'doctor_asked' => BookingStrings.bookingExtraDoctorAsked,
  'follow_up' => BookingStrings.bookingExtraFollowUp,
  _ => BookingStrings.bookingExtraOther,
};

/// Asks for the reason; null when cancelled.
Future<ExtraReason?> showExtraReasonDialog(BuildContext context) {
  return showDialog<ExtraReason>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext _) => const _ExtraReasonDialog(),
  );
}

class _ExtraReasonDialog extends StatefulWidget {
  const _ExtraReasonDialog();

  @override
  State<_ExtraReasonDialog> createState() => _ExtraReasonDialogState();
}

class _ExtraReasonDialogState extends State<_ExtraReasonDialog> {
  final TextEditingController _text = TextEditingController();
  String? _code;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool valid = extraReasonValid(_code, _text.text);
    final bool tooLong = _text.text.trim().length > extraReasonMaxLength;
    return AppDialog(
      title: BookingStrings.bookingExtraReason.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final String c in extraReasonCodes)
                AppChip(
                  key: ValueKey<String>('extra_reason_$c'),
                  label: extraReasonLabelKey(c).tr(),
                  selected: _code == c,
                  onPressed: () => setState(() => _code = c),
                ),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('extra_reason_text'),
            controller: _text,
            label: BookingStrings.bookingExtraOtherText.tr(),
            help: BookingStrings.extraOtherHelp.tr(),
            maxLength: extraReasonMaxLength + 1,
            errorText: tooLong ? BookingStrings.bookingExtraOtherText.tr() : null,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('extra_reason_confirm'),
          label: CommonStrings.save.tr(),
          disabledReason: _code == null
              ? BookingStrings.extraPickReason.tr()
              : (tooLong ? null : BookingStrings.extraWriteReason.tr()),
          onPressed: valid
              ? () {
                  final String t = _text.text.trim();
                  Navigator.of(context).pop((code: _code!, text: t.isEmpty ? null : t));
                }
              : null,
        ),
      ],
    );
  }
}
