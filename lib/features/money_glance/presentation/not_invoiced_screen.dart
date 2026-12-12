import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/money_glance_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/presentation/manager/money_glance_cubit.dart';
import 'package:synapse/features/money_glance/presentation/widgets/glance_filters.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// "Visits not invoiced" (accounts round 2): every patient who left the room, and every visit recorded,
/// with no invoice in a range of days, beyond the Desk's 7-day "To pay". Each row has "Bill now".
/// Needs a [NotInvoicedCubit] above it.
class NotInvoicedScreen extends StatelessWidget {
  const NotInvoicedScreen({
    required this.currency,
    this.onBill,
    this.onCancelVisit,
    this.onBack,
    super.key,
  });

  final String currency;

  /// Opens the checkout for a row (null: this member cannot make invoices; the button says why).
  final Future<void> Function(BuildContext context, NotInvoicedVisit visit)? onBill;

  /// Cancels a visit recorded in error (needs `billing.void`); null hides the button.
  final Future<void> Function(BuildContext context, NotInvoicedVisit visit)? onCancelVisit;
  final VoidCallback? onBack;

  static const List<ReportPeriodPreset> presets = <ReportPeriodPreset>[
    ReportPeriodPreset.thisWeek,
    ReportPeriodPreset.thisMonth,
    ReportPeriodPreset.lastMonth,
    ReportPeriodPreset.custom,
  ];

  @override
  Widget build(BuildContext context) {
    final NotInvoicedCubit cubit = context.read<NotInvoicedCubit>();
    final ReportText text = ReportText(
      languageCode: context.locale.languageCode,
      currency: currency,
    );
    return BlocBuilder<NotInvoicedCubit, GlanceState<List<NotInvoicedVisit>>>(
      builder: (BuildContext context, GlanceState<List<NotInvoicedVisit>> s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: NotInvoicedStrings.title.tr(),
            help: NotInvoicedStrings.help.tr(),
            leading: onBack == null
                ? null
                : AppButton(
                    key: const ValueKey<String>('not_invoiced_back'),
                    label: MoneyGlanceStrings.back.tr(),
                    icon: AppIcons.back(context),
                    variant: AppButtonVariant.ghost,
                    onPressed: onBack,
                  ),
          ),
          GlanceFilters<List<NotInvoicedVisit>>(
            cubit: cubit,
            state: s,
            text: text,
            presets: presets,
          ),
          const SizedBox(height: AppSizes.s16),
          Expanded(child: _body(context, s, cubit, text)),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    GlanceState<List<NotInvoicedVisit>> s,
    NotInvoicedCubit cubit,
    ReportText text,
  ) {
    final List<NotInvoicedVisit>? rows = s.data;
    if (rows == null) {
      return s.failure != null
          ? AppErrorState(
              message: MoneyGlanceStrings.failed.tr(),
              retryLabel: MoneyGlanceStrings.retry.tr(),
              onRetry: cubit.retry,
            )
          : const AppSkeleton(rows: 6);
    }
    if (rows.isEmpty) {
      return AppEmptyState(
        key: const ValueKey<String>('not_invoiced_empty'),
        icon: AppIcons.check,
        title: NotInvoicedStrings.emptyTitle.tr(),
        body: NotInvoicedStrings.emptyBody.tr(),
      );
    }
    final Map<String, ReportLabel> doctors = <String, ReportLabel>{
      for (final ReportChoice d in s.options.doctors) d.id: d.label,
    };
    final int total = rows.fold(0, (int a, NotInvoicedVisit v) => a + v.expectedMinor);
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(
          NotInvoicedStrings.total.counted(
            rows.length,
            args: <String>['${rows.length}', text.money(total)],
          ),
          key: const ValueKey<String>('not_invoiced_total'),
          style: context.type.label,
        ),
        Expanded(
          child: AppCard(
            padding: EdgeInsets.zero,
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (BuildContext _, int _) => Divider(height: 1, color: c.border),
              itemBuilder: (BuildContext context, int i) => NotInvoicedRow(
                key: ValueKey<String>('not_invoiced_${rows[i].key}'),
                visit: rows[i],
                doctor: doctors[rows[i].doctorId] == null
                    ? ''
                    : text.label(doctors[rows[i].doctorId]!),
                text: text,
                onBill: onBill == null ? null : () => unawaited(onBill!(context, rows[i])),
                onCancel: onCancelVisit == null || rows[i].visitId == null
                    ? null
                    : () => unawaited(onCancelVisit!(context, rows[i])),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One visit: day, patient, doctor, where it stands, its value at list prices, and "Bill now".
class NotInvoicedRow extends StatelessWidget {
  const NotInvoicedRow({
    required this.visit,
    required this.doctor,
    required this.text,
    required this.onBill,
    this.onCancel,
    super.key,
  });

  final NotInvoicedVisit visit;
  final String doctor;
  final ReportText text;
  final VoidCallback? onBill;

  /// "Cancel visit": only for a visit that was recorded (and never invoiced).
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool recorded = visit.state == NotInvoicedState.recordedNotBilled;
    final String meta = <String>[
      text.date(visit.day),
      if (doctor.isNotEmpty) doctor,
      (recorded ? NotInvoicedStrings.recorded : NotInvoicedStrings.notRecorded).tr(),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s8,
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(visit.patientName, style: t.body.copyWith(fontWeight: FontWeight.w600)),
                Text(meta, style: t.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
          if (visit.expectedMinor > 0) Text(text.money(visit.expectedMinor), style: t.body),
          if (onCancel != null)
            AppButton(
              key: ValueKey<String>('not_invoiced_cancel_${visit.key}'),
              label: BillingStrings.cancelVisitConfirm.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: onCancel,
            ),
          AppButton(
            key: ValueKey<String>('not_invoiced_bill_${visit.key}'),
            label: NotInvoicedStrings.bill.tr(),
            help: NotInvoicedStrings.billHelp.tr(),
            variant: AppButtonVariant.secondary,
            disabledReason: onBill == null ? NotInvoicedStrings.notAllowed.tr() : null,
            onPressed: onBill,
          ),
        ],
      ),
    );
  }
}
