import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_hint.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_tree.dart';

/// One row per key allowed at the selected node: its value, where it comes from, and how to change it.
class PolicyKeyEditor extends StatelessWidget {
  const PolicyKeyEditor({
    required this.state,
    required this.node,
    required this.onSet,
    required this.onFollow,
    this.onSpread,
    super.key,
  });

  final BookingPoliciesState state;
  final PolicyNode node;
  final void Function(PolicyKey key, Object value) onSet;
  final ValueChanged<PolicyKey> onFollow;

  /// "Apply to other branches" with the value in force here (branch nodes only).
  final void Function(PolicyKey key, Object? value)? onSpread;

  /// Where the value in force here comes from: "Set here", "From Branch: Nasr City", "From
  /// Institution" or "default".
  String _sourceText(String? source, bool overridden) {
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

  @override
  Widget build(BuildContext context) {
    final BookingSettings s = state.settingsAt(node);
    final BookingSettings above = state.settingsAbove(node);
    return ListView(
      padding: const EdgeInsets.all(AppSizes.s16),
      children: <Widget>[
        for (final PolicyKey k in PolicyKey.values)
          if (k.allowedAt(node.level))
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
                  aboveHasNoLimit: above.periodMax == null,
                  busy: state.busy,
                  onSet: (Object v) => onSet(k, v),
                  onFollow: () => onFollow(k),
                  onSpread: onSpread == null ? null : () => onSpread!(k, valueOf(s, k)),
                ),
              ),
            ),
      ],
    );
  }

  /// The wire-shaped value of [k] in [s].
  static Object? valueOf(BookingSettings s, PolicyKey k) => switch (k) {
    PolicyKey.policy => s.policy.wire,
    PolicyKey.slotMinutes => s.defaultMinutes,
    PolicyKey.periodMax => s.maxPerPeriod,
    PolicyKey.allowOver => s.allowOver,
    PolicyKey.overMax => s.overMax,
    PolicyKey.lateAfterMin => s.lateAfterMin,
    PolicyKey.followUpDays => s.followUpDays,
    PolicyKey.queueRule => s.queueRule.value,
    PolicyKey.walkInsBetween => s.walkInsBetween,
    PolicyKey.workMode => s.workMode,
    PolicyKey.waitLimitMin => s.waitLimitMin,
    PolicyKey.estimateTimes => s.estimateTimes,
    PolicyKey.walkInCutoffMin => s.walkInCutoffMin,
    PolicyKey.confirmBookings => s.confirmBookings.wire,
    PolicyKey.attendanceCheck => s.attendanceCheck,
  };
}

/// One rule: its label and help, where its value comes from, its editor and "go back to following". Used by
/// Settings › Booking policies and by the doctor's «الحجز والمتابعة» tab.
class PolicyKeyRow extends StatelessWidget {
  const PolicyKeyRow({
    required this.keyId,
    required this.value,
    required this.sourceText,
    required this.ownLevel,
    required this.overridden,
    required this.aboveHasNoLimit,
    required this.busy,
    required this.onSet,
    required this.onFollow,
    this.onSpread,
    super.key,
  });

  final PolicyKey keyId;
  final Object? value;

  /// Where the value in force comes from, in words.
  final String sourceText;
  final PolicyLevel ownLevel;
  final bool overridden;

  /// Following the level above gives "no limit" per period (so "No limit" can be chosen here).
  final bool aboveHasNoLimit;
  final bool busy;
  final ValueChanged<Object> onSet;
  final VoidCallback onFollow;
  final VoidCallback? onSpread;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String tag = sourceText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppInfoLabel(
                  label: policyKeyLabelKey(keyId).tr(),
                  help: policyKeyInfoKey(keyId).tr(),
                  description: policyKeyDescKey(keyId).tr(),
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ),
            AppStatusChip(label: tag, tone: overridden ? AppTone.info : AppTone.neutral),
          ],
        ),
        const SizedBox(height: AppSizes.s8),
        _editor(context),
        if (overridden || onSpread != null)
          Wrap(
            spacing: AppSizes.s8,
            children: <Widget>[
              if (overridden)
                AppButton(
                  key: ValueKey<String>('follow_${keyId.wire}'),
                  // The institution has no level above: its own value goes back to the default.
                  label:
                      (ownLevel == PolicyLevel.institution
                              ? BookingPolicyStrings.bpBackToDefault
                              : BookingPolicyStrings.bpFollow)
                          .tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: busy ? null : onFollow,
                ),
              if (onSpread != null)
                AppButton(
                  key: ValueKey<String>('spread_${keyId.wire}'),
                  label: BookingPolicyStrings.bpSpreadAction.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: busy ? null : onSpread,
                ),
            ],
          ),
      ],
    );
  }

  Widget _editor(BuildContext context) {
    switch (keyId) {
      case PolicyKey.policy:
        return _enum(<String, String>{
          'fixed_time': BookingPolicyStrings.bpPolicyFixed,
          'mixed': BookingPolicyStrings.bpPolicyMixed,
          'period': BookingPolicyStrings.bpPolicyPeriod,
          'booking_order': BookingPolicyStrings.bpPolicyOrder,
          'walk_in': BookingPolicyStrings.bpPolicyWalkIn,
        });
      case PolicyKey.queueRule:
        return _enum(<String, String>{
          'first_due': BookingPolicyStrings.bpQueueFirstDue,
          'booked_when_due': BookingPolicyStrings.bpQueueBookedWhenDue,
          'booked_always': BookingPolicyStrings.bpQueueBookedAlways,
        });
      case PolicyKey.workMode:
        return _enum(<String, String>{
          'reception_all': BookingPolicyStrings.bpWorkReception,
          'doctor_records': BookingPolicyStrings.bpWorkDoctor,
        });
      case PolicyKey.confirmBookings:
        return _enum(<String, String>{
          'day_before': BookingPolicyStrings.bpConfirmDayBefore,
          'same_day': BookingPolicyStrings.bpConfirmSameDay,
          'none': BookingPolicyStrings.bpConfirmNone,
        });
      case PolicyKey.allowOver:
      case PolicyKey.walkInsBetween:
      case PolicyKey.estimateTimes:
      case PolicyKey.attendanceCheck:
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Switch(
            key: ValueKey<String>('switch_${keyId.wire}'),
            value: value == true,
            onChanged: busy ? null : (bool v) => onSet(v),
          ),
        );
      case PolicyKey.periodMax:
        // "No limit" is stored as "follow the level above" (the server takes no explicit empty
        // value), so it can be chosen only when the level above has no limit itself.
        return Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            Expanded(child: _stepper(1, 500, 1, fallback: 10)),
            AppChip(
              key: const ValueKey<String>('period_no_limit'),
              label: BookingPolicyStrings.bpNoLimit.tr(),
              selected: value == null,
              onPressed: busy || !overridden || !aboveHasNoLimit ? null : onFollow,
            ),
            AppHint(BookingPolicyStrings.bpNoLimitHelp.tr()),
          ],
        );
      case PolicyKey.slotMinutes:
        return _stepper(5, 480, 5);
      case PolicyKey.overMax:
        return _stepper(1, 50, 1);
      case PolicyKey.lateAfterMin:
        return _stepper(0, 240, 5);
      case PolicyKey.followUpDays:
        return _stepper(0, 365, 1);
      case PolicyKey.waitLimitMin:
        return _stepper(5, 180, 5);
      case PolicyKey.walkInCutoffMin:
        return _stepper(0, 240, 5);
    }
  }

  Widget _enum(Map<String, String> options) {
    return AppSegmented<String>(
      segments: <AppSegment<String>>[
        for (final MapEntry<String, String> e in options.entries)
          AppSegment<String>(value: e.key, label: e.value.tr()),
      ],
      value: options.containsKey(value) ? value! as String : options.keys.first,
      onChanged: (String v) {
        if (!busy && v != value) {
          onSet(v);
        }
      },
    );
  }

  Widget _stepper(int min, int max, int step, {int fallback = 0}) {
    final int current = value is int ? value! as int : fallback;
    return Builder(
      builder: (BuildContext context) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppIconButton(
              key: ValueKey<String>('minus_${keyId.wire}'),
              icon: AppIcons.minus,
              tooltip: '-',
              onPressed: busy || current - step < min ? null : () => onSet(current - step),
            ),
            SizedBox(
              width: 72,
              child: Text(
                value is int ? '$current' : '—',
                textAlign: TextAlign.center,
                style: context.type.subtitle,
              ),
            ),
            AppIconButton(
              key: ValueKey<String>('plus_${keyId.wire}'),
              icon: AppIcons.add,
              tooltip: '+',
              onPressed: busy || current + step > max ? null : () => onSet(current + step),
            ),
          ],
        );
      },
    );
  }
}
