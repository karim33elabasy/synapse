import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/booking_rules_card.dart';
import 'package:synapse/features/booking/presentation/widgets/doctor_day_list.dart';
import 'package:synapse/features/booking/presentation/widgets/doctor_picker_field.dart';
import 'package:synapse/features/booking/presentation/widgets/extra_reason_picker.dart';
import 'package:synapse/features/booking/presentation/widgets/period_list.dart';
import 'package:synapse/features/booking/presentation/widgets/visit_advice_card.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:uuid/uuid.dart';

/// Opens the Book sheet (specs/004 ui-contract "Book"). [patient] is preselected when given.
Future<void> showBookSheet(
  BuildContext context, {
  required BookCubit Function() createCubit,
  PatientSummaryEntity? patient,
  Future<PatientSummaryEntity?> Function(BuildContext context, {String? query})? onNewPatient,
  String? doctorId,
  DateTime? day,
  AppointmentKind? kind,
  ApprovalAsker? approvals,
  WalkInOpener? onWalkIn,
  AppointmentSource? source,
  ValueChanged<String>? onBooked,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => BlocProvider<BookCubit>(
      create: (_) =>
          createCubit()
            ..start(patient: patient, doctorId: doctorId, day: day, kind: kind, source: source),
      child: BookSheet(
        onClose: () => Navigator.of(sheet).pop(),
        onNewPatient: onNewPatient,
        approvals: approvals,
        onWalkIn: onWalkIn,
        onBooked: onBooked,
      ),
    ),
  );
}

/// Opens today's walk-in flow for a doctor (and the patient already chosen), from outside the sheet.
typedef WalkInOpener =
    Future<void> Function({required String doctorId, PatientSummaryEntity? patient});

/// Time of day text in the clinic's clock.
String clockText(int minutes) =>
    TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

String _codeAndPhone(PatientSummaryEntity p) => '${p.code} · ${p.phone}';

String _dayText(DateTime d, String lang) => AppFormat.weekdayDate(d, lang);

/// One day of the day picker: weekday, date and how many free times are left.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.choice,
    required this.isToday,
    required this.selected,
    required this.lang,
    required this.onPressed,
  });

  final DayChoice choice;
  final bool isToday;
  final bool selected;
  final String lang;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool off = !choice.works;
    final bool full = choice.free == 0 && !choice.open;
    final String status = off
        ? BookingStrings.dayOff.tr()
        : full
        ? BookingStrings.dayFull.tr()
        : choice.free == 0
        ? BookingStrings.dayOpen.tr()
        : BookingStrings.dayFree.tr(args: <String>['${choice.free}']);
    final Color fg = selected ? c.primary : (off ? c.textMuted : c.textPrimary);
    return AppPressable(
      key: ValueKey<String>('book_day_${choice.day.month}_${choice.day.day}'),
      onPressed: off ? null : onPressed,
      builder: (BuildContext _, PressState _) => Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : c.surface,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
          border: Border.all(color: selected ? c.primary : c.border),
        ),
        // The card's height is fixed by the day strip; the three lines shrink a little
        // instead of overflowing (tight strips, larger system text).
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                isToday
                    ? BookingStrings.today.tr()
                    : AppFormat.weekday(choice.day, lang, short: true),
                style: context.type.caption.copyWith(color: fg),
              ),
              Text(choice.day.day.toString(), style: context.type.title.copyWith(color: fg)),
              Text(
                status,
                style: context.type.caption.copyWith(
                  color: off ? c.textMuted : (full ? c.warning : c.success),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BookSheet extends StatefulWidget {
  const BookSheet({
    required this.onClose,
    this.onNewPatient,
    this.approvals,
    this.onWalkIn,
    this.onBooked,
    super.key,
  });

  final VoidCallback onClose;

  /// Called with the new booking's id once it is saved (a website request is closed by it).
  final ValueChanged<String>? onBooked;
  final ApprovalAsker? approvals;

  /// Opens today's walk-in flow; null when this route cannot add walk-ins.
  final WalkInOpener? onWalkIn;
  final Future<PatientSummaryEntity?> Function(BuildContext context, {String? query})? onNewPatient;

  @override
  State<BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<BookSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _otherDay = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _notes.dispose();
    _otherDay.dispose();
    super.dispose();
  }

  /// What Save still needs, as one plain sentence (constitution VI).
  String _missingLabel(BookMissing m) => switch (m) {
    BookMissing.patient => BookingStrings.needPatient,
    BookMissing.specialty => BookingStrings.needSpecialty,
    BookMissing.doctor => BookingStrings.needDoctor,
    BookMissing.time => BookingStrings.needTime,
    BookMissing.period => BookingStrings.needPeriod,
  }.tr();

  /// Saves by the doctor's system: a time (fixed time, mixed) or a period (period, booking order).
  void _save(BookCubit cubit, {bool confirmed = false}) =>
      unawaited(cubit.submit(notes: _notes.text, sameDayConfirmed: confirmed));

  /// "Add the patient to today's queue now" for a walk-in-only doctor: the walk-in flow takes over.
  void _walkIn(BookState s) {
    final WalkInOpener? open = widget.onWalkIn;
    final DoctorEntity? d = s.doctor;
    if (open == null || d == null) {
      return;
    }
    widget.onClose();
    unawaited(open(doctorId: d.id, patient: s.patient));
  }

  /// The confirmation in the doctor's own system: the time, the period's hours, or the number.
  String _savedText(BookState state, String lang) {
    final String patient = state.patient?.fullName ?? '';
    final String day = _dayText(state.day!, lang);
    final String doctor = state.doctor?.displayName ?? '';
    final PeriodEntity? p = state.period;
    if (state.time == null && p != null) {
      final int? estimate = state.savedPlace == null ? null : state.estimateFor(state.savedPlace!);
      final String about = estimate == null
          ? ''
          : ' ${BookingStrings.savedEstimate.tr(args: <String>[clockText(estimate)])}';
      if (state.savedNo != null) {
        return BookingStrings.savedOrder.tr(
              args: <String>[patient, day, '${state.savedNo}', clockText(p.startsMin), doctor],
            ) +
            about;
      }
      return BookingStrings.savedPeriod.tr(
            args: <String>[
              patient,
              day,
              clockText(p.startsMin),
              clockText(p.startsMin + p.lengthMin),
              doctor,
            ],
          ) +
          about;
    }
    return BookingStrings.saved.tr(
      args: <String>[patient, day, clockText(state.time?.startsMin ?? 0), doctor],
    );
  }

  String? _extraId;

  /// "Add extra": a reason first; when the clinic needs approval, the request goes out before booking.
  Future<void> _addExtra(BookCubit cubit) async {
    final BookState s = cubit.state;
    final ExtraReason? reason = await showExtraReasonDialog(context);
    if (reason == null || !mounted) {
      return;
    }
    if (s.decision != BookDecision.fullNeedsApproval) {
      await cubit.savePeriod(
        notes: _notes.text,
        overbook: true,
        extraReasonCode: reason.code,
        extraReasonText: reason.text,
      );
      return;
    }
    final ApprovalAsker? asker = widget.approvals;
    final String? branchId = s.branchId;
    if (asker == null || branchId == null || s.day == null) {
      return;
    }
    // Kept so a second tap after a manager approved elsewhere finds that approval again.
    final String id = _extraId ??= const Uuid().v4();
    final String? approvalId = await asker.ask(
      context,
      kind: ApprovalKind.overbook,
      entity: 'appointments',
      entityId: id,
      branchId: branchId,
      summary: ApprovalStrings.approvalOverbookSubject.tr(
        args: <String>[s.doctor?.displayName ?? '', _dayText(s.day!, context.locale.languageCode)],
      ),
      reason: reason.text ?? extraReasonLabelKey(reason.code).tr(),
    );
    if (approvalId == null || !mounted) {
      return;
    }
    await cubit.savePeriod(
      notes: _notes.text,
      overbook: true,
      extraReasonCode: reason.code,
      extraReasonText: reason.text,
      extraApprovalId: approvalId,
      appointmentId: id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocConsumer<BookCubit, BookState>(
      listenWhen: (BookState a, BookState b) =>
          a.savedId != b.savedId || (!a.sameDayAsked && b.sameDayAsked),
      listener: (BuildContext context, BookState state) async {
        final BookCubit cubit = context.read<BookCubit>();
        if (state.savedId != null) {
          widget.onClose();
          widget.onBooked?.call(state.savedId!);
          AppToast.show(context, tone: AppTone.success, message: _savedText(state, lang));
          return;
        }
        if (state.sameDayAsked) {
          final bool yes = await showAppConfirm(
            context,
            title: BookingStrings.sameDayTitle.tr(),
            body: BookingStrings.sameDay.tr(),
            confirmLabel: BookingStrings.sameDayContinue.tr(),
            cancelLabel: CommonStrings.back.tr(),
          );
          if (yes) {
            _save(cubit, confirmed: true);
          }
        }
      },
      builder: (BuildContext context, BookState state) {
        final BookCubit cubit = context.read<BookCubit>();
        final bool ready = state.policyReady;
        final bool walkInOnly = ready && state.walkInOnly;
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _save(cubit),
          },
          child: AppSideSheet(
            title: BookingStrings.bookTitle.tr(),
            closeTooltip: CommonStrings.back.tr(),
            onCloseRequested: widget.onClose,
            footer: Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                if (state.missing != null)
                  Expanded(
                    child: AppStatusChip(
                      key: const ValueKey<String>('book_missing'),
                      label: _missingLabel(state.missing!),
                      tone: AppTone.warning,
                      icon: AppIcons.warning,
                    ),
                  )
                else if (walkInOnly)
                  Expanded(
                    child: AppStatusChip(
                      key: const ValueKey<String>('book_walk_in_only_footer'),
                      label: BookingStrings.walkInOnlyFooter.tr(),
                      tone: AppTone.info,
                    ),
                  )
                else
                  const Spacer(),
                if (walkInOnly)
                  AppButton(
                    key: const ValueKey<String>('book_walk_in_now'),
                    label: BookingStrings.walkInOnlyAdd.tr(),
                    disabledReason: LicenceWriteScope.canWrite(context)
                        ? null
                        : LicenceStrings.readOnlySaveReason.tr(),
                    onPressed: widget.onWalkIn == null || !LicenceWriteScope.canWrite(context)
                        ? null
                        : () => _walkIn(state),
                  )
                else
                  AppButton(
                    key: const ValueKey<String>('book_save'),
                    label: BookingStrings.save.tr(),
                    isLoading: state.busy,
                    shortcutHint: 'Ctrl+Enter',
                    disabledReason: LicenceWriteScope.canWrite(context)
                        ? null
                        : LicenceStrings.readOnlySaveReason.tr(),
                    onPressed: state.busy || !LicenceWriteScope.canWrite(context)
                        ? null
                        : () => _save(cubit),
                  ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                if (state.failure != null)
                  AppStatusChip(
                    label: state.failure!.text(context.locale.languageCode),
                    tone: AppTone.danger,
                  ),
                _patientField(context, cubit, state),
                if (state.loadedLists && state.doctors.isEmpty)
                  _guide(
                    context,
                    BookingStrings.noDoctorsYet.tr(),
                    BookingStrings.goToDoctors.tr(),
                    AppRoutes.doctors,
                  ),
                if (state.branches.length > 1)
                  AppSelect<DoctorBranchEntity>(
                    key: const ValueKey<String>('book_branch'),
                    label: BookingStrings.fieldBranch.tr(),
                    items: state.branches,
                    labelOf: (DoctorBranchEntity b) => b.name,
                    value: state.branches
                        .where((DoctorBranchEntity b) => b.id == state.branchId)
                        .firstOrNull,
                    placeholder: BookingStrings.fieldBranch.tr(),
                    onChanged: (DoctorBranchEntity b) => cubit.chooseBranch(b.id),
                  ),
                if (state.branchDoctors.isNotEmpty)
                  DoctorPickerField(
                    keyPrefix: 'book',
                    picker: state.picker,
                    selected: state.doctor,
                    byApp: state.doctorByApp,
                    onSpecialty: cubit.chooseDepartment,
                    onTodayOnly: cubit.chooseTodayOnly,
                    onSearch: cubit.searchDoctors,
                    onDoctor: cubit.chooseDoctor,
                  ),
                if (ready) _rulesCard(context, cubit, state, lang),
                if (walkInOnly)
                  _walkInOnlyCard(context, state)
                else if (state.doctor == null || ready) ...<Widget>[
                  _dayField(context, cubit, state, lang),
                  if (cubit.watchDoctorDayUsecase != null &&
                      state.doctor != null &&
                      state.day != null)
                    DoctorDayList(
                      // A new doctor or day starts from its own open or closed state.
                      key: ValueKey<String>('book_day_list_${state.doctor!.id}_${state.day}'),
                      appointments: state.doctorDayLive,
                      doctorName: state.doctor!.displayName,
                      dayText: _dayText(state.day!, lang),
                      clock: clockText,
                    ),
                  if (ready && state.showsTimes) _timeField(cubit, state),
                  if (ready && state.showsPeriods && state.day != null)
                    _periodField(context, cubit, state),
                ],
                if (!walkInOnly) ..._visitFields(context, cubit, state, lang),
              ],
            ),
          ),
        );
      },
    );
  }

  /// "How Dr X takes bookings", with each rule's source (doctor > department > branch > institution).
  Widget _rulesCard(BuildContext context, BookCubit cubit, BookState state, String lang) {
    final DoctorEntity d = state.doctor!;
    final String? dep = state.departments
        .where((DepartmentEntity x) => x.id == d.departmentId)
        .firstOrNull
        ?.displayName(lang);
    final String? branch = state.branches
        .where((DoctorBranchEntity b) => b.id == state.branchId)
        .firstOrNull
        ?.name;
    return BookingRulesCard(
      key: ValueKey<String>('book_rules_${d.id}'),
      doctorName: d.displayName,
      settings: state.settings,
      departmentName: dep,
      branchName: branch,
      canOverbook: cubit.member?.can(Permission.appointmentsOverbook) ?? false,
    );
  }

  /// A walk-in-only doctor: no day and no time, only today's queue.
  Widget _walkInOnlyCard(BuildContext context, BookState state) {
    return AppCard(
      key: const ValueKey<String>('book_walk_in_only'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            BookingStrings.walkInOnlyBody.tr(args: <String>[state.doctor?.displayName ?? '']),
            style: context.type.bodyStrong,
          ),
          if (widget.onWalkIn != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('book_walk_in_card_action'),
                label: BookingStrings.walkInOnlyAdd.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: LicenceWriteScope.canWrite(context) ? () => _walkIn(state) : null,
              ),
            ),
          Text(BookingStrings.walkInOnlyOtherDay.tr(), style: context.type.caption),
        ],
      ),
    );
  }

  /// The period step (period, booking order): no exact time; booking order shows the next number.
  Widget _periodField(BuildContext context, BookCubit cubit, BookState state) {
    final bool numbered = state.placePeriods.any(
      (PeriodDay x) => x.period.policyOr(state.settings.policy) == BookingPolicy.bookingOrder,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        PeriodList(
          periods: state.placePeriods,
          max: state.settings.periodMax,
          selectedId: state.period?.id,
          decision: state.decision,
          clock: clockText,
          nextNoOf: numbered ? state.nextNoIn : null,
          onChoose: cubit.choosePeriod,
          onAddExtra: () => unawaited(_addExtra(cubit)),
        ),
        Text(
          (numbered ? BookingStrings.orderHint : BookingStrings.periodHint).tr(),
          style: context.type.caption,
        ),
      ],
    );
  }

  /// Visit type, how the booking came in and notes (every system that books ahead).
  List<Widget> _visitFields(BuildContext context, BookCubit cubit, BookState state, String lang) {
    return <Widget>[
      AppSegmented<AppointmentKind>(
        key: const ValueKey<String>('book_kind'),
        label: BookingStrings.fieldKind.tr(),
        value: state.kind,
        onChanged: cubit.chooseKind,
        segments: <AppSegment<AppointmentKind>>[
          AppSegment<AppointmentKind>(
            value: AppointmentKind.newVisit,
            label: BookingStrings.kindNew.tr(),
          ),
          AppSegment<AppointmentKind>(
            value: AppointmentKind.followUp,
            label: BookingStrings.kindFollowUp.tr(),
          ),
        ],
      ),
      _adviceLine(context, state, lang),
      // Where the booking came from: set from where the sheet was opened, one tap to correct
      // (review A item 16: never asked as a question).
      Wrap(
        key: const ValueKey<String>('book_source'),
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(BookingStrings.sourceFrom.tr(), style: context.type.label),
          for (final (AppointmentSource src, String label) in <(AppointmentSource, String)>[
            (AppointmentSource.desk, BookingStrings.sourceDesk),
            (AppointmentSource.phone, BookingStrings.sourcePhone),
            (AppointmentSource.whatsapp, BookingStrings.sourceWhatsapp),
          ])
            AppChip(
              key: ValueKey<String>('book_source_${src.value}'),
              label: label.tr(),
              selected: state.source == src,
              onPressed: () => cubit.chooseSource(src),
            ),
        ],
      ),
      AppTextField(
        key: const ValueKey<String>('book_notes'),
        controller: _notes,
        label: BookingStrings.fieldNotes.tr(),
        help: BookingStrings.notesHelp.tr(),
        maxLength: 500,
      ),
    ];
  }

  Widget _patientField(BuildContext context, BookCubit cubit, BookState state) {
    final PatientSummaryEntity? p = state.patient;
    if (p != null) {
      final AlertStrip strip = AlertStrip.of(alertKinds: p.alertKinds, canSeeDetails: false);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppListTile(
            key: const ValueKey<String>('book_patient_chosen'),
            title: p.fullName,
            subtitle: Text(_codeAndPhone(p), style: context.type.caption),
            trailing: AppButton(
              label: BookingStrings.changePatient.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () {
                cubit.choosePatient(null);
                _search.clear();
              },
            ),
          ),
          if (!strip.isEmpty) PatientAlertStrip(strip: strip),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('book_patient_search'),
          controller: _search,
          label: BookingStrings.fieldPatient.tr(),
          placeholder: BookingStrings.searchPatient.tr(),
          help: BookingStrings.patientSearchHelp.tr(),
          autofocus: true,
          onChanged: cubit.searchPatients,
        ),
        for (final PatientSummaryEntity r in state.patientResults)
          AppListTile(
            key: ValueKey<String>('book_patient_${r.id}'),
            title: r.fullName,
            subtitle: Text(_codeAndPhone(r), style: context.type.caption),
            onPressed: () => cubit.choosePatient(r),
          ),
        if (widget.onNewPatient != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('book_new_patient'),
              label: BookingStrings.newPatient.tr(),
              variant: AppButtonVariant.soft,
              onPressed: () async {
                // The text typed in the search prefills the new patient (review A item 1).
                final PatientSummaryEntity? created = await widget.onNewPatient!(
                  context,
                  query: _search.text,
                );
                if (created != null) {
                  cubit.choosePatient(created);
                }
              },
            ),
          ),
      ],
    );
  }

  /// Why the type was suggested, the service the visit opens with, and a note when reception changed it.
  Widget _adviceLine(BuildContext context, BookState state, String lang) {
    final VisitAdvice? a = state.advice;
    final DoctorEntity? d = state.doctor;
    if (a == null || d == null) {
      return const SizedBox.shrink();
    }
    final ServiceEntity? entry = state.entryService;
    return VisitAdviceCard(
      advice: a,
      doctorName: d.displayName,
      today: state.day,
      chosen: state.kind,
      opensWith: entry == null
          ? BookingStrings.opensWithNone.tr()
          : BookingStrings.opensWith.tr(args: <String>[entry.displayName(lang)]),
    );
  }

  Widget _dayField(BuildContext context, BookCubit cubit, BookState state, String lang) {
    final DateTime? today = state.today;
    if (today == null) {
      return const SizedBox.shrink();
    }
    if (state.doctor == null) {
      // "Specialty first" already says what to do next, right under the chips.
      return state.picker.waitsForSpecialty || state.branchDoctors.isEmpty
          ? const SizedBox.shrink()
          : Text(BookingStrings.chooseDoctorFirst.tr(), style: context.type.caption);
    }
    final List<DayChoice> days = state.dayChoices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(BookingStrings.fieldDay.tr(), style: context.type.label),
        if (days.isNotEmpty && days.every((DayChoice d) => !d.works))
          AppStatusChip(label: BookingStrings.noHoursYet.tr(), tone: AppTone.warning),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSizes.s8),
            itemBuilder: (BuildContext _, int i) => _DayCard(
              choice: days[i],
              isToday: i == 0,
              selected: state.day == days[i].day,
              lang: lang,
              onPressed: () => cubit.chooseDay(days[i].day),
            ),
          ),
        ),
        AppDateField(
          key: const ValueKey<String>('book_other_day'),
          controller: _otherDay,
          label: BookingStrings.otherDay.tr(),
          firstDate: today,
          lastDate: DateTime(today.year + 1, today.month, today.day),
          onDateParsed: (DateTime? d) {
            if (d != null && !d.isBefore(today)) {
              cubit.chooseDay(d);
            }
          },
        ),
        if (state.day != null) Text(_dayText(state.day!, lang), style: context.type.bodyStrong),
      ],
    );
  }

  /// What to do when a list is empty, instead of a picker with nothing in it.
  Widget _guide(BuildContext context, String message, String action, String route) {
    final GoRouter router = GoRouter.of(context);
    return AppCard(
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          Expanded(child: Text(message, style: context.type.body)),
          AppButton(
            label: action,
            variant: AppButtonVariant.secondary,
            onPressed: () {
              widget.onClose();
              router.go(route);
            },
          ),
        ],
      ),
    );
  }

  Widget _timeField(BookCubit cubit, BookState state) {
    if (state.doctor == null || state.day == null) {
      return const SizedBox.shrink();
    }
    if (state.freeTimes.isEmpty) {
      return AppStatusChip(label: BookingStrings.noFreeTimes.tr());
    }
    final bool mixed = state.settings.policy == BookingPolicy.mixed;
    final Map<PartOfDay, List<FreeTime>> groups = <PartOfDay, List<FreeTime>>{};
    for (final FreeTime t in state.freeTimes) {
      groups.putIfAbsent(t.part, () => <FreeTime>[]).add(t);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(BookingStrings.fieldTime.tr(), style: context.type.label),
        for (final MapEntry<PartOfDay, List<FreeTime>> g in groups.entries) ...<Widget>[
          Text(
            switch (g.key) {
              PartOfDay.morning => BookingStrings.partMorning,
              PartOfDay.afternoon => BookingStrings.partAfternoon,
              PartOfDay.evening => BookingStrings.partEvening,
            }.tr(),
            style: context.type.caption,
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final FreeTime t in g.value)
                AppChip(
                  key: ValueKey<String>('book_time_${t.startsMin}'),
                  label: t.overLimit
                      ? '${clockText(t.startsMin)} · ${BookingStrings.overLimit.tr()}'
                      : clockText(t.startsMin),
                  selected: state.time == t,
                  onPressed: () => cubit.chooseTime(t),
                ),
            ],
          ),
        ],
        if (mixed)
          Text(
            BookingStrings.rulesWalkInsYes.tr(),
            key: const ValueKey<String>('book_mixed_note'),
            style: context.type.caption,
          ),
      ],
    );
  }
}
