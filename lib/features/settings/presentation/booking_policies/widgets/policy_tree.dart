import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';

/// The translation key naming a level.
String policyLevelKey(PolicyLevel l) => switch (l) {
  PolicyLevel.institution => BookingPolicyStrings.bpInstitution,
  PolicyLevel.branch => BookingPolicyStrings.bpBranch,
  PolicyLevel.department => BookingPolicyStrings.bpDepartment,
  PolicyLevel.doctor => BookingPolicyStrings.bpDoctor,
};

/// The translation key naming a policy key.
String policyKeyLabelKey(PolicyKey k) => switch (k) {
  PolicyKey.policy => BookingPolicyStrings.bpKeyPolicy,
  PolicyKey.slotMinutes => BookingPolicyStrings.bpKeySlot,
  PolicyKey.periodMax => BookingPolicyStrings.bpKeyPeriodMax,
  PolicyKey.allowOver => BookingPolicyStrings.bpKeyAllowOver,
  PolicyKey.overMax => BookingPolicyStrings.bpKeyOverMax,
  PolicyKey.lateAfterMin => BookingPolicyStrings.bpKeyLate,
  PolicyKey.followUpDays => BookingPolicyStrings.bpKeyFollowUp,
  PolicyKey.queueRule => BookingPolicyStrings.bpKeyQueueRule,
  PolicyKey.walkInsBetween => BookingPolicyStrings.bpKeyWalkInsBetween,
  PolicyKey.workMode => BookingPolicyStrings.bpKeyWorkMode,
  PolicyKey.waitLimitMin => BookingPolicyStrings.bpKeyWaitLimit,
};

/// The translation key of the explanation behind a policy key's info icon.
String policyKeyInfoKey(PolicyKey k) => switch (k) {
  PolicyKey.policy => BookingPolicyStrings.bpInfoPolicy,
  PolicyKey.slotMinutes => BookingPolicyStrings.bpInfoSlot,
  PolicyKey.periodMax => BookingPolicyStrings.bpInfoPeriodMax,
  PolicyKey.allowOver => BookingPolicyStrings.bpInfoAllowOver,
  PolicyKey.overMax => BookingPolicyStrings.bpInfoOverMax,
  PolicyKey.lateAfterMin => BookingPolicyStrings.bpInfoLate,
  PolicyKey.followUpDays => BookingPolicyStrings.bpInfoFollowUp,
  PolicyKey.queueRule => BookingPolicyStrings.bpInfoQueueRule,
  PolicyKey.walkInsBetween => BookingPolicyStrings.bpInfoWalkIns,
  PolicyKey.workMode => BookingPolicyStrings.bpInfoWorkMode,
  PolicyKey.waitLimitMin => BookingPolicyStrings.bpInfoWaitLimit,
};

/// Institution → Branch → Department → Doctor. Each node lists the keys it overrides.
class PolicyTree extends StatelessWidget {
  const PolicyTree({required this.state, required this.onSelect, super.key});

  final BookingPoliciesState state;
  final ValueChanged<PolicyNode> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return ListView(
      padding: const EdgeInsets.all(AppSizes.s8),
      children: <Widget>[
        for (final PolicyNode n in state.nodes)
          _NodeTile(
            node: n,
            depth: _depth(n.level),
            selected: state.selected?.key == n.key,
            overridden: <PolicyKey>[
              for (final PolicyKey k in PolicyKey.values)
                if (state.overrides(n, k)) k,
            ],
            colors: c,
            onTap: () => onSelect(n),
          ),
      ],
    );
  }

  static int _depth(PolicyLevel l) => switch (l) {
    PolicyLevel.institution => 0,
    PolicyLevel.branch => 1,
    PolicyLevel.department => 2,
    PolicyLevel.doctor => 3,
  };
}

class _NodeTile extends StatelessWidget {
  const _NodeTile({
    required this.node,
    required this.depth,
    required this.selected,
    required this.overridden,
    required this.colors,
    required this.onTap,
  });

  final PolicyNode node;
  final int depth;
  final bool selected;
  final List<PolicyKey> overridden;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String name = node.level == PolicyLevel.institution
        ? policyLevelKey(node.level).tr()
        : node.name;
    final String tags = overridden
        .map(
          (PolicyKey k) =>
              '${BookingPolicyStrings.bpFrom.tr(args: <String>[policyLevelKey(node.level).tr()])}'
              ' · ${policyKeyLabelKey(k).tr()}',
        )
        .join('\n');
    return Padding(
      padding: EdgeInsetsDirectional.only(start: depth * AppSizes.s12, bottom: AppSizes.s4),
      child: AppPressable(
        key: ValueKey<String>('policy_node_${node.key}'),
        onPressed: onTap,
        semanticLabel: name,
        builder: (BuildContext context, PressState s) {
          return Container(
            padding: const EdgeInsets.all(AppSizes.s8),
            decoration: BoxDecoration(
              color: selected ? colors.primarySoft : null,
              borderRadius: BorderRadius.circular(AppSizes.r8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: context.type.label.copyWith(color: colors.textPrimary)),
                if (tags.isNotEmpty)
                  Text(tags, style: context.type.caption.copyWith(color: colors.textSecondary)),
              ],
            ),
          );
        },
      ),
    );
  }
}
