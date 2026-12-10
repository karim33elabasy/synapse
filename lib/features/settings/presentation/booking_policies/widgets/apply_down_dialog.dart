import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_tree.dart';

/// What the owner chose for the lower levels that keep their own value.
class ApplyDownChoice {
  const ApplyDownChoice(this.mode, [this.ids = const <String>[]]);
  final ApplyDown mode;
  final List<String> ids;
}

/// Asks what to do with lower levels that override the key just changed. Null = cancelled.
Future<ApplyDownChoice?> showApplyDownDialog(
  BuildContext context, {
  required List<PolicyNode> below,
  required String? Function(PolicyNode) rowIdOf,
}) {
  return showDialog<ApplyDownChoice>(
    context: context,
    builder: (BuildContext ctx) => _ApplyDownDialog(below: below, rowIdOf: rowIdOf),
  );
}

class _ApplyDownDialog extends StatefulWidget {
  const _ApplyDownDialog({required this.below, required this.rowIdOf});

  final List<PolicyNode> below;
  final String? Function(PolicyNode) rowIdOf;

  @override
  State<_ApplyDownDialog> createState() => _ApplyDownDialogState();
}

class _ApplyDownDialogState extends State<_ApplyDownDialog> {
  bool _choosing = false;
  final Set<String> _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: BookingPolicyStrings.bpApplyDownTitle.tr(),
      body: _choosing
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final PolicyNode n in widget.below)
                  AppCheckbox(
                    key: ValueKey<String>('choose_${n.key}'),
                    label: _nodeLine(n),
                    value: _picked.contains(widget.rowIdOf(n)),
                    onChanged: (bool v) {
                      final String? id = widget.rowIdOf(n);
                      if (id == null) {
                        return;
                      }
                      setState(() => v ? _picked.add(id) : _picked.remove(id));
                    },
                  ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[for (final PolicyNode n in widget.below) Text(_nodeLine(n))],
            ),
      actions: <Widget>[
        if (_choosing)
          AppButton(
            key: const ValueKey<String>('apply_chosen'),
            label: BookingPolicyStrings.bpChoose.tr(),
            onPressed: _picked.isEmpty
                ? null
                : () =>
                      Navigator.of(context)
                          .pop(ApplyDownChoice(ApplyDown.choose, _picked.toList())),
          )
        else ...<Widget>[
          AppButton(
            key: const ValueKey<String>('keep_theirs'),
            label: BookingPolicyStrings.bpKeepTheirs.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(context).pop(const ApplyDownChoice(ApplyDown.none)),
          ),
          AppButton(
            key: const ValueKey<String>('apply_all'),
            label: BookingPolicyStrings.bpApplyAll.tr(),
            onPressed: () => Navigator.of(context).pop(const ApplyDownChoice(ApplyDown.all)),
          ),
          AppButton(
            key: const ValueKey<String>('choose'),
            label: BookingPolicyStrings.bpChoose.tr(),
            variant: AppButtonVariant.soft,
            onPressed: () => setState(() => _choosing = true),
          ),
        ],
      ],
    );
  }

  /// "Doctor · Dr Sara": the level and the name of one node below.
  static String _nodeLine(PolicyNode n) => '${policyLevelKey(n.level).tr()} · ${n.name}';
}
