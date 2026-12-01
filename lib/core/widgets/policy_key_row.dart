import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_hint.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/online_urgent_editors.dart';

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
  PolicyKey.onlineMode => BookingPolicyStrings.bpKeyOnlineMode,
  PolicyKey.onlinePick => BookingPolicyStrings.bpKeyOnlinePick,
  PolicyKey.onlineCap => BookingPolicyStrings.bpKeyOnlineCap,
  PolicyKey.onlineSharePct => BookingPolicyStrings.bpKeyOnlineShare,
  PolicyKey.onlineConfirm => BookingPolicyStrings.bpKeyOnlineConfirm,
  PolicyKey.onlineAheadDays => BookingPolicyStrings.bpKeyOnlineAhead,
  PolicyKey.onlineMinNoticeMin => BookingPolicyStrings.bpKeyOnlineNotice,
  PolicyKey.onlineWho => BookingPolicyStrings.bpKeyOnlineWho,
  PolicyKey.onlineShowPrices => BookingPolicyStrings.bpKeyOnlinePrices,
  PolicyKey.onlineRequestHold => BookingPolicyStrings.bpKeyOnlineHold,
  PolicyKey.onlineHoldCounts => BookingPolicyStrings.bpKeyOnlineHoldCounts,
  PolicyKey.onlineHoldMax => BookingPolicyStrings.bpKeyOnlineHoldMax,
  PolicyKey.onlineHoldExpireMin => BookingPolicyStrings.bpKeyOnlineHoldExpire,
  PolicyKey.onlineNoShowLimit => BookingPolicyStrings.bpKeyOnlineNoShow,
  PolicyKey.onlineUrgent => BookingPolicyStrings.bpKeyOnlineUrgent,
  PolicyKey.onlineUrgentItem => BookingPolicyStrings.bpKeyOnlineUrgentItem,
  PolicyKey.onlineUrgentCap => BookingPolicyStrings.bpKeyOnlineUrgentCap,
  PolicyKey.onlineUrgentHours => BookingPolicyStrings.bpKeyOnlineUrgentHours,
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
  PolicyKey.onlineMode => BookingPolicyStrings.bpInfoOnlineMode,
  PolicyKey.onlinePick => BookingPolicyStrings.bpInfoOnlinePick,
  PolicyKey.onlineCap => BookingPolicyStrings.bpInfoOnlineCap,
  PolicyKey.onlineSharePct => BookingPolicyStrings.bpInfoOnlineShare,
  PolicyKey.onlineConfirm => BookingPolicyStrings.bpInfoOnlineConfirm,
  PolicyKey.onlineAheadDays => BookingPolicyStrings.bpInfoOnlineAhead,
  PolicyKey.onlineMinNoticeMin => BookingPolicyStrings.bpInfoOnlineNotice,
  PolicyKey.onlineWho => BookingPolicyStrings.bpInfoOnlineWho,
  PolicyKey.onlineShowPrices => BookingPolicyStrings.bpInfoOnlinePrices,
  PolicyKey.onlineRequestHold => BookingPolicyStrings.bpInfoOnlineHold,
  PolicyKey.onlineHoldCounts => BookingPolicyStrings.bpInfoOnlineHoldCounts,
  PolicyKey.onlineHoldMax => BookingPolicyStrings.bpInfoOnlineHoldMax,
  PolicyKey.onlineHoldExpireMin => BookingPolicyStrings.bpInfoOnlineHoldExpire,
  PolicyKey.onlineNoShowLimit => BookingPolicyStrings.bpInfoOnlineNoShow,
  PolicyKey.onlineUrgent => BookingPolicyStrings.bpInfoOnlineUrgent,
  PolicyKey.onlineUrgentItem => BookingPolicyStrings.bpInfoOnlineUrgentItem,
  PolicyKey.onlineUrgentCap => BookingPolicyStrings.bpInfoOnlineUrgentCap,
  PolicyKey.onlineUrgentHours => BookingPolicyStrings.bpInfoOnlineUrgentHours,
};

/// The short line under each rule: where the app uses it.
String policyKeyDescKey(PolicyKey k) => k.isOnline
    ? BookingPolicyStrings.bpDescOnline
    : switch (k) {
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
        _ => BookingPolicyStrings.bpDescOnline,
      };

/// The wire-shaped value of [k] in [s].
Object? policyValueOf(BookingSettings s, PolicyKey k) => switch (k) {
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
  _ => s.onlineValue(k),
};

/// The words an online key's choices are shown with.
Map<String, String> onlineChoiceKeys(PolicyKey k) => switch (k) {
  PolicyKey.onlineMode => const <String, String>{
    'off': BookingPolicyStrings.bpOnlineModeOff,
    'request': BookingPolicyStrings.bpOnlineModeRequest,
    'instant': BookingPolicyStrings.bpOnlineModeInstant,
  },
  PolicyKey.onlinePick => const <String, String>{
    'day': BookingPolicyStrings.bpOnlinePickDay,
    'day_period': BookingPolicyStrings.bpOnlinePickDayPeriod,
    'exact_time': BookingPolicyStrings.bpOnlinePickExact,
    'queue_number': BookingPolicyStrings.bpOnlinePickNumber,
  },
  PolicyKey.onlineConfirm => const <String, String>{
    'reception': BookingPolicyStrings.bpOnlineConfirmReception,
    'instant': BookingPolicyStrings.bpOnlineConfirmInstant,
    'wa_code': BookingPolicyStrings.bpOnlineConfirmCode,
  },
  PolicyKey.onlineWho => const <String, String>{
    'all': BookingPolicyStrings.bpOnlineWhoAll,
    'new': BookingPolicyStrings.bpOnlineWhoNew,
    'existing': BookingPolicyStrings.bpOnlineWhoExisting,
  },
  PolicyKey.onlineHoldCounts => const <String, String>{
    'capacity': BookingPolicyStrings.bpHoldCountsCapacity,
    'online_share': BookingPolicyStrings.bpHoldCountsShare,
    'outside': BookingPolicyStrings.bpHoldCountsOutside,
  },
  _ => const <String, String>{},
};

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
      case PolicyKey.onlineMode:
      case PolicyKey.onlinePick:
      case PolicyKey.onlineConfirm:
      case PolicyKey.onlineWho:
      case PolicyKey.onlineHoldCounts:
        return _enum(onlineChoiceKeys(keyId));
      case PolicyKey.allowOver:
      case PolicyKey.walkInsBetween:
      case PolicyKey.estimateTimes:
      case PolicyKey.attendanceCheck:
      case PolicyKey.onlineShowPrices:
      case PolicyKey.onlineRequestHold:
      case PolicyKey.onlineUrgent:
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Switch(
            key: ValueKey<String>('switch_${keyId.wire}'),
            value: value == true,
            onChanged: busy ? null : (bool v) => onSet(v),
          ),
        );
      case PolicyKey.periodMax:
        return _orNoLimit(1, 500, 1, 10, 'period_no_limit');
      case PolicyKey.onlineCap:
        return _orNoLimit(1, 500, 1, 5, 'no_limit_${keyId.wire}');
      case PolicyKey.onlineHoldMax:
        return _orNoLimit(1, 500, 1, 3, 'no_limit_${keyId.wire}');
      case PolicyKey.onlineSharePct:
        return _stepper(0, 100, 5);
      case PolicyKey.onlineAheadDays:
        return _stepper(1, 90, 1);
      case PolicyKey.onlineMinNoticeMin:
        return _stepper(0, 10080, 30);
      case PolicyKey.onlineHoldExpireMin:
        return _stepper(15, 10080, 60);
      case PolicyKey.onlineNoShowLimit:
        return _stepper(0, 20, 1);
      case PolicyKey.onlineUrgentCap:
        return _stepper(1, 50, 1);
      case PolicyKey.onlineUrgentItem:
        return UrgentItemEditor(value: value, busy: busy, onSet: onSet);
      case PolicyKey.onlineUrgentHours:
        return UrgentHoursEditor(
          value: value,
          busy: busy,
          canClear: overridden && aboveHasNoLimit,
          onSet: onSet,
          onClear: onFollow,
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

  /// A count, or "No limit". "No limit" is stored as "follow the level above" (the server takes no explicit
  /// empty value), so it can be chosen only when the level above has no limit itself.
  Widget _orNoLimit(int min, int max, int step, int fallback, String chipKey) {
    return Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        Expanded(child: _stepper(min, max, step, fallback: fallback)),
        AppChip(
          key: ValueKey<String>(chipKey),
          label: BookingPolicyStrings.bpNoLimit.tr(),
          selected: value == null,
          onPressed: busy || !overridden || !aboveHasNoLimit ? null : onFollow,
        ),
        AppHint(BookingPolicyStrings.bpNoLimitHelp.tr()),
      ],
    );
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
