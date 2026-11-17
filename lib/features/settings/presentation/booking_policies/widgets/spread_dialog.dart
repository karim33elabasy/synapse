import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';

/// "Apply to other branches": picks the branches that get the same value. Null = cancelled.
/// [from] (the branch being edited) starts checked.
Future<List<String>?> showSpreadDialog(
  BuildContext context, {
  required String keyLabel,
  required List<PolicyNode> branches,
  required PolicyNode from,
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (BuildContext ctx) =>
        _SpreadDialog(keyLabel: keyLabel, branches: branches, from: from),
  );
}

class _SpreadDialog extends StatefulWidget {
  const _SpreadDialog({required this.keyLabel, required this.branches, required this.from});

  final String keyLabel;
  final List<PolicyNode> branches;
  final PolicyNode from;

  @override
  State<_SpreadDialog> createState() => _SpreadDialogState();
}

class _SpreadDialogState extends State<_SpreadDialog> {
  late final Set<String> _picked = <String>{?widget.from.id};

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: BookingPolicyStrings.bpSpreadTitle.tr(args: <String>[widget.keyLabel]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(BookingPolicyStrings.bpSpreadBody.tr()),
          for (final PolicyNode b in widget.branches)
            if (b.id != null)
              AppCheckbox(
                key: ValueKey<String>('spread_to_${b.id}'),
                label: b.name,
                value: _picked.contains(b.id),
                onChanged: (bool v) =>
                    setState(() => v ? _picked.add(b.id!) : _picked.remove(b.id)),
              ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('spread_cancel'),
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('spread_apply'),
          label: BookingPolicyStrings.bpSpreadApply.tr(),
          onPressed: _picked.isEmpty ? null : () => Navigator.of(context).pop(_picked.toList()),
        ),
      ],
    );
  }
}
