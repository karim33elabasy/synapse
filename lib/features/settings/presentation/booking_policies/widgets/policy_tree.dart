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
  PolicyKey.estimateTimes => BookingPolicyStrings.bpKeyEstimate,
  PolicyKey.walkInCutoffMin => BookingPolicyStrings.bpKeyCutoff,
  PolicyKey.confirmBookings => BookingPolicyStrings.bpKeyConfirm,
  PolicyKey.attendanceCheck => BookingPolicyStrings.bpKeyAttendance,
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
  PolicyKey.estimateTimes => BookingPolicyStrings.bpInfoEstimate,
  PolicyKey.walkInCutoffMin => BookingPolicyStrings.bpInfoCutoff,
  PolicyKey.confirmBookings => BookingPolicyStrings.bpInfoConfirm,
  PolicyKey.attendanceCheck => BookingPolicyStrings.bpInfoAttendance,
};

/// The short line under each rule: where the app uses it.
String policyKeyDescKey(PolicyKey k) => switch (k) {
  PolicyKey.policy => BookingPolicyStrings.bpDescPolicy,
  PolicyKey.slotMinutes => BookingPolicyStrings.bpDescSlot,
  PolicyKey.periodMax => BookingPolicyStrings.bpDescPeriodMax,
  PolicyKey.allowOver => BookingPolicyStrings.bpDescAllowOver,
  PolicyKey.overMax => BookingPolicyStrings.bpDescOverMax,
  PolicyKey.lateAfterMin => BookingPolicyStrings.bpDescLate,
  PolicyKey.followUpDays => BookingPolicyStrings.bpDescFollowUp,
  PolicyKey.queueRule => BookingPolicyStrings.bpDescQueueRule,
  PolicyKey.walkInsBetween => BookingPolicyStrings.bpDescWalkIns,
  PolicyKey.workMode => BookingPolicyStrings.bpDescWorkMode,
  PolicyKey.waitLimitMin => BookingPolicyStrings.bpDescWaitLimit,
  PolicyKey.estimateTimes => BookingPolicyStrings.bpDescEstimate,
  PolicyKey.walkInCutoffMin => BookingPolicyStrings.bpDescCutoff,
  PolicyKey.confirmBookings => BookingPolicyStrings.bpDescConfirm,
  PolicyKey.attendanceCheck => BookingPolicyStrings.bpDescAttendance,
};

/// Institution, then the branches, then each department with its doctors, then the doctors with no
/// department. Each node lists the keys it sets itself.
class PolicyTree extends StatelessWidget {
  const PolicyTree({required this.state, required this.onSelect, super.key});

  final BookingPoliciesState state;
  final ValueChanged<PolicyNode> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Set<String> departments = <String>{
      for (final PolicyNode n in state.nodes)
        if (n.level == PolicyLevel.department) n.key,
    };
    bool underDepartment(PolicyNode n) =>
        n.level == PolicyLevel.doctor && departments.contains(n.parentKey);
    final List<Widget> children = <Widget>[];
    String? group;
    for (final PolicyNode n in state.nodes) {
      // Group headings (not for a branch manager, whose tree is only their branches).
      final String? g = state.scoped
          ? null
          : switch (n.level) {
              PolicyLevel.institution => null,
              PolicyLevel.branch => BookingPolicyStrings.bpGroupBranches,
              PolicyLevel.department => BookingPolicyStrings.bpGroupDepartments,
              PolicyLevel.doctor =>
                underDepartment(n)
                    ? BookingPolicyStrings.bpGroupDepartments
                    : BookingPolicyStrings.bpGroupNoDepartment,
            };
      if (g != null && g != group) {
        children.add(
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSizes.s8,
              AppSizes.s12,
              AppSizes.s8,
              AppSizes.s4,
            ),
            child: Text(g.tr(), style: context.type.caption.copyWith(color: c.textMuted)),
          ),
        );
      }
      group = g ?? group;
      children.add(
        _NodeTile(
          node: n,
          depth: _depth(n, state.scoped, underDepartment(n)),
          selected: state.selected?.key == n.key,
          overridden: <PolicyKey>[
            for (final PolicyKey k in PolicyKey.values)
              if (state.overrides(n, k)) k,
          ],
          colors: c,
          onTap: () => onSelect(n),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.all(AppSizes.s8), children: children);
  }

  static int _depth(PolicyNode n, bool scoped, bool underDepartment) {
    if (scoped) {
      return n.level == PolicyLevel.doctor ? 1 : 0;
    }
    return switch (n.level) {
      PolicyLevel.institution => 0,
      PolicyLevel.branch || PolicyLevel.department => 1,
      PolicyLevel.doctor => underDepartment ? 2 : 1,
    };
  }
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
    final String tags = overridden.isEmpty
        ? ''
        : BookingPolicyStrings.bpOwnKeys.tr(
            args: <String>[overridden.map((PolicyKey k) => policyKeyLabelKey(k).tr()).join(', ')],
          );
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
              borderRadius: BorderRadius.circular(AppSizes.rMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  node.level == PolicyLevel.institution
                      ? name
                      : '$name · ${policyLevelKey(node.level).tr()}',
                  style: context.type.label.copyWith(color: colors.textPrimary),
                ),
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
