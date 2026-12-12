import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/online_booking.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/online_booking_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/policy_key_row.dart';

/// A doctor under the level being edited, with how they book: the preset cards say when a way does not fit.
class OnlineDoctorFit {
  const OnlineDoctorFit({required this.name, required this.policy});
  final String name;
  final BookingPolicy policy;
}

String onlinePresetNameKey(OnlinePreset p) => switch (p) {
  OnlinePreset.request => OnlineBookingStrings.obPresetRequest,
  OnlinePreset.exactTime => OnlineBookingStrings.obPresetExact,
  OnlinePreset.queue => OnlineBookingStrings.obPresetQueue,
  OnlinePreset.day => OnlineBookingStrings.obPresetDay,
  OnlinePreset.walkIn => OnlineBookingStrings.obPresetWalkIn,
};

String onlinePresetDescKey(OnlinePreset p) => switch (p) {
  OnlinePreset.request => OnlineBookingStrings.obPresetRequestDesc,
  OnlinePreset.exactTime => OnlineBookingStrings.obPresetExactDesc,
  OnlinePreset.queue => OnlineBookingStrings.obPresetQueueDesc,
  OnlinePreset.day => OnlineBookingStrings.obPresetDayDesc,
  OnlinePreset.walkIn => OnlineBookingStrings.obPresetWalkInDesc,
};

String onlinePresetSeesKey(OnlinePreset p) => switch (p) {
  OnlinePreset.request => OnlineBookingStrings.obPresetRequestSees,
  OnlinePreset.exactTime => OnlineBookingStrings.obPresetExactSees,
  OnlinePreset.queue => OnlineBookingStrings.obPresetQueueSees,
  OnlinePreset.day => OnlineBookingStrings.obPresetDaySees,
  OnlinePreset.walkIn => OnlineBookingStrings.obPresetWalkInSees,
};

String onlineMisfitKey(OnlineMisfit m) => switch (m) {
  OnlineMisfit.noTimes => OnlineBookingStrings.obMisfitNoTimes,
  OnlineMisfit.needsTime => OnlineBookingStrings.obMisfitNeedsTime,
  OnlineMisfit.walkInOnly => OnlineBookingStrings.obMisfitWalkIn,
};

/// The online keys in the order the block lists them, under short headings.
const List<(String, List<PolicyKey>)> _groups = <(String, List<PolicyKey>)>[
  (
    OnlineBookingStrings.obGroupWay,
    <PolicyKey>[
      PolicyKey.onlineMode,
      PolicyKey.onlinePick,
      PolicyKey.onlineConfirm,
      PolicyKey.onlineWho,
    ],
  ),
  (
    OnlineBookingStrings.obGroupPlaces,
    <PolicyKey>[
      PolicyKey.onlineCap,
      PolicyKey.onlineSharePct,
      PolicyKey.onlineAheadDays,
      PolicyKey.onlineMinNoticeMin,
    ],
  ),
  (
    OnlineBookingStrings.obGroupHolds,
    <PolicyKey>[
      PolicyKey.onlineRequestHold,
      PolicyKey.onlineHoldCounts,
      PolicyKey.onlineHoldMax,
      PolicyKey.onlineHoldExpireMin,
    ],
  ),
  (
    OnlineBookingStrings.obGroupOther,
    <PolicyKey>[PolicyKey.onlineShowPrices, PolicyKey.onlineNoShowLimit],
  ),
  (
    OnlineBookingStrings.obGroupUrgent,
    <PolicyKey>[
      PolicyKey.onlineUrgent,
      PolicyKey.onlineUrgentItem,
      PolicyKey.onlineUrgentCap,
      PolicyKey.onlineUrgentHours,
    ],
  ),
];

/// "Online booking" (specs/024 US8): the five presets as one-tap cards, then every online setting with where
/// its value comes from and "follow the level above", like the other booking rules. Used by Settings › Booking
/// (any level), the doctor's «الحجز والمتابعة» tab and the specialty's online booking dialog. Read-only without
/// `booking.online_settings` ([canEdit]).
class OnlineBookingBlock extends StatelessWidget {
  const OnlineBookingBlock({
    required this.inForce,
    required this.above,
    required this.sourceText,
    required this.overridden,
    required this.level,
    required this.canEdit,
    required this.busy,
    required this.onSet,
    required this.onFollow,
    this.onPreset,
    this.doctors = const <OnlineDoctorFit>[],
    super.key,
  });

  final BookingSettings inForce;

  /// What the level would follow without its own values ("No limit" can be chosen only when it has none).
  final BookingSettings above;
  final String Function(PolicyKey k) sourceText;
  final bool Function(PolicyKey k) overridden;
  final PolicyLevel level;
  final bool canEdit;
  final bool busy;
  final void Function(PolicyKey k, Object v) onSet;
  final void Function(PolicyKey k) onFollow;

  /// Sets the preset's keys at this level in one call; null hides nothing but makes the cards inert.
  final Future<void> Function(OnlinePreset p)? onPreset;

  /// The doctors this level reaches (one for a doctor).
  final List<OnlineDoctorFit> doctors;

  OnlinePreset? get _current => OnlinePreset.of(
    inForce.onlineValue(PolicyKey.onlineMode),
    inForce.onlineValue(PolicyKey.onlinePick),
    inForce.onlineValue(PolicyKey.onlineConfirm),
  );

  List<OnlineDoctorFit> _misfits(OnlinePreset p) => <OnlineDoctorFit>[
    for (final OnlineDoctorFit d in doctors)
      if (!p.fits(d.policy)) d,
  ];

  Future<void> _choose(BuildContext context, OnlinePreset p) async {
    final Future<void> Function(OnlinePreset p)? apply = onPreset;
    if (apply == null || !canEdit || busy) {
      return;
    }
    final List<OnlineDoctorFit> misfits = _misfits(p);
    if (misfits.isEmpty) {
      await apply(p);
      return;
    }
    if (level == PolicyLevel.doctor) {
      // The way does not fit this doctor: say why and offer the ways that do.
      final BookingPolicy policy = misfits.first.policy;
      final OnlineMisfit? why = OnlineFit.of(policy, p.mode, p.pick).reason;
      final OnlinePreset? other = await showAppDialog<OnlinePreset>(
        context,
        builder: (BuildContext c) => AppDialog(
          title: OnlineBookingStrings.obMisfitTitle.tr(),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s12,
            children: <Widget>[
              if (why != null) Text(onlineMisfitKey(why).tr()),
              Text(OnlineBookingStrings.obFitting.tr(), style: c.type.bodyStrong),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (final OnlinePreset f in OnlinePreset.values)
                    if (f.fits(policy))
                      AppButton(
                        key: ValueKey<String>('online_fit_${f.wire}'),
                        label: onlinePresetNameKey(f).tr(),
                        variant: AppButtonVariant.secondary,
                        onPressed: () => Navigator.of(c).pop(f),
                      ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(c).pop(),
            ),
          ],
        ),
      );
      if (other != null) {
        await apply(other);
      }
      return;
    }
    // A wider level: the doctors it does not fit keep a way that fits them; say which.
    final String lines = <String>[
      for (final OnlineDoctorFit d in misfits)
        '• ${d.name}: ${onlinePresetNameKey(OnlineFit.of(d.policy, p.mode, p.pick).preset ?? OnlinePreset.request).tr()}',
    ].join('\n');
    final bool ok = await showAppConfirm(
      context,
      title: OnlineBookingStrings.obMisfitSome.counted(misfits.length),
      body: '${OnlineBookingStrings.obMisfitList.tr()}\n$lines',
      confirmLabel: OnlineBookingStrings.obApply.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (ok) {
      await apply(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final OnlinePreset? current = _current;
    final OnlineFit? fit = level == PolicyLevel.doctor && doctors.length == 1
        ? OnlineFit.of(
            doctors.first.policy,
            inForce.onlineValue(PolicyKey.onlineMode),
            inForce.onlineValue(PolicyKey.onlinePick),
          )
        : null;
    return Column(
      key: const ValueKey<String>('online_booking_block'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(OnlineBookingStrings.obTitle.tr(), style: context.type.subtitle),
        Text(
          OnlineBookingStrings.obIntro.tr(),
          style: context.type.body.copyWith(color: c.textSecondary),
        ),
        if (!canEdit)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusChip(label: OnlineBookingStrings.obReadOnly.tr(), tone: AppTone.info),
          ),
        Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            Expanded(
              child: Text(
                OnlineBookingStrings.obNow.tr(
                  args: <String>[
                    current == null
                        ? OnlineBookingStrings.obOwnMix.tr()
                        : '«${onlinePresetNameKey(current).tr()}»',
                  ],
                ),
                key: const ValueKey<String>('online_now'),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
            ),
            AppStatusChip(
              label: sourceText(PolicyKey.onlineMode),
              tone: overridden(PolicyKey.onlineMode) ? AppTone.info : AppTone.neutral,
            ),
          ],
        ),
        if (fit != null && !fit.fits)
          AppBanner(
            key: const ValueKey<String>('online_misfit'),
            message:
                '${onlineMisfitKey(fit.reason!).tr()} '
                '${OnlineBookingStrings.obFallback.tr(args: <String>[onlinePresetNameKey(fit.preset ?? OnlinePreset.request).tr()])}',
            icon: AppIcons.info,
            fg: c.warning,
            bg: c.surfaceSunken,
          ),
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            for (final OnlinePreset p in OnlinePreset.values)
              _PresetCard(
                key: ValueKey<String>('online_preset_${p.wire}'),
                preset: p,
                selected: current == p,
                misfits: _misfits(p).length,
                single: level == PolicyLevel.doctor,
                onPressed: canEdit && !busy && onPreset != null
                    ? () => unawaited(_choose(context, p))
                    : null,
              ),
          ],
        ),
        for (final (String title, List<PolicyKey> keys) in _groups) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: AppSizes.s8),
            child: Text(title.tr(), style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
          ),
          for (final PolicyKey k in keys)
            AppCard(
              child: PolicyKeyRow(
                key: ValueKey<String>('online_key_${k.wire}'),
                keyId: k,
                value: policyValueOf(inForce, k),
                sourceText: sourceText(k),
                ownLevel: level,
                overridden: overridden(k),
                aboveHasNoLimit: policyValueOf(above, k) == null,
                busy: busy || !canEdit,
                onSet: (Object v) => onSet(k, v),
                onFollow: () => onFollow(k),
              ),
            ),
        ],
      ],
    );
  }
}

/// One preset: its name, one line on what happens, and what the patient sees on the website.
class _PresetCard extends StatelessWidget {
  const _PresetCard({
    required this.preset,
    required this.selected,
    required this.misfits,
    required this.single,
    required this.onPressed,
    super.key,
  });

  final OnlinePreset preset;
  final bool selected;

  /// Doctors of the level the preset does not fit.
  final int misfits;

  /// The level is one doctor.
  final bool single;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String name = onlinePresetNameKey(preset).tr();
    final String desc = onlinePresetDescKey(preset).tr();
    final String sees = OnlineBookingStrings.obPatientSees.tr(
      args: <String>[onlinePresetSeesKey(preset).tr()],
    );
    return SizedBox(
      width: 220,
      child: AppPressable(
        radius: AppSizes.rLg,
        onPressed: onPressed,
        semanticLabel: '$name. $desc. $sees',
        builder: (BuildContext context, PressState s) => AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: const BoxConstraints(minHeight: AppSizes.s48),
          padding: const EdgeInsets.all(AppSizes.s12),
          decoration: BoxDecoration(
            color: selected ? c.primarySoft : (s.hovered ? c.surfaceSunken : c.surface),
            borderRadius: BorderRadius.circular(AppSizes.rLg),
            border: Border.all(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s4,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      name,
                      style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (selected)
                    Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.primary),
                ],
              ),
              Text(desc, style: context.type.caption.copyWith(color: c.textSecondary)),
              Text(sees, style: context.type.caption.copyWith(color: c.textMuted)),
              if (misfits > 0)
                AppStatusChip(
                  label: single
                      ? OnlineBookingStrings.obMisfitTitle.tr()
                      : OnlineBookingStrings.obMisfitSome.counted(misfits),
                  tone: AppTone.warning,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
