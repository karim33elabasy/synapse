import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/presentation/expense_form_sheet.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/registry/guide_triggers.dart';
import 'package:synapse/features/guide/presentation/close_day_check.dart';
import 'package:synapse/features/guide/presentation/manager/next_steps_cubit.dart';
import 'package:synapse/features/guide/presentation/next_steps_panel.dart';
import 'package:synapse/features/guide/presentation/widgets/help_switch.dart';
import 'package:synapse/features/setup/presentation/practice/practice_launcher.dart';

/// Hosts "Next steps" on the desk: owns its cubit and this PC's cash day, feeds them the desk,
/// sync and licence state, and runs each step's action with the screens that already exist.
class NextStepsHost extends StatefulWidget {
  const NextStepsHost({
    required this.create,
    required this.now,
    required this.onAttention,
    this.cash,
    this.branchId,
    this.fmt,
    this.onProblem,
    this.doctorName,
    this.changeText,
    this.onAlt,
    this.onCall,
    super.key,
  });

  final NextStepsCubit Function() create;
  final DateTime now;

  /// The desk's own handler for an attention line (the same as its old "Do now" list).
  final Future<void> Function(DoNowItem item) onAttention;
  final CashFactory? cash;
  final String? branchId;
  final String Function(num minor)? fmt;
  final ValueChanged<DoNowItem>? onProblem;
  final String? Function(String doctorId)? doctorName;
  final String? Function(DoNowItem item)? changeText;

  /// The second button of a message line (specs/016 US5).
  final ValueChanged<DoNowItem>? onAlt;

  /// The third button of a website request line.
  final ValueChanged<DoNowItem>? onCall;

  @override
  State<NextStepsHost> createState() => _NextStepsHostState();
}

class _NextStepsHostState extends State<NextStepsHost> {
  late final NextStepsCubit _cubit = widget.create()..start();
  late final CashDayCubit? _cashDay = widget.cash?.createCubit();
  StreamSubscription<CashDayState>? _cashSub;

  @override
  void initState() {
    super.initState();
    final CashDayCubit? c = _cashDay;
    if (c != null) {
      _cashSub = c.stream.listen(_onCash);
      _onCash(c.state);
    }
    if (widget.fmt != null) {
      _cubit.money((int m) => widget.fmt!(m));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cubit.language(context.locale.languageCode);
    _feedAccess();
    _feedDesk();
    _feedSync();
    _feedLicence();
  }

  @override
  void didUpdateWidget(NextStepsHost old) {
    super.didUpdateWidget(old);
    if (widget.fmt != null && widget.fmt != old.fmt) {
      _cubit.money((int m) => widget.fmt!(m));
    }
  }

  @override
  void dispose() {
    unawaited(_cashSub?.cancel());
    unawaited(_cashDay?.close());
    unawaited(_cubit.close());
    super.dispose();
  }

  void _onCash(CashDayState s) {
    final CashDayView? d = s.day;
    _cubit.cash(
      GuideCashFacts(
        known: s.loaded,
        open: d != null,
        dayId: d?.day.id,
        openedBy: d?.day.openedBy,
        openedByName: memberNameLabel(d?.openedByName ?? ''),
        openedAt: d?.day.openedAt,
      ),
    );
  }

  T? _read<T>() {
    try {
      return context.read<T>();
    } on Object {
      return null;
    }
  }

  void _feedAccess() {
    final SessionState? s = _read<SessionBloc>()?.state;
    final CurrentMember? m = s is SessionUnlocked ? s.member : null;
    _cubit.access(
      GuideAccess(
        memberId: m?.memberId,
        permissions: <String>{
          for (final Permission p in m?.permissions ?? const <Permission>{}) p.value,
        },
        all: m?.roleKey == RoleKey.owner,
      ),
      branchId: widget.branchId,
    );
  }

  void _feedDesk() {
    final DeskCubit? d = _read<DeskCubit>();
    if (d != null) {
      _cubit.desk(d.state);
    }
  }

  void _feedSync() {
    final StreamState<SyncStatusEntity>? s = _read<SyncStatusCubit>()?.state;
    if (s is SuccessStreamState<SyncStatusEntity>) {
      _cubit.sync(lastContact: s.data.lastContactAt, issues: s.data.issueCount);
    }
  }

  void _feedLicence() {
    final LicenceView? v = _read<LicenceCubit>()?.state;
    _cubit.licence(v?.rule.daysLeft);
  }

  Future<void> _run(GuideCard card, GuideStep step) async {
    final GuideSubject s = card.subject;
    switch (step.action) {
      case 'attention':
        final DoNowItem? i = card.item;
        if (i != null) {
          await widget.onAttention(i);
        }
      case 'open_file' || 'complete_profile':
        if (s.contactId != null) {
          unawaited(context.push(AppRoutes.patient(s.contactId!)));
        }
      case 'collect' || 'checkout' || 'practice_collect':
        final DoNowItem? toPay = _toPayOf(s.contactId);
        if (toPay != null) {
          await widget.onAttention(toPay);
        } else if (s.contactId != null) {
          unawaited(context.push(AppRoutes.patient(s.contactId!)));
        }
      case 'record_visit':
        final String? branch = widget.branchId;
        if (s.contactId != null && s.doctorId != null && branch != null) {
          await openRecordVisit(
            context,
            contactId: s.contactId!,
            patientName: s.values['patient'] ?? '',
            doctorId: s.doctorId!,
            branchId: branch,
            appointmentId: s.appointmentId,
          );
        }
      case 'book_next' || 'practice_book':
        await openBookSheet(context, doctorId: s.doctorId);
      case 'open_queue' || 'practice_queue':
        context.go(s.doctorId == null ? AppRoutes.queue : AppRoutes.queueOf(s.doctorId!));
      case 'open_day':
        await openCashDay(context);
      case 'close_day':
        await _closeDay(card);
      case 'open_absence' || 'open_calls':
        final DoNowItem? i =
            s.itemOf(
              step.action == 'open_absence' ? DoNowKind.absenceDecide : DoNowKind.absenceCalls,
            ) ??
            (s.items.isEmpty ? null : s.items.first);
        if (i != null) {
          await widget.onAttention(i);
        }
      case 'open_calls_list':
        final DoNowItem? call = _firstCall();
        if (call != null) {
          await widget.onAttention(call);
        }
      case 'open_sync_issues':
        unawaited(context.push(AppRoutes.syncAttention));
      case 'open_licence':
        unawaited(context.push(AppRoutes.settingsLicence));
      case 'call_doctor':
        if (s.doctorId != null) {
          context.go(AppRoutes.queueOf(s.doctorId!));
        }
      case 'send_to_cashier':
        AppToast.show(
          context,
          message: GuideStrings.sendToCashierToast.tr(args: <String>[s.values['patient'] ?? '']),
        );
      case 'practice_new_patient':
        context.go(AppRoutes.patients);
      case 'practice_desk':
        break;
      case 'start_for_real':
        _cubit.practiceEnded();
        await PracticeLauncher.startForReal();
      case 'pay_doctors':
        context.go(AppRoutes.money);
      case 'record_expense':
        await _recordExpense(GuideTriggers.expenseTemplateOf(s));
      case 'open_doctor_pay':
        if (s.doctorId != null) {
          context.go(AppRoutes.doctorPayOf(s.doctorId!));
        }
      case 'tick':
        break;
    }
    // A step the data cannot confirm is ticked once its action has been started.
    if (step.manual && mounted) {
      await _cubit.mark(card, step);
    }
  }

  /// Opens the full expense form filled in from the due monthly bill (specs/014 US4).
  Future<void> _recordExpense(String templateId) async {
    if (!getIt.isRegistered<WatchExpenseTemplatesUsecase>()) {
      return;
    }
    final ExpenseTemplate? t =
        (await getIt<WatchExpenseTemplatesUsecase>()(params: const NoParams()).first).fold(
          (_) => null,
          (List<ExpenseTemplate> l) =>
              l.where((ExpenseTemplate x) => x.id == templateId).firstOrNull,
        );
    if (t != null && mounted) {
      await openExpenseForm(context, template: t);
    }
  }

  Future<void> _closeDay(GuideCard card) async {
    final CashDayView? day = _cashDay?.state.day;
    if (day == null) {
      return;
    }
    final int waiting = int.tryParse(card.subject.values['count'] ?? '') ?? 0;
    if (waiting > 0) {
      final CloseDayChoice choice = await askCloseWithWaiting(context, waiting);
      if (!mounted) {
        return;
      }
      if (choice == CloseDayChoice.openQueue) {
        context.go(AppRoutes.queue);
        return;
      }
      if (choice == CloseDayChoice.cancel) {
        return;
      }
    }
    await showCloseDaySheet(context, day: day);
  }

  DoNowItem? _toPayOf(String? contactId) {
    final DeskCubit? d = _read<DeskCubit>();
    for (final DoNowItem i in d?.state.doNow ?? const <DoNowItem>[]) {
      if (i.kind == DoNowKind.toPay && (contactId == null || i.subjectId.contains(contactId))) {
        return i;
      }
    }
    return null;
  }

  DoNowItem? _firstCall() {
    for (final DoNowItem i in _read<DeskCubit>()?.state.doNow ?? const <DoNowItem>[]) {
      if (i.kind == DoNowKind.reminderCall || i.kind == DoNowKind.changeCall) {
        return i;
      }
    }
    return null;
  }

  Future<void> _skip(GuideCard card, GuideStep step) async {
    await _cubit.mark(card, step, skipped: true);
  }

  @override
  Widget build(BuildContext context) {
    final DeskCubit? desk = _read<DeskCubit>();
    final HelpMode? help = getIt.isRegistered<HelpMode>() ? getIt<HelpMode>() : null;
    Widget panel(bool hints) => BlocBuilder<NextStepsCubit, NextStepsState>(
      bloc: _cubit,
      builder: (BuildContext context, NextStepsState s) => NextStepsPanel(
        state: s,
        now: widget.now,
        fmt: widget.fmt,
        showHints: hints,
        onStep: (GuideCard c, GuideStep st) => unawaited(_run(c, st)),
        onSkip: (GuideCard c, GuideStep st) => unawaited(_skip(c, st)),
        onAttention: (DoNowItem i) => unawaited(widget.onAttention(i)),
        onProblem: widget.onProblem,
        doctorName: widget.doctorName,
        changeText: widget.changeText,
        onAlt: widget.onAlt,
        onCall: widget.onCall,
        upcoming: desk?.state.upcoming ?? const <DoNowItem>[],
        trailing: PracticeSandbox.active.value
            ? AppStatusChip(label: GuideStrings.flowPracticeTitle.tr(), tone: AppTone.warning)
            : const HelpSwitch(compact: true),
      ),
    );
    Widget body = help == null
        ? panel(false)
        : ValueListenableBuilder<bool>(
            valueListenable: help,
            builder: (BuildContext _, bool on, Widget? _) => panel(on),
          );
    if (desk != null) {
      body = BlocListener<DeskCubit, DeskState>(
        bloc: desk,
        listener: (BuildContext _, DeskState s) => _cubit.desk(s),
        child: body,
      );
    }
    final SyncStatusCubit? sync = _read<SyncStatusCubit>();
    if (sync != null) {
      body = BlocListener<SyncStatusCubit, StreamState<SyncStatusEntity>>(
        bloc: sync,
        listener: (BuildContext _, StreamState<SyncStatusEntity> s) => _feedSync(),
        child: body,
      );
    }
    final LicenceCubit? licence = _read<LicenceCubit>();
    if (licence != null) {
      body = BlocListener<LicenceCubit, LicenceView>(
        bloc: licence,
        listener: (BuildContext _, LicenceView v) => _cubit.licence(v.rule.daysLeft),
        child: body,
      );
    }
    return body;
  }
}
