import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/counted.dart';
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
import 'package:synapse/features/patient_files/presentation/patient_files_access.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';
import 'package:synapse/features/patients/presentation/widgets/timeline_engine_labels.dart';

enum _Bucket { today, week, month, earlier }

/// The patient's whole history in one list: visits, money, appointments and changes,
/// newest first, with filter chips (Alt+1…6) and a "load more" at the end.
class PatientTimeline extends StatelessWidget {
  const PatientTimeline({super.key, this.hijri = false});

  /// Clinic rule: show the Umm al-Qura date under each Gregorian date.
  final bool hijri;

  static const List<TimelineGroup?> _filters = <TimelineGroup?>[
    null,
    TimelineGroup.visits,
    TimelineGroup.money,
    TimelineGroup.appointments,
    TimelineGroup.contact,
    TimelineGroup.changes,
  ];

  static String _filterLabel(TimelineGroup? g) => switch (g) {
    null => PatientsStrings.tlAll,
    TimelineGroup.visits => PatientsStrings.tlVisits,
    TimelineGroup.money => PatientsStrings.tlMoney,
    TimelineGroup.appointments => PatientsStrings.tlAppointments,
    TimelineGroup.contact => PatientsStrings.tlContact,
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
            _pick(context, TimelineGroup.contact),
        const SingleActivator(LogicalKeyboardKey.digit6, alt: true): () =>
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
    // specs/031 B: file lines only for members who may see the patient's files.
    final bool files = PatientFilesAccess.canRead(context);
    for (final TimelineEntry e in state.entries) {
      if (!files && e.type == 'file_added') {
        continue;
      }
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
      _ => _crm(a, lang) ?? PatientsStrings.tlOther.tr(),
    };
  }

  static String _text(Object? v) => v is String ? v.trim() : (v == null ? '' : '$v');

  static String _join(List<String> parts) => parts.where((String p) => p.isNotEmpty).join(' · ');

  static String _channel(Object? v) => switch (v) {
    'whatsapp' => AiAgentStrings.chWhatsapp.tr(),
    'messenger' => AiAgentStrings.chMessenger.tr(),
    'instagram' => AiAgentStrings.chInstagram.tr(),
    'form' || 'online_booking' => PatientsStrings.tlForm.tr(),
    'call' => PatientsStrings.tlCallLogged.tr(),
    _ => _text(v),
  };

  static String _taskTitle(Map<String, Object?> a, String lang) {
    final String ar = _text(a['title_ar']);
    final String en = _text(a['title_en']);
    final String title = lang == 'ar' ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
    if (title.isNotEmpty) {
      return title;
    }
    return a['kind'] == 'web_request'
        ? PatientsStrings.tlTaskRequest.tr()
        : PatientsStrings.tlTaskCall.tr();
  }

  static String _reason(Object? code) {
    final JourneyLostReason? r = JourneyLostReason.fromValue(_text(code));
    return r == null ? _text(code) : lostReasonLabel(r).tr();
  }

  /// The person-model lines (specs/031): contact, plans, tasks, notes and the stage.
  String? _crm(Map<String, Object?> a, String lang) {
    switch (entry.type) {
      case 'messages_day':
        final Object? inN = a['in'];
        final Object? outN = a['out'];
        return _join(<String>[
          PatientsStrings.tlMessagesDay.counted(
            inN is num ? inN : 0,
            args: <String>['${inN ?? 0}', _channel(a['channel'])],
          ),
          if (outN is num && outN > 0)
            PatientsStrings.tlMessagesReplies.tr(args: <String>['$outN']),
          if (a['from_ad'] == 1 || a['from_ad'] == true) PatientsStrings.tlFromAd.tr(),
        ]);
      case 'form':
        return _join(<String>[
          PatientsStrings.tlForm.tr(),
          _text(a['page']),
          _text(a['utm_campaign']),
        ]);
      case 'comment':
        return PatientsStrings.tlComment.tr(args: <String>[_channel(a['channel'])]);
      case 'call_logged':
        return _join(<String>[PatientsStrings.tlCallLogged.tr(), _text(a['note'])]);
      case 'reminder_call':
        return _join(<String>[
          PatientsStrings.tlReminderCall.tr(
            args: <String>[TimelineEngineLabels.outcome(a['outcome'])],
          ),
          _text(a['note']),
        ]);
      case 'touch':
        return PatientsStrings.tlTouch.tr(args: <String>[_channel(a['channel'])]);
      case 'source':
        return PatientsStrings.tlSource.tr(
          args: <String>[
            _join(<String>[
              _channel(a['channel']),
              _text(a['headline']).isNotEmpty ? _text(a['headline']) : _text(a['url']),
            ]),
          ],
        );
      case 'lead_created':
        return PatientsStrings.tlLeadCreated.tr(args: <String>[_channel(a['channel'])]);
      case 'note':
        return PatientsStrings.tlNote.tr(args: <String>[_text(a['text'])]);
      case 'task':
        return _join(<String>[
          PatientsStrings.tlTask.tr(args: <String>[_taskTitle(a, lang)]),
          _text(a['note']),
        ]);
      case 'task_done':
        return _join(<String>[
          PatientsStrings.tlTaskDone.tr(args: <String>[_taskTitle(a, lang)]),
          if (a['outcome'] != null) TimelineEngineLabels.outcome(a['outcome']),
          _text(a['note']),
        ]);
      case 'whatsapp_reply_sent':
        return a['kind'] == 'declined'
            ? PatientsStrings.tlWaReplyDeclined.tr(args: <String>[_text(a['to'])])
            : PatientsStrings.tlWaReplyConfirmed.tr(args: <String>[_text(a['to'])]);
      case 'file_added':
        return PatientsStrings.tlFileAdded.tr(args: <String>[_text(a['title'])]);
      case 'plan_proposed':
        return PatientsStrings.tlPlanProposed.tr(args: <String>[_text(a['title'])]);
      case 'plan_accepted':
        return PatientsStrings.tlPlanAccepted.tr(args: <String>[_text(a['title'])]);
      case 'plan_declined':
        return _join(<String>[
          PatientsStrings.tlPlanDeclined.tr(args: <String>[_text(a['title'])]),
          if (a['reason'] != null) _reason(a['reason']),
          _text(a['note']),
        ]);
      case 'plan_step_done':
        return PatientsStrings.tlPlanStepDone.tr(
          args: <String>[
            _join(<String>[_text(a['label']), _text(a['site'])]),
          ],
        );
      case 'stage_set':
        final PersonStage? to = PersonStage.fromValue(_text(a['to']));
        if (a['manual'] == null && a['reason'] == null && to == null) {
          return PatientsStrings.tlStageAuto.tr();
        }
        return _join(<String>[
          PatientsStrings.tlStageSet.tr(
            args: <String>[to == null ? '' : personStageLabel(to).tr()],
          ),
          if (a['reason'] != null) _reason(a['reason']),
          _text(a['note']),
        ]);
      case 'phone_released':
        return PatientsStrings.tlPhoneReleased.tr();
      case 'balance_reminded':
        return PatientsStrings.tlBalanceReminded.tr();
    }
    return null;
  }

  Color _dot(AppColors c) => switch (entry.group) {
    TimelineGroup.visits => c.success,
    TimelineGroup.money => c.warning,
    TimelineGroup.appointments => c.primary,
    TimelineGroup.contact => c.info,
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
