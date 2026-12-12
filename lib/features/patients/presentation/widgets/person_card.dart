import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_access.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';
import 'package:synapse/features/patient_files/presentation/person_files_actions.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_card.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/presentation/manager/person_card_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';
import 'package:synapse/features/patients/presentation/widgets/timeline_engine_labels.dart';
import 'package:url_launcher/url_launcher.dart';

/// The person's 360° card (specs/031 section 7): where they came from, what is next and one button for it, the quick
/// actions (call, WhatsApp, book, task, note), who looks after them, tags, consent and, for roles that see money,
/// the balance. Reads this PC only, so it works offline. Reusable: the profile shows it full; the inbox side panel
/// and the Reception desk embed it with [compact] (agent `meta`: `PersonCard(contactId: id, compact: true)` inside
/// the shell, where [PatientsFactory] and [BookingFactory] are provided). Shows nothing where the factory gives no
/// card (tests).
class PersonCard extends StatefulWidget {
  const PersonCard({
    required this.contactId,
    this.compact = false,
    this.canEdit = false,
    this.canAddFiles,
    this.onOpenFile,
    super.key,
  });

  final String contactId;

  /// One short block for side panels: name, stage, the next step and the quick actions.
  final bool compact;

  /// May write notes / tasks / call outcomes (`patients.edit`); the licence is checked here too.
  final bool canEdit;

  /// May add files (patients.edit or visits.record; specs/031 W-12); defaults to [canEdit].
  final bool? canAddFiles;

  /// "Open file" in [compact] mode; defaults to the patient's profile.
  final VoidCallback? onOpenFile;

  @override
  State<PersonCard> createState() => _PersonCardState();
}

class _PersonCardState extends State<PersonCard> {
  PersonCardCubit? _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = _factory()?.createPersonCardCubit?.call()?..watch(widget.contactId);
  }

  @override
  void didUpdateWidget(PersonCard old) {
    super.didUpdateWidget(old);
    if (old.contactId != widget.contactId) {
      _cubit?.watch(widget.contactId);
    }
  }

  @override
  void dispose() {
    unawaited(_cubit?.close());
    super.dispose();
  }

  PatientsFactory? _factory() {
    try {
      return RepositoryProvider.of<PatientsFactory>(context);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final PersonCardCubit? cubit = _cubit;
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<PersonCardCubit>.value(
      value: cubit,
      child: BlocBuilder<PersonCardCubit, PersonCardState>(
        builder: (BuildContext context, PersonCardState s) {
          final PersonCardData? d = s.data;
          if (d == null) {
            return const SizedBox.shrink();
          }
          final _Ctx x = _Ctx.of(
            context,
            d,
            canEdit: widget.canEdit,
            canAddFiles: widget.canAddFiles ?? widget.canEdit,
          );
          return widget.compact ? _Compact(x: x, onOpenFile: widget.onOpenFile) : _Full(x: x);
        },
      ),
    );
  }
}

/// What the card needs to decide labels and buttons, worked out once per build.
class _Ctx {
  const _Ctx({
    required this.d,
    required this.action,
    required this.today,
    required this.canSeeMoney,
    required this.canBook,
    required this.canWrite,
    required this.canFiles,
  });

  factory _Ctx.of(
    BuildContext context,
    PersonCardData d, {
    required bool canEdit,
    required bool canAddFiles,
  }) {
    final BookingFactory? bf = _read<BookingFactory>(context);
    final DateTime today = ClinicTime.at(
      context.read<ClockService>().now(),
      ClinicTime.clinicZone,
    ).date;
    final bool money = bf?.canSeeMoney ?? false;
    return _Ctx(
      d: d,
      action: PersonNextAction.of(d, today: today, canSeeMoney: money),
      today: today,
      canSeeMoney: money,
      canBook: bf?.canBook ?? false,
      canWrite: canEdit && LicenceWriteScope.canWrite(context),
      canFiles: canAddFiles && LicenceWriteScope.canWrite(context),
    );
  }

  final PersonCardData d;
  final PersonNextAction action;
  final DateTime today;
  final bool canSeeMoney;
  final bool canBook;
  final bool canWrite;
  final bool canFiles;
}

T? _read<T>(BuildContext context) {
  try {
    return RepositoryProvider.of<T>(context);
  } on Object {
    return null;
  }
}

String _money(PersonCardData d, int minor) =>
    MoneyFormat.amount(Money(minor, CurrencyCode.of(d.currency)));

String _date(BuildContext context, DateTime d) => AppFormat.date(d, context.locale.languageCode);

/// The words of the next step.
String _actionLine(BuildContext context, _Ctx x) {
  final PersonCardData d = x.d;
  return switch (x.action) {
    PersonNextAction.confirmRequest => PatientsStrings.nbaConfirmRequest.tr(),
    PersonNextAction.confirmBooking => PatientsStrings.nbaConfirmBooking.tr(
      args: <String>[_date(context, d.nextBooking!.date)],
    ),
    PersonNextAction.callBack => PatientsStrings.nbaCallBack.tr(),
    PersonNextAction.callLead => PatientsStrings.nbaCallLead.tr(),
    PersonNextAction.answerPlan => PatientsStrings.nbaAnswerPlan.tr(
      args: <String>[d.planAwaiting!],
    ),
    PersonNextAction.bookNextStep => PatientsStrings.nbaBookNextStep.counted(d.planStepsLeft),
    PersonNextAction.instalmentDue =>
      d.instalmentOverdueMinor > 0
          ? PatientsStrings.nbaInstalmentLate.tr(
              args: <String>[_money(d, d.instalmentOverdueMinor)],
            )
          : PatientsStrings.nbaInstalmentSoon.tr(
              args: <String>[
                _money(d, d.instalmentNextMinor ?? 0),
                _date(context, d.instalmentNextOn!),
              ],
            ),
    PersonNextAction.collect => PatientsStrings.nbaCollect.tr(
      args: <String>[_money(d, d.owedMinor)],
    ),
    PersonNextAction.recall => PatientsStrings.nbaRecall.tr(
      args: <String>[_date(context, d.lastVisit!)],
    ),
    PersonNextAction.none => PatientsStrings.nbaNone.tr(),
  };
}

AppTone _actionTone(PersonNextAction a) => switch (a) {
  PersonNextAction.confirmRequest || PersonNextAction.confirmBooking => AppTone.warning,
  PersonNextAction.callBack || PersonNextAction.callLead => AppTone.primary,
  PersonNextAction.collect || PersonNextAction.instalmentDue => AppTone.danger,
  PersonNextAction.none => AppTone.neutral,
  _ => AppTone.info,
};

/// The channel / source words a receptionist reads ("WhatsApp", "Website", "At the clinic").
String sourceLabel(String? channel) => switch (channel) {
  'whatsapp' => AiAgentStrings.chWhatsapp.tr(),
  'messenger' => AiAgentStrings.chMessenger.tr(),
  'instagram' => AiAgentStrings.chInstagram.tr(),
  'form' || 'online_booking' || 'website' => PatientsStrings.srcWebsite.tr(),
  'lead_form' => PatientsStrings.srcLeadForm.tr(),
  'call' || 'phone' => PatientsStrings.srcPhone.tr(),
  'walk_in' => PatientsStrings.srcWalkIn.tr(),
  'import' => PatientsStrings.srcImport.tr(),
  _ => PatientsStrings.srcUnknown.tr(),
};

String _sourceText(PersonSource s) {
  final String extra = (s.headline ?? '').isNotEmpty ? s.headline! : (s.url ?? '');
  return <String>[sourceLabel(s.channel), extra].where((String p) => p.isNotEmpty).join(' · ');
}

//══════════════════════════════════════════════
// ACTIONS
//══════════════════════════════════════════════

Future<void> _call(BuildContext context, _Ctx x) async {
  final String phone = x.d.phone;
  if (phone.isEmpty) {
    return;
  }
  await Clipboard.setData(ClipboardData(text: phone));
  if (!context.mounted) {
    return;
  }
  AppToast.show(
    context,
    message: PatientsStrings.callCopied.tr(args: <String>[phone]),
    tone: AppTone.info,
  );
  // On a PC without a phone app this does nothing; the number is on the clipboard anyway.
  unawaited(launchUrl(Uri(scheme: 'tel', path: phone)).catchError((Object _) => false));
  if (!x.canWrite) {
    return;
  }
  final PersonCardCubit cubit = context.read<PersonCardCubit>();
  await showAppDialog<void>(
    context,
    builder: (_) => BlocProvider<PersonCardCubit>.value(
      value: cubit,
      child: _CallDialog(name: x.d.name),
    ),
  );
}

Future<void> _whatsapp(BuildContext context, _Ctx x) async {
  final String? conv = x.d.conversationId;
  if (conv != null) {
    context.go(AppRoutes.inboxOf(conv));
    return;
  }
  // The owner's rule: every "Open in WhatsApp" opens WhatsApp Web (never the desktop app).
  final Uri? uri = WhatsappLink.web(x.d.phone);
  if (uri == null) {
    return;
  }
  unawaited(launchUrl(uri, mode: LaunchMode.externalApplication).catchError((Object _) => false));
}

Future<void> _book(BuildContext context, _Ctx x) => openBookSheet(
  context,
  patient: PatientSummaryEntity(
    id: x.d.id,
    code: x.d.code,
    fullName: x.d.name,
    phone: x.d.phone,
    updatedAt: DateTime.now().toUtc(),
  ),
);

Future<void> _note(BuildContext context, _Ctx x) {
  final PersonCardCubit cubit = context.read<PersonCardCubit>();
  return showAppDialog<void>(
    context,
    builder: (_) => BlocProvider<PersonCardCubit>.value(
      value: cubit,
      child: _NoteDialog(name: x.d.name),
    ),
  );
}

Future<void> _task(BuildContext context, _Ctx x) {
  final PersonCardCubit cubit = context.read<PersonCardCubit>();
  return showAppDialog<void>(
    context,
    builder: (_) => BlocProvider<PersonCardCubit>.value(
      value: cubit,
      child: _TaskDialog(name: x.d.name, today: x.today),
    ),
  );
}

/// The button of the next step, or null when the quick actions already cover it.
Widget? _actionButton(BuildContext context, _Ctx x, {VoidCallback? openFile}) {
  switch (x.action) {
    case PersonNextAction.confirmRequest:
    case PersonNextAction.confirmBooking:
    case PersonNextAction.callBack:
    case PersonNextAction.callLead:
    case PersonNextAction.answerPlan:
    case PersonNextAction.recall:
      if (x.d.phone.isEmpty) {
        return null;
      }
      return AppButton(
        key: const ValueKey<String>('person_card_next'),
        label: PatientsStrings.actCall.tr(),
        icon: AppIcons.phone,
        onPressed: () => unawaited(_call(context, x)),
      );
    case PersonNextAction.bookNextStep:
      if (!x.canBook) {
        return null;
      }
      return AppButton(
        key: const ValueKey<String>('person_card_next'),
        label: PatientsStrings.actBook.tr(),
        icon: AppIcons.calendar,
        onPressed: () => unawaited(_book(context, x)),
      );
    case PersonNextAction.collect:
    case PersonNextAction.instalmentDue:
      return openFile == null
          ? null
          : AppButton(
              key: const ValueKey<String>('person_card_next'),
              label: PatientsStrings.actOpen.tr(),
              onPressed: openFile,
            );
    case PersonNextAction.none:
      return null;
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.x});

  final _Ctx x;

  @override
  Widget build(BuildContext context) {
    final PersonCardData d = x.d;
    final bool hasPhone = d.phone.isNotEmpty;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        AppButton(
          key: const ValueKey<String>('person_card_call'),
          label: PatientsStrings.actCall.tr(),
          icon: AppIcons.phone,
          variant: AppButtonVariant.secondary,
          onPressed: hasPhone ? () => unawaited(_call(context, x)) : null,
        ),
        AppButton(
          key: const ValueKey<String>('person_card_whatsapp'),
          label: PatientsStrings.actWhatsapp.tr(),
          icon: AppIcons.chat,
          variant: AppButtonVariant.secondary,
          disabledReason: d.doNotMessage ? PatientsStrings.cardNoMessages.tr() : null,
          onPressed: hasPhone && !d.doNotMessage ? () => unawaited(_whatsapp(context, x)) : null,
        ),
        if (x.canBook)
          AppButton(
            key: const ValueKey<String>('person_card_book'),
            label: PatientsStrings.actBook.tr(),
            icon: AppIcons.calendar,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(_book(context, x)),
          ),
        if (_read<PatientsFactory>(context)?.createPatientFilesCubit
            case final PatientFilesCubit Function() createFiles
            when PatientFilesAccess.canRead(context))
          PersonFilesActions(contactId: d.id, create: createFiles, canAdd: x.canFiles),
        if (x.canWrite) ...<Widget>[
          AppButton(
            key: const ValueKey<String>('person_card_task'),
            label: PatientsStrings.actTask.tr(),
            icon: AppIcons.tasks,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(_task(context, x)),
          ),
          AppButton(
            key: const ValueKey<String>('person_card_note'),
            label: PatientsStrings.actNote.tr(),
            icon: AppIcons.edit,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(_note(context, x)),
          ),
        ],
      ],
    );
  }
}

class _NextStep extends StatelessWidget {
  const _NextStep({required this.x, this.openFile});

  final _Ctx x;
  final VoidCallback? openFile;

  @override
  Widget build(BuildContext context) {
    final Widget? button = _actionButton(context, x, openFile: openFile);
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        AppStatusChip(label: PatientsStrings.cardNext.tr(), tone: _actionTone(x.action)),
        Expanded(
          child: Text(
            _actionLine(context, x),
            key: const ValueKey<String>('person_card_next_line'),
            style: context.type.bodyStrong.copyWith(color: context.colors.textPrimary),
          ),
        ),
        ?button,
      ],
    );
  }
}

class _Full extends StatelessWidget {
  const _Full({required this.x});

  final _Ctx x;

  Widget _fact(BuildContext context, String label, String value) {
    final AppColors c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 320),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(label, style: context.type.caption.copyWith(color: c.textMuted)),
          Text(value, style: context.type.body.copyWith(color: c.textPrimary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PersonCardData d = x.d;
    final PersonNextBooking? next = d.nextBooking;
    final String consent = switch (d.whatsappConsent) {
      'agreed' => PatientsStrings.cardConsentYes.tr(),
      'refused' => PatientsStrings.cardConsentNo.tr(),
      _ => PatientsStrings.cardConsentUnknown.tr(),
    };
    final String invoices = d.owedMinor > 0
        ? PatientsStrings.nbaCollect.tr(args: <String>[_money(d, d.owedMinor)])
        : (d.owedMinor < 0
              ? PatientsStrings.cardCredit.tr(args: <String>[_money(d, -d.owedMinor)])
              : PatientsStrings.cardSettled.tr());
    // A plan-only agreement is no invoice debt, yet the patient has 2,000.00 due on it: say both (QA2 F48).
    final String balance = d.planDueMinor > 0
        ? '$invoices · ${PatientsStrings.cardOnPlan.tr(args: <String>[_money(d, d.planDueMinor)])}'
        : invoices;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: AppSection(
        key: const ValueKey<String>('person_card'),
        title: PatientsStrings.cardTitle.tr(),
        icon: AppIcons.user,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            _NextStep(x: x),
            _QuickActions(x: x),
            Wrap(
              spacing: AppSizes.s24,
              runSpacing: AppSizes.s12,
              children: <Widget>[
                _fact(context, PatientsStrings.cardFirstFrom.tr(), _sourceText(d.firstSource)),
                if (!d.lastSource.isEmpty)
                  _fact(context, PatientsStrings.cardLastFrom.tr(), _sourceText(d.lastSource)),
                if (d.since != null)
                  _fact(context, PatientsStrings.cardSince.tr(), _date(context, d.since!)),
                _fact(
                  context,
                  PatientsStrings.cardLastVisit.tr(),
                  d.lastVisit == null
                      ? PatientsStrings.cardNever.tr()
                      : _date(context, d.lastVisit!.toLocal()),
                ),
                _fact(
                  context,
                  PatientsStrings.cardNextBooking.tr(),
                  next == null
                      ? PatientsStrings.cardNoBooking.tr()
                      : <String>[
                          _date(context, next.date),
                          if (next.starts != null) next.starts!,
                        ].join(' '),
                ),
                if (d.noShows > 0)
                  _fact(
                    context,
                    PatientsStrings.tlNoShow.tr(),
                    PatientsStrings.cardNoShows.tr(args: <String>['${d.noShows}']),
                  ),
                _fact(
                  context,
                  PatientsStrings.cardAssigned.tr(),
                  d.ownerName ?? PatientsStrings.cardNobody.tr(),
                ),
                if (x.canSeeMoney) _fact(context, PatientsStrings.cardBalance.tr(), balance),
                _fact(
                  context,
                  PatientsStrings.cardWhatsapp.tr(),
                  d.doNotMessage ? PatientsStrings.cardNoMessages.tr() : consent,
                ),
                if (d.lastNote != null)
                  _fact(context, PatientsStrings.cardLastNote.tr(), d.lastNote!),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Compact extends StatelessWidget {
  const _Compact({required this.x, this.onOpenFile});

  final _Ctx x;
  final VoidCallback? onOpenFile;

  @override
  Widget build(BuildContext context) {
    final PersonCardData d = x.d;
    final AppColors c = context.colors;
    final VoidCallback open = onOpenFile ?? () => context.go(AppRoutes.patient(d.id));
    return AppCard(
      key: const ValueKey<String>('person_card_compact'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(
                  d.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title.copyWith(color: c.textPrimary),
                ),
              ),
              if (d.stage case final PersonStage st) PersonStageChip(stage: st),
            ],
          ),
          Text(
            <String>[PatientsStrings.cardFirstFrom.tr(), _sourceText(d.firstSource)].join(': '),
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
          if (d.tags.isNotEmpty)
            Wrap(
              spacing: AppSizes.s4,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                for (final String t in d.tags.take(4)) AppStatusChip(label: _tagName(context, t)),
              ],
            ),
          _NextStep(x: x, openFile: open),
          _QuickActions(x: x),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('person_card_open'),
              label: PatientsStrings.actOpen.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: open,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tags come as `arabic|english`.
String _tagName(BuildContext context, String t) {
  final List<String> parts = t.split('|');
  if (parts.length < 2) {
    return t;
  }
  return context.locale.languageCode == 'ar' ? parts.first : parts.last;
}

//══════════════════════════════════════════════
// DIALOGS
//══════════════════════════════════════════════

void _report(BuildContext context, Failure? f, String done) {
  if (!context.mounted) {
    return;
  }
  AppToast.show(
    context,
    message: f == null ? done.tr() : f.messageKey.tr(),
    tone: f == null ? AppTone.success : AppTone.danger,
  );
  if (f == null) {
    Navigator.of(context).pop();
  }
}

const List<String> _outcomes = <String>[
  'reached',
  'booked',
  'no_answer',
  'not_interested',
  'wrong_number',
];

class _CallDialog extends StatefulWidget {
  const _CallDialog({required this.name});

  final String name;

  @override
  State<_CallDialog> createState() => _CallDialogState();
}

class _CallDialogState extends State<_CallDialog> {
  String _outcome = 'reached';
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final Failure? f = await context.read<PersonCardCubit>().logCall(_outcome, note: _note.text);
    if (mounted) {
      _report(context, f, PatientsStrings.callSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = context.watch<PersonCardCubit>().state.busy;
    return AppDialog(
      title: PatientsStrings.callTitle.tr(args: <String>[widget.name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<String>(
            key: const ValueKey<String>('call_outcome'),
            label: PatientsStrings.callOutcome.tr(),
            segments: <AppSegment<String>>[
              for (final String o in _outcomes)
                AppSegment<String>(value: o, label: TimelineEngineLabels.outcome(o)),
            ],
            value: _outcome,
            onChanged: (String v) => setState(() => _outcome = v),
          ),
          AppTextField(
            key: const ValueKey<String>('call_note'),
            controller: _note,
            label: PatientsStrings.callNote.tr(),
            maxLength: 300,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('call_save'),
          label: CommonStrings.save.tr(),
          isLoading: busy,
          onPressed: () => unawaited(_save()),
        ),
      ],
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.name});

  final String name;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty) {
      return;
    }
    final Failure? f = await context.read<PersonCardCubit>().addNote(_text.text);
    if (mounted) {
      _report(context, f, PatientsStrings.noteSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = context.watch<PersonCardCubit>().state.busy;
    return AppDialog(
      title: PatientsStrings.noteTitle.tr(args: <String>[widget.name]),
      body: AppTextField(
        key: const ValueKey<String>('note_text'),
        controller: _text,
        label: PatientsStrings.noteLabel.tr(),
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        maxLength: 1000,
        onChanged: (_) => setState(() {}),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('note_save'),
          label: CommonStrings.save.tr(),
          isLoading: busy,
          onPressed: _text.text.trim().isEmpty ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

enum _When { today, tomorrow, week }

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({required this.name, required this.today});

  final String name;
  final DateTime today;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  late final TextEditingController _what = TextEditingController(
    text: PatientsStrings.taskDefault.tr(),
  );
  final TextEditingController _note = TextEditingController();
  _When _when = _When.today;

  @override
  void dispose() {
    _what.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final DateTime now = context.read<ClockService>().now();
    final DateTime due = switch (_when) {
      _When.today => now,
      _When.tomorrow => now.add(const Duration(days: 1)),
      _When.week => now.add(const Duration(days: 7)),
    };
    final Failure? f = await context.read<PersonCardCubit>().addTask(
      _what.text,
      due: due,
      note: _note.text,
    );
    if (mounted) {
      _report(context, f, PatientsStrings.taskSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = context.watch<PersonCardCubit>().state.busy;
    final bool empty = _what.text.trim().isEmpty;
    return AppDialog(
      title: PatientsStrings.taskTitle.tr(args: <String>[widget.name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('task_what'),
            controller: _what,
            label: PatientsStrings.taskWhat.tr(),
            maxLength: 120,
            onChanged: (_) => setState(() {}),
          ),
          AppSegmented<_When>(
            key: const ValueKey<String>('task_when'),
            label: PatientsStrings.taskWhen.tr(),
            segments: <AppSegment<_When>>[
              AppSegment<_When>(value: _When.today, label: PatientsStrings.taskToday.tr()),
              AppSegment<_When>(value: _When.tomorrow, label: PatientsStrings.taskTomorrow.tr()),
              AppSegment<_When>(value: _When.week, label: PatientsStrings.taskNextWeek.tr()),
            ],
            value: _when,
            onChanged: (_When v) => setState(() => _when = v),
          ),
          AppTextField(
            key: const ValueKey<String>('task_note'),
            controller: _note,
            label: PatientsStrings.callNote.tr(),
            maxLength: 300,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('task_save'),
          label: CommonStrings.save.tr(),
          isLoading: busy,
          onPressed: empty ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}
