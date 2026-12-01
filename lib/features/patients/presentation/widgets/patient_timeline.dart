import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/timeline_engine_labels.dart';

enum _Bucket { today, week, month, earlier }

/// The patient's whole history in one list: visits, money, appointments and changes,
/// newest first, with filter chips (Alt+1…5) and a "load more" at the end.
class PatientTimeline extends StatelessWidget {
  const PatientTimeline({super.key, this.hijri = false});

  /// Clinic rule: show the Umm al-Qura date under each Gregorian date.
  final bool hijri;

  static const List<TimelineGroup?> _filters = <TimelineGroup?>[
    null,
    TimelineGroup.visits,
    TimelineGroup.money,
    TimelineGroup.appointments,
    TimelineGroup.changes,
  ];

  static String _filterLabel(TimelineGroup? g) => switch (g) {
    null => PatientsStrings.tlAll,
    TimelineGroup.visits => PatientsStrings.tlVisits,
    TimelineGroup.money => PatientsStrings.tlMoney,
    TimelineGroup.appointments => PatientsStrings.tlAppointments,
    TimelineGroup.changes => PatientsStrings.tlChanges,
  };

  void _pick(BuildContext context, TimelineGroup? g) {
    context.read<TimelineCubit>().filter(g == null ? <TimelineGroup>{} : <TimelineGroup>{g});
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () => _pick(context, null),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            _pick(context, TimelineGroup.visits),
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () =>
            _pick(context, TimelineGroup.money),
        const SingleActivator(LogicalKeyboardKey.digit4, alt: true): () =>
            _pick(context, TimelineGroup.appointments),
        const SingleActivator(LogicalKeyboardKey.digit5, alt: true): () =>
            _pick(context, TimelineGroup.changes),
      },
      child: AppSection(
        title: PatientsStrings.timelineTitle.tr(),
        icon: AppIcons.history,
        child: BlocBuilder<TimelineCubit, TimelineState>(
          builder: (BuildContext context, TimelineState state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _chips(context, state),
                const SizedBox(height: AppSizes.s12),
                _body(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chips(BuildContext context, TimelineState state) {
    final Set<TimelineGroup> active = state is LoadedTimelineState
        ? state.groups
        : const <TimelineGroup>{};
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        for (final TimelineGroup? g in _filters)
          AppChip(
            key: ValueKey<String>('timeline_filter_${g?.value ?? 'all'}'),
            label: _filterLabel(g).tr(),
            selected: g == null ? active.isEmpty : active.length == 1 && active.contains(g),
            onPressed: () => _pick(context, g),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, TimelineState state) {
    if (state is FailureTimelineState) {
      return AppErrorState(
        message: PatientsStrings.tlError.tr(),
        retryLabel: ErrorStrings.tryAgain.tr(),
        onRetry: () => context.read<TimelineCubit>().retry(),
      );
    }
    if (state is! LoadedTimelineState) {
      return const AppSkeleton(rows: 4);
    }
    if (state.entries.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s16),
        child: Text(
          PatientsStrings.timelineEmpty.tr(),
          textAlign: TextAlign.center,
          style: context.type.body.copyWith(color: context.colors.textMuted),
        ),
      );
    }
    final DateTime today = ClinicTime.at(
      context.read<ClockService>().now(),
      ClinicTime.clinicZone,
    ).date;
    final List<Widget> rows = <Widget>[];
    _Bucket? last;
    for (final TimelineEntry e in state.entries) {
      final _Bucket b = _bucket(e.at, today);
      if (b != last) {
        rows.add(_header(context, b));
        last = b;
      }
      rows.add(_Row(entry: e, hijri: hijri));
    }
    rows.add(
      state.hasMore
          ? Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
              child: AppButton(
                key: const ValueKey<String>('timeline_more'),
                label: PatientsStrings.timelineMore.tr(),
                variant: AppButtonVariant.secondary,
                isLoading: state.loadingMore,
                onPressed: () => context.read<TimelineCubit>().loadMore(),
              ),
            )
          : Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
              child: Text(
                PatientsStrings.tlStart.tr(),
                textAlign: TextAlign.center,
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
            ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  static _Bucket _bucket(DateTime at, DateTime today) {
    final DateTime d = ClinicTime.at(at, ClinicTime.clinicZone).date;
    final int days = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
    if (days <= 0) {
      return _Bucket.today;
    }
    if (days < 7) {
      return _Bucket.week;
    }
    if (days < 30) {
      return _Bucket.month;
    }
    return _Bucket.earlier;
  }

  Widget _header(BuildContext context, _Bucket b) {
    final String key = switch (b) {
      _Bucket.today => PatientsStrings.timelineToday,
      _Bucket.week => PatientsStrings.timelineWeek,
      _Bucket.month => PatientsStrings.timelineMonth,
      _Bucket.earlier => PatientsStrings.timelineEarlier,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12, bottom: AppSizes.s4),
      child: Text(key.tr(), style: context.type.caption.copyWith(color: context.colors.textMuted)),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.hijri});

  final TimelineEntry entry;
  final bool hijri;

  String _money(Object? minor, Object? currency) {
    if (minor is! num || currency is! String || currency.isEmpty) {
      return '';
    }
    return MoneyFormat.amount(Money(minor.toInt(), CurrencyCode.of(currency)));
  }

  String _label(String lang) {
    final Map<String, Object?> a = entry.args;
    final String? engine = TimelineEngineLabels.label(entry.type, a, lang);
    if (engine != null) {
      return engine;
    }
    return switch (entry.type) {
      'visit' => PatientsStrings.tlVisit.tr(),
      'invoice' => PatientsStrings.tlInvoice.tr(args: <String>['${a['number'] ?? ''}']),
      'payment' => PatientsStrings.tlPayment.tr(
        args: <String>[_money(a['amount_minor'], a['currency'])],
      ),
      'deposit' => PatientsStrings.tlDeposit.tr(
        args: <String>[_money(a['amount_minor'], a['currency'])],
      ),
      'refund' => PatientsStrings.tlRefund.tr(
        args: <String>[_money(a['amount_minor'], a['currency'])],
      ),
      'void' => PatientsStrings.tlVoid.tr(args: <String>['${a['number'] ?? ''}']),
      'booked' => PatientsStrings.tlBooked.tr(),
      'requested' => PatientsStrings.tlRequested.tr(),
      'request_declined' => PatientsStrings.tlRequestDeclined.tr(),
      'request_expired' => PatientsStrings.tlRequestExpired.tr(),
      'cancelled' => PatientsStrings.tlCancelled.tr(),
      'no_show' => PatientsStrings.tlNoShow.tr(),
      'arrived' => PatientsStrings.tlArrived.tr(),
      'edited' => PatientsStrings.tlEdited.tr(),
      'family' => PatientsStrings.tlFamily.tr(),
      'consent' => PatientsStrings.tlConsent.tr(),
      'merged' => PatientsStrings.tlMerged.tr(),
      'message_outcome' => PatientsStrings.tlMessageOutcome.tr(
        args: <String>[
          <String>[
            TimelineEngineLabels.outcome(a['outcome']),
            if (a['note'] is String && (a['note']! as String).isNotEmpty) a['note']! as String,
          ].join(' · '),
        ],
      ),
      _ => PatientsStrings.tlOther.tr(),
    };
  }

  Color _dot(AppColors c) => switch (entry.group) {
    TimelineGroup.visits => c.success,
    TimelineGroup.money => c.warning,
    TimelineGroup.appointments => c.primary,
    TimelineGroup.changes => c.borderControl,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Object? fromCode = entry.args['from_code'];
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s4, end: AppSizes.s12),
            child: Container(
              width: AppSizes.s8,
              height: AppSizes.s8,
              decoration: BoxDecoration(color: _dot(c), shape: BoxShape.circle),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _label(context.locale.languageCode),
                  style: context.type.body.copyWith(
                    color: TimelineEngineLabels.muted(entry.type) ? c.textMuted : c.textPrimary,
                  ),
                ),
                AppDateText(
                  entry.at.toLocal(),
                  withTime: true,
                  hijri: hijri,
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              ],
            ),
          ),
          if (fromCode is String && fromCode.isNotEmpty)
            AppChip(label: PatientsStrings.tlFromCode.tr(args: <String>[fromCode])),
        ],
      ),
    );
  }
}
