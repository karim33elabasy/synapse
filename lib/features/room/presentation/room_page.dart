import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/room_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/my_statement_button.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/presentation/widgets/call_bar.dart';
import 'package:synapse/features/room/domain/room_view.dart';
import 'package:synapse/features/room/presentation/manager/room_cubit.dart';
import 'package:synapse/features/treatment_plans/data/lab_cases.dart';
import 'package:synapse/features/treatment_plans/presentation/lab_cases_list.dart';

/// The doctor's room screen: large type, one big button. No booking, no money, no other doctors.
class RoomPage extends StatelessWidget {
  const RoomPage({this.linked = true, this.labCases, this.today, super.key});

  /// `false` when the signed-in member has no linked doctor.
  final bool linked;

  /// specs/031 F-08: the lab cases (the doctor's, or everyone's when not linked); null hides them.
  final Stream<List<LabCase>>? labCases;
  final DateTime? today;

  Widget _labs() {
    final Stream<List<LabCase>>? cases = labCases;
    if (cases == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16),
      child: LabCasesList(cases: cases, today: today ?? DateTime.now()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    if (!linked) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: labCases == null
            ? AppEmptyState(icon: Icons.link_off, title: RoomStrings.roomNotLinked.tr())
            : ListView(
                padding: const EdgeInsetsDirectional.all(AppSizes.s24),
                children: <Widget>[
                  AppEmptyState(icon: Icons.link_off, title: RoomStrings.roomNotLinked.tr()),
                  _labs(),
                ],
              ),
      );
    }
    return Scaffold(
      backgroundColor: c.canvas,
      body: MultiBlocListener(
        listeners: <BlocListener<RoomCubit, RoomState>>[
          BlocListener<RoomCubit, RoomState>(
            listenWhen: (RoomState a, RoomState b) => a.sentSeq != b.sentSeq,
            listener: (BuildContext context, RoomState s) =>
                AppToast.show(context, message: RoomStrings.roomReadySent.tr()),
          ),
          BlocListener<RoomCubit, RoomState>(
            listenWhen: (RoomState a, RoomState b) => a.noticeSeq != b.noticeSeq,
            listener: _onNotice,
          ),
          // Who is being called or sent in goes on the call bar, as on the Desk and the Queue.
          BlocListener<RoomCubit, RoomState>(
            listenWhen: (RoomState a, RoomState b) => a.sentInSeq != b.sentInSeq,
            listener: (BuildContext context, RoomState s) {
              final SentIn? sent = s.sentIn;
              if (sent != null) {
                announceCall(context, sent.ticket, undoToken: sent.undoToken);
              }
            },
          ),
        ],
        child: BlocBuilder<RoomCubit, RoomState>(
          builder: (BuildContext context, RoomState s) {
            final RoomView? v = s.view;
            if (v == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return _body(context, s, v);
          },
        ),
      ),
    );
  }

  void _onNotice(BuildContext context, RoomState s) {
    switch (s.notice) {
      case RoomNotice.none:
      case RoomNotice.nextIn:
        return;
      case RoomNotice.changed:
        AppToast.show(context, message: DeskStrings.deskAlreadyChanged.tr(), tone: AppTone.warning);
      case RoomNotice.queueEmpty:
        AppToast.show(context, message: DeskStrings.deskQueueEmpty.tr(), tone: AppTone.info);
      case RoomNotice.failed:
        final String? key = s.failure?.messageKey;
        if (key != null) {
          AppToast.show(context, message: key.tr(), tone: AppTone.danger);
        }
    }
  }

  Widget _body(BuildContext context, RoomState s, RoomView v) {
    final AppColors c = context.colors;
    final RoomCubit cubit = context.read<RoomCubit>();
    // An absent doctor (or one closed when the clinic stops it completely) sends nobody in.
    final bool showNextIn = cubit.canNextIn && !v.away;
    final bool canMove = !(v.nextIn?.isEmpty ?? true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (v.away)
          AppAlertStrip(
            key: const ValueKey<String>('room_away'),
            message: (v.closedStopped ? RoomStrings.roomClosedStopped : RoomStrings.roomAwayToday)
                .tr(),
            tone: AppAlertTone.warning,
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSizes.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        RoomStrings.roomTitle.tr(),
                        style: context.type.headline.copyWith(color: c.textPrimary),
                      ),
                    ),
                    // The doctor's own statement, when their plan allows it (specs/015 T040).
                    // Never for an assistant: the pay statement is the doctor's own (W-06).
                    if (cubit.member == null || cubit.member!.doctorId == cubit.doctorId)
                      MyStatementButton(doctorId: cubit.doctorId),
                  ],
                ),
                const SizedBox(height: AppSizes.s16),
                const CallBarHost(),
                _Current(patient: v.current),
                const SizedBox(height: AppSizes.s24),
                if (v.next.isNotEmpty) ...<Widget>[
                  Text(
                    RoomStrings.roomNextThree.tr(),
                    style: context.type.title.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: AppSizes.s8),
                  for (final RoomPatient p in v.next)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                      child: Row(
                        spacing: AppSizes.s12,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              p.name,
                              style: context.type.headline.copyWith(color: c.textPrimary),
                            ),
                          ),
                          if (p.isCalled)
                            AppStatusChip(label: DeskStrings.deskStCalled.tr(), tone: AppTone.info),
                          // The doctor's own confirmation that the called patient came in.
                          if (p.isCalled && showNextIn)
                            AppButton(
                              key: ValueKey<String>('room_came_in_${p.ticketId}'),
                              label: DeskStrings.deskWentIn.tr(),
                              variant: AppButtonVariant.secondary,
                              onPressed: s.moving
                                  ? null
                                  : () => unawaited(cubit.wentIn(p.ticketId)),
                            ),
                        ],
                      ),
                    ),
                ],
                _labs(),
                const Spacer(),
                if (showNextIn && v.current != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                    child: AppButton(
                      key: const ValueKey<String>('room_out'),
                      label: DeskStrings.deskOut.tr(),
                      variant: AppButtonVariant.secondary,
                      size: AppButtonSize.lg,
                      expand: true,
                      onPressed: s.moving ? null : () => unawaited(cubit.out()),
                    ),
                  ),
                if (showNextIn)
                  AppButton(
                    key: const ValueKey<String>('room_next_in'),
                    label: DeskStrings.deskCallNext.tr(),
                    size: AppButtonSize.lg,
                    expand: true,
                    isLoading: s.moving,
                    onPressed: !canMove || s.moving ? null : () => unawaited(cubit.nextIn()),
                  )
                else
                  AppButton(
                    key: const ValueKey<String>('room_ready'),
                    label: RoomStrings.roomReadyForNext.tr(),
                    size: AppButtonSize.lg,
                    expand: true,
                    isLoading: s.sending,
                    onPressed: v.away || v.ready == RoomReadyState.ready || s.sending
                        ? null
                        : () => unawaited(cubit.ready()),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Current extends StatelessWidget {
  const _Current({required this.patient});

  final RoomPatient? patient;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final RoomPatient? p = patient;
    if (p == null) {
      return Text(
        RoomStrings.roomNoPatient.tr(),
        style: context.type.display.copyWith(color: c.textSecondary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          RoomStrings.roomCurrent.tr(),
          style: context.type.title.copyWith(color: c.textSecondary),
        ),
        Text(
          p.name,
          key: const ValueKey<String>('room_current'),
          style: context.type.display.copyWith(color: c.textPrimary),
        ),
        // A substitute sees this patient for the absent doctor (specs/011 R5).
        if ((p.ticket?.coveredForName ?? '').isNotEmpty)
          AppStatusChip(
            key: const ValueKey<String>('room_covered_for'),
            label: DoctorsStrings.coveringFor.tr(args: <String>[p.ticket!.coveredForName!]),
            tone: AppTone.info,
          ),
        // The alert words in the user's language (was the raw code: "allergy" in the Arabic room).
        if (p.alertKinds.isNotEmpty)
          Text(
            '${RoomStrings.roomAlerts.tr()}: ${p.alertKinds.map(alertKindLabel).join('، ')}',
            style: context.type.subtitle.copyWith(color: c.textSecondary),
          ),
        // The doctor records the visit (services on the teeth, diagnosis, the plan's step) and opens the file
        // (history, treatment plans) from the room (core-2 walkthrough: neither was reachable for a doctor).
        Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (readBillingFactory(context)?.canRecord ?? false)
                AppButton(
                  key: const ValueKey<String>('room_record_visit'),
                  label: BillingStrings.recordTitle.tr(),
                  icon: AppIcons.add,
                  onPressed: () => unawaited(
                    openRecordVisit(
                      context,
                      contactId: p.contactId,
                      patientName: p.name,
                      doctorId: context.read<RoomCubit>().doctorId,
                      branchId: p.ticket?.branchId ?? context.read<RoomCubit>().branchId,
                      appointmentId: (p.ticket?.appointmentId ?? '').isEmpty
                          ? null
                          : p.ticket!.appointmentId,
                    ),
                  ),
                ),
              AppButton(
                key: const ValueKey<String>('room_open_file'),
                label: PatientsStrings.actOpen.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => context.go(AppRoutes.patient(p.contactId)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
