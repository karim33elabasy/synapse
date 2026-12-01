import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/region/online_booking.dart';
import 'package:synapse/core/widgets/online_booking_block.dart';
import 'package:synapse/core/widgets/policy_key_row.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';

/// Where the value in force at [node] comes from: "Set here", "From Branch: Nasr City", "From
/// Institution" or "default".
String policySourceText(
  BookingPoliciesState state,
  PolicyNode node,
  String? source,
  bool overridden,
) {
  final PolicyLevel? from = PolicyLevel.fromWire(source);
  if (from == null) {
    return BookingPolicyStrings.bpDefault.tr();
  }
  if (overridden && from == node.level) {
    return BookingPolicyStrings.bpSetHere.tr();
  }
  final String? name = state.nameAbove(node, from);
  return name == null || name.isEmpty
      ? BookingPolicyStrings.bpFrom.tr(args: <String>[policyLevelKey(from).tr()])
      : BookingPolicyStrings.bpFromNamed.tr(args: <String>[policyLevelKey(from).tr(), name]);
}

/// One row per key allowed at the selected node: its value, where it comes from, and how to change it.
class PolicyKeyEditor extends StatelessWidget {
  const PolicyKeyEditor({
    required this.state,
    required this.node,
    required this.onSet,
    required this.onFollow,
    this.onSpread,
    this.canOnline = false,
    this.onPreset,
    super.key,
  });

  /// The member holds `booking.online_settings` (else the online block is read-only).
  final bool canOnline;

  /// Applies an online-booking preset at [node].
  final Future<void> Function(OnlinePreset p)? onPreset;

  final BookingPoliciesState state;
  final PolicyNode node;
  final void Function(PolicyKey key, Object value) onSet;
  final ValueChanged<PolicyKey> onFollow;

  /// "Apply to other branches" with the value in force here (branch nodes only).
  final void Function(PolicyKey key, Object? value)? onSpread;

  String _sourceText(String? source, bool overridden) =>
      policySourceText(state, node, source, overridden);

  @override
  Widget build(BuildContext context) {
    final BookingSettings s = state.settingsAt(node);
    final BookingSettings above = state.settingsAbove(node);
    return ListView(
      padding: const EdgeInsets.all(AppSizes.s16),
      children: <Widget>[
        for (final PolicyKey k in PolicyKey.values)
          if (k.allowedAt(node.level) && !k.isOnline)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.s12),
              child: AppCard(
                child: PolicyKeyRow(
                  key: ValueKey<String>('policy_key_${k.wire}'),
                  keyId: k,
                  value: valueOf(s, k),
                  sourceText: _sourceText(s.from[k], state.overrides(node, k)),
                  ownLevel: node.level,
                  overridden: state.overrides(node, k),
                  aboveHasNoLimit: valueOf(above, k) == null,
                  busy: state.busy,
                  onSet: (Object v) => onSet(k, v),
                  onFollow: () => onFollow(k),
                  onSpread: onSpread == null ? null : () => onSpread!(k, valueOf(s, k)),
                ),
              ),
            ),
        const SizedBox(height: AppSizes.s12),
        OnlineBookingBlock(
          inForce: s,
          above: above,
          sourceText: (PolicyKey k) => _sourceText(s.from[k], state.overrides(node, k)),
          overridden: (PolicyKey k) => state.overrides(node, k),
          level: node.level,
          canEdit: canOnline,
          busy: state.busy,
          onSet: onSet,
          onFollow: onFollow,
          onPreset: onPreset,
          doctors: <OnlineDoctorFit>[
            for (final PolicyNode d in state.doctorsUnder(node))
              OnlineDoctorFit(name: d.name, policy: state.settingsAt(d).policy),
          ],
        ),
      ],
    );
  }

  /// The wire-shaped value of [k] in [s].
  static Object? valueOf(BookingSettings s, PolicyKey k) => policyValueOf(s, k);
}
