import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

/// Says whether the visit is new or a follow-up and why (specs/visit-flow §3); shared by booking and walk-in.
class VisitAdviceCard extends StatelessWidget {
  const VisitAdviceCard({
    required this.advice,
    required this.doctorName,
    required this.today,
    required this.chosen,
    this.opensWith,
    this.keyPrefix = 'book',
    super.key,
  });

  final VisitAdvice advice;
  final String doctorName;
  final DateTime? today;

  /// What reception picked; a note shows when it differs from the advice.
  final AppointmentKind chosen;

  /// The entry service line ("Opens with …"); hidden when null.
  final String? opensWith;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final VisitAdvice a = advice;
    final LastVisit? last = a.last;
    final String lastDate = last == null ? '' : AppFormat.date(last.date, lang);
    final String ago = last == null || today == null
        ? ''
        : TimeStrings.unitDay.counted(today!.difference(last.date).inDays);
    final String until = a.until == null ? '' : AppFormat.date(a.until!, lang);
    final String reason = switch (a.reason) {
      AdviceReason.firstVisit => BookingStrings.reasonFirst.tr(args: <String>[doctorName]),
      AdviceReason.noFollowUps => BookingStrings.reasonNoFollowUps.tr(
        args: <String>[doctorName, lastDate, ago],
      ),
      AdviceReason.withinFollowUp => BookingStrings.reasonWithin.tr(
        args: <String>[doctorName, lastDate, ago, until],
      ),
      AdviceReason.followUpEnded => BookingStrings.reasonEnded.tr(
        args: <String>[doctorName, lastDate, ago, until],
      ),
      AdviceReason.doctorGaveNone => BookingStrings.reasonDoctorGaveNone.tr(
        args: <String>[doctorName, lastDate, ago],
      ),
      AdviceReason.freeUsedUp => BookingStrings.reasonFreeUsedUp.tr(
        args: <String>[doctorName, lastDate, ago, until],
      ),
    };
    final String verdict = a.kind == AppointmentKind.followUp
        ? (a.free
                  ? BookingStrings.adviceFree
                  : a.fee == FollowUpFee.full
                  ? BookingStrings.adviceFull
                  : BookingStrings.advicePaid)
              .tr()
        : BookingStrings.adviceNew.tr();
    return Container(
      key: ValueKey<String>('${keyPrefix}_advice'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          AppStatusChip(
            label: verdict,
            tone: a.kind == AppointmentKind.followUp ? AppTone.success : AppTone.info,
          ),
          Text(reason, style: context.type.body.copyWith(color: c.textPrimary)),
          if (opensWith != null)
            Text(opensWith!, style: context.type.caption.copyWith(color: c.textSecondary)),
          if (chosen != a.kind)
            Text(
              BookingStrings.adviceChanged.tr(),
              key: ValueKey<String>('${keyPrefix}_advice_changed'),
              style: context.type.caption.copyWith(color: c.warning),
            ),
        ],
      ),
    );
  }
}
