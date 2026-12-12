import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/widgets/extra_reason_picker.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/conflicts/presentation/manager/conflict_cubit.dart';

/// Opens the conflict sheet for [cubit]'s conflict. [cancelReasons] are the clinic's cancel reasons.
Future<void> showConflictSheet(
  BuildContext context, {
  required ConflictCubit cubit,
  required List<Reason> cancelReasons,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext c) => BlocProvider<ConflictCubit>.value(
      value: cubit,
      child: ConflictSheet(cancelReasons: cancelReasons),
    ),
  );
}

/// One conflict: who booked what, and the fixes. The suggested fix comes first (one tap).
class ConflictSheet extends StatelessWidget {
  const ConflictSheet({required this.cancelReasons, super.key});

  final List<Reason> cancelReasons;

  static String kindTitle(BookingConflict c) => switch (c.kind) {
    ConflictKind.timeClash => BookingStrings.conflictTimeClash.tr(),
    ConflictKind.sameNumber => BookingStrings.conflictSameNumber.tr(
      args: <String>['${c.detail['booking_no'] ?? ''}'],
    ),
    ConflictKind.overLimit => BookingStrings.conflictOverLimit.tr(
      args: <String>['${c.detail['count'] ?? ''}', '${c.detail['max'] ?? ''}'],
    ),
    ConflictKind.patientTwice => BookingStrings.conflictPatientTwice.tr(),
    ConflictKind.periodGone => BookingStrings.conflictPeriodGone.tr(),
  };

  static String _clock(int m) =>
      TimeInput.clock(m, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  /// Who gets the fix: the booking made last (the first in the list when no time is known).
  static ConflictBooking? subject(List<ConflictBooking> bs) {
    if (bs.isEmpty) {
      return null;
    }
    ConflictBooking pick = bs.last;
    DateTime? best;
    for (final ConflictBooking b in bs) {
      final DateTime? t = b.origin.createdAt;
      if (t != null && (best == null || t.isAfter(best))) {
        best = t;
        pick = b;
      }
    }
    return pick;
  }

  @override
  Widget build(BuildContext context) {
    final ConflictCubit cubit = context.read<ConflictCubit>();
    final AppColors c = context.colors;
    return BlocConsumer<ConflictCubit, ConflictState>(
      listenWhen: (ConflictState a, ConflictState b) => !a.resolved && b.resolved,
      listener: (BuildContext context, ConflictState s) {
        if (s.tellPatientNo != null) {
          AppToast.show(
            context,
            message: BookingStrings.bookingTellPatient.tr(args: <String>['${s.tellPatientNo}']),
          );
        }
        Navigator.of(context).maybePop();
      },
      builder: (BuildContext context, ConflictState s) {
        final BookingConflict? conflict = s.conflict;
        final ConflictBooking? target = subject(s.bookings);
        final ConflictFix suggested = cubit.suggestion;
        final List<ConflictFix> fixes = <ConflictFix>[
          suggested,
          for (final ConflictFix f in ConflictFix.values)
            if (f != suggested && (f != ConflictFix.keepBoth || cubit.canKeepBoth)) f,
        ];
        return AppSideSheet(
          title: conflict == null ? BookingStrings.conflictTitle.tr() : kindTitle(conflict),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: () => Navigator.of(context).maybePop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ConflictBooking b in s.bookings) _BookingRow(booking: b),
              if (s.failure != null) ...<Widget>[
                const SizedBox(height: AppSizes.s12),
                AppStatusChip(label: s.failure!.messageKey.tr(), tone: AppTone.danger),
              ],
              const SizedBox(height: AppSizes.s16),
              for (final ConflictFix f in fixes) ...<Widget>[
                if (f == suggested)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
                    child: Text(
                      BookingStrings.conflictSuggested.tr(),
                      style: context.type.caption.copyWith(color: c.textSecondary),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                  child: AppButton(
                    key: ValueKey<String>('conflict_fix_${f.name}'),
                    label: _label(f),
                    expand: true,
                    isLoading: s.busy,
                    variant: f == suggested
                        ? AppButtonVariant.primary
                        : f == ConflictFix.cancel
                        ? AppButtonVariant.danger
                        : AppButtonVariant.secondary,
                    onPressed:
                        s.busy ||
                            target == null ||
                            (f == ConflictFix.move && cubit.suggestedTarget == null)
                        ? null
                        : () => _apply(context, cubit, f, target),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _label(ConflictFix f) => switch (f) {
    ConflictFix.nextNumber => BookingStrings.conflictNextNumber.tr(),
    ConflictFix.move => BookingStrings.conflictMove.tr(),
    ConflictFix.cancel => BookingStrings.conflictCancel.tr(),
    ConflictFix.keepBoth => BookingStrings.conflictKeepBoth.tr(),
  };

  Future<void> _apply(
    BuildContext context,
    ConflictCubit cubit,
    ConflictFix f,
    ConflictBooking target,
  ) async {
    final String id = target.appointment.id;
    switch (f) {
      case ConflictFix.nextNumber:
        await cubit.giveNextNumber(id);
      case ConflictFix.move:
        final PeriodTarget? t = cubit.suggestedTarget;
        if (t != null) {
          await cubit.move(id, t.id);
        }
      case ConflictFix.cancel:
        final PickedReason? r = await pickReason(
          context,
          title: BookingStrings.cancelTitle.tr(),
          reasons: cancelReasons,
          list: 'cancel',
        );
        if (r != null) {
          await cubit.cancel(id, r.code, reasonText: r.text);
        }
      case ConflictFix.keepBoth:
        final ExtraReason? r = await showExtraReasonDialog(context);
        if (r != null) {
          await cubit.keepBoth(id, reasonCode: r.code, reasonText: r.text);
        }
    }
  }
}

class _BookingRow extends StatelessWidget {
  const _BookingRow({required this.booking});

  final ConflictBooking booking;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppointmentEntity a = booking.appointment;
    final BookingOrigin o = booking.origin;
    final String lang = context.locale.languageCode;
    final String when = a.startsMin == null ? '' : ConflictSheet._clock(a.startsMin!);
    final String by = o.createdAt == null
        ? ''
        : BookingStrings.conflictBookedBy.tr(
            args: <String>[
              o.createdBy ?? o.deviceId ?? '',
              AppFormat.dateNumeric(o.createdAt!.toLocal()),
              AppFormat.time(o.createdAt!.toLocal(), lang),
            ],
          );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            <String>[
              a.patientName ?? '',
              if (when.isNotEmpty) when,
              if (a.bookingNo != null) '#${a.bookingNo}',
            ].join(' · '),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          if (by.isNotEmpty) Text(by, style: context.type.caption.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}
