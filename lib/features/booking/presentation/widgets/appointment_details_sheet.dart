import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';

/// «تفاصيل الميعاد» (review A item 22): the appointment's whole story from the patient page, read from this PC
/// (offline, instant). Money shows only to a member who may see it.
Future<void> showAppointmentDetailsSheet(
  BuildContext context, {
  required String appointmentId,
  required AppointmentStoryCubit Function() createCubit,
  required bool canSeeMoney,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext c) => BlocProvider<AppointmentStoryCubit>(
      create: (_) => createCubit()..watch(appointmentId),
      child: AppSideSheet(
        title: BookingStrings.storyTitle.tr(),
        closeTooltip: CommonStrings.close.tr(),
        onCloseRequested: () => Navigator.of(c).pop(),
        child: _StoryBody(canSeeMoney: canSeeMoney),
      ),
    ),
  );
}

class _StoryBody extends StatelessWidget {
  const _StoryBody({required this.canSeeMoney});

  final bool canSeeMoney;

  static String _step(StoryStepKind k) => switch (k) {
    StoryStepKind.booked => BookingStrings.storyBooked,
    StoryStepKind.confirmed => BookingStrings.storyConfirmed,
    StoryStepKind.confirmCall => BookingStrings.storyConfirmCall,
    StoryStepKind.rescheduled => BookingStrings.storyRescheduled,
    StoryStepKind.arrived => BookingStrings.storyArrived,
    StoryStepKind.called => BookingStrings.storyCalled,
    StoryStepKind.wentIn => BookingStrings.storyWentIn,
    StoryStepKind.out => BookingStrings.storyOut,
    StoryStepKind.notHere => BookingStrings.storyNotHere,
    StoryStepKind.left => BookingStrings.storyLeft,
    StoryStepKind.doctorChanged => BookingStrings.storyDoctorChanged,
    StoryStepKind.visitRecorded => BookingStrings.storyVisitRecorded,
    StoryStepKind.cancelled => BookingStrings.storyCancelled,
    StoryStepKind.noShow => BookingStrings.storyNoShow,
    StoryStepKind.requested => BookingStrings.storyRequested,
    StoryStepKind.requestConfirmed => BookingStrings.storyRequestConfirmed,
    StoryStepKind.requestDeclined => BookingStrings.storyRequestDeclined,
    StoryStepKind.requestExpired => BookingStrings.storyRequestExpired,
  }.tr();

  static String? _source(String s) => switch (s) {
    'desk' => BookingStrings.sourceDesk,
    'phone' => BookingStrings.sourcePhone,
    'whatsapp' => BookingStrings.sourceWhatsapp,
    _ => null,
  }?.tr();

  static String _moneyKind(String k) => switch (k) {
    'deposit' => BillingStrings.kindDeposit,
    'refund' => BillingStrings.kindRefund,
    'credit_use' => BillingStrings.kindCreditUse,
    _ => BillingStrings.kindPayment,
  }.tr();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<AppointmentStoryCubit, StreamState<AppointmentStory?>>(
      builder: (BuildContext context, StreamState<AppointmentStory?> state) {
        if (state is! SuccessStreamState<AppointmentStory?>) {
          return const AppSkeleton(rows: 4);
        }
        final AppointmentStory? s = state.data;
        if (s == null) {
          return Text(BookingStrings.storyEmpty.tr(), style: context.type.caption);
        }
        final String lang = context.locale.languageCode;
        final AppointmentStatus status = AppointmentStatus.values.firstWhere(
          (AppointmentStatus x) => x.value == s.status,
          orElse: () => AppointmentStatus.booked,
        );
        final CurrencyCode cur = CurrencyCode.of(s.currency);
        String money(int minor) => MoneyFormat.amount(Money(minor, cur));
        final String when = <String>[
          if (DateTime.tryParse(s.date) != null)
            AppFormat.weekdayDateYear(DateTime.parse(s.date), lang),
          if (s.startsMin != null)
            '${(s.startsMin! ~/ 60).toString().padLeft(2, '0')}:${(s.startsMin! % 60).toString().padLeft(2, '0')}',
          if (s.bookingNo != null) '#${s.bookingNo}',
        ].join(' · ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            // A change the server refused stays on this PC: say so on the appointment itself (QA2 F26).
            RecordNotSaved(recordIds: <String>{s.id}),
            Text(when, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
            Text(
              <String>[?s.doctorName, ?s.serviceName, ?_source(s.source)].join(' · '),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                AppStatusChip(
                  label: appointmentStatusLabel(status),
                  tone: appointmentStatusTone(status),
                ),
                if (s.waitedMin != null)
                  AppStatusChip(
                    label: BookingStrings.storyWaited.tr(args: <String>['${s.waitedMin}']),
                    tone: AppTone.neutral,
                  ),
                if (s.insideMin != null)
                  AppStatusChip(
                    label: BookingStrings.storyInside.tr(args: <String>['${s.insideMin}']),
                    tone: AppTone.neutral,
                  ),
              ],
            ),
            AppSection(
              title: BookingStrings.storyTimeline.tr(),
              icon: AppIcons.history,
              child: s.steps.isEmpty
                  ? Text(BookingStrings.storyEmpty.tr(), style: context.type.caption)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        for (final StoryStep st in s.steps)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  <String>[
                                    _step(st.kind),
                                    if (st.kind == StoryStepKind.booked && st.detail != null)
                                      ?_source(st.detail!),
                                    if (st.kind != StoryStepKind.booked) ?st.detail,
                                    ?st.by,
                                  ].join(' · '),
                                  style: context.type.body.copyWith(
                                    color: st.undone ? c.textMuted : c.textPrimary,
                                    decoration: st.undone ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                              ),
                              AppDateText(
                                st.at,
                                withTime: true,
                                style: context.type.caption.copyWith(color: c.textMuted),
                              ),
                            ],
                          ),
                      ],
                    ),
            ),
            if (s.items.isNotEmpty)
              AppSection(
                title: BookingStrings.storyDone.tr(),
                icon: AppIcons.check,
                child: Text(s.items.join(' · '), style: context.type.body),
              ),
            if (canSeeMoney && (s.invoicedMinor != 0 || s.money.isNotEmpty))
              AppSection(
                title: BookingStrings.storyMoney.tr(),
                icon: AppIcons.money,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    for (final StoryMoney m in s.money)
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${_moneyKind(m.kind)} · ${m.receiptNo}',
                              style: context.type.body,
                            ),
                          ),
                          Text(
                            money(m.amountMinor),
                            textDirection: ui.TextDirection.ltr,
                            style: context.type.bodyStrong,
                          ),
                        ],
                      ),
                    if (s.invoicedMinor != 0)
                      Text(
                        <String>[
                          BookingStrings.storyInvoiced.tr(args: <String>[money(s.invoicedMinor)]),
                          BookingStrings.storyPaid.tr(args: <String>[money(s.paidMinor)]),
                          if (s.invoicedMinor > s.paidMinor)
                            BookingStrings.storyOwed.tr(
                              args: <String>[money(s.invoicedMinor - s.paidMinor)],
                            ),
                        ].join(' · '),
                        style: context.type.caption.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
