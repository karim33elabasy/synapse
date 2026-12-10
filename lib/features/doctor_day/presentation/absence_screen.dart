import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_call_bar.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_header_actions.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_money_step.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_select_bar.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/affected_row_tile.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/decision_menu.dart';

/// One absence and every booking it touches, grouped by day, here now first (specs/011 US1). The
/// list is a live query: every PC sees it, and a booking that syncs in later joins it.
class AbsenceScreen extends StatelessWidget {
  const AbsenceScreen({this.openCalls = false, super.key});

  /// Open the call list as soon as the absence is read (the Desk's "Call N patients").
  final bool openCalls;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AbsenceCubit, AbsenceViewState>(
      listenWhen: (AbsenceViewState a, AbsenceViewState b) =>
          openCalls && a.absence == null && b.absence != null,
      listener: (BuildContext context, AbsenceViewState s) => AbsenceCallBar.open(
        context,
        context.read<AbsenceCubit>().actions.calls,
        s.absence,
        s.doctorNames,
      ),
      child: _content(),
    );
  }

  Widget _content() {
    return BlocConsumer<AbsenceCubit, AbsenceViewState>(
      listenWhen: (AbsenceViewState a, AbsenceViewState b) =>
          b.outcome != null || b.actionFailure != null || b.notice != null,
      listener: (BuildContext context, AbsenceViewState s) {
        final AbsenceCubit cubit = context.read<AbsenceCubit>();
        if (s.outcome != null) {
          AppToast.show(
            context,
            message: sameForAllText(s.outcome!, s.lastChoice, s.doctorNames),
            tone: s.outcome!.notFit.isEmpty && s.outcome!.failed.isEmpty
                ? AppTone.success
                : AppTone.warning,
          );
        } else if (s.notice != null) {
          AppToast.show(context, message: absenceNoticeText(s.notice!), tone: AppTone.success);
        } else if (s.actionFailure != null) {
          AppToast.show(context, message: s.actionFailure!.messageKey.tr(), tone: AppTone.danger);
        }
        cubit.shown();
      },
      builder: (BuildContext context, AbsenceViewState s) {
        final AbsenceEntity? a = s.absence;
        if (s.failure != null && a == null) {
          return AppErrorState(
            message: s.failure!.messageKey.tr(),
            retryLabel: CommonStrings.back.tr(),
            onRetry: () => context.go(AppRoutes.doctors),
          );
        }
        if (s.missing) {
          return AppEmptyState(icon: AppIcons.calendar, title: DoctorsStrings.absUpcomingNone.tr());
        }
        if (a == null) {
          return const AppSkeleton();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(state: s, absence: a),
            Expanded(
              child: _Body(state: s, absence: a),
            ),
            if (s.selectedRows.isNotEmpty)
              AbsenceSelectBar(
                state: s,
                cubit: context.read<AbsenceCubit>(),
                written: absenceWritten(a),
              )
            else if (context.read<AbsenceCubit>().actions.calls != null &&
                (s.rows.isNotEmpty || a.isShift))
              AbsenceCallBar(
                rows: s.rows,
                actions: context.read<AbsenceCubit>().actions.calls!,
                absenceId: a.id,
                doctorName: s.doctorNames[a.doctorId] ?? '',
                shift: a.isShift,
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state, required this.absence});

  final AbsenceViewState state;
  final AbsenceEntity absence;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AbsenceCubit cubit = context.read<AbsenceCubit>();
    final String doctor = state.doctorNames[absence.doctorId] ?? '';
    final (String, AppTone) look = absenceStateLook(state.absenceState ?? AbsenceState.allDecided);
    final String note = (absence.reasonText ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppPageHeader(
          title: (absence.isShift ? DoctorsStrings.shiftScreenTitle : DoctorsStrings.absScreenTitle)
              .tr(args: <String>[doctor]),
          subtitle: absenceDatesText(absence, context.locale.languageCode),
          leading: AppIconButton(
            icon: AppIcons.chevronStart(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.doctors),
          ),
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AppStatusChip(
              key: const ValueKey<String>('absence_state'),
              label: look.$1,
              tone: look.$2,
            ),
            if (!absence.isShift)
              AppStatusChip(label: absenceReasonLabel(absence.reason), tone: AppTone.neutral),
            if (note.isNotEmpty)
              Text(note, style: context.type.body.copyWith(color: c.textSecondary)),
            if ((absence.endedReason ?? '').isNotEmpty)
              Text(absence.endedReason!, style: context.type.body.copyWith(color: c.textSecondary)),
            Text(
              state.rows.isEmpty
                  ? DoctorsStrings.absNoneAffected.tr()
                  : DoctorsStrings.absAffected.counted(state.rows.length),
              key: const ValueKey<String>('absence_affected_count'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ],
        ),
        if (!absence.isEnded && !absence.isShift && cubit.actions.canRecord)
          AbsenceHeaderActions(cubit: cubit, absence: absence, doctorName: doctor),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.state, required this.absence});

  final AbsenceViewState state;
  final AbsenceEntity absence;

  @override
  Widget build(BuildContext context) {
    if (state.loading) {
      return const AppSkeleton();
    }
    if (state.rows.isEmpty) {
      return AppEmptyState(icon: AppIcons.checkCircle, title: DoctorsStrings.absNoneAffected.tr());
    }
    final bool severalBranches =
        <String>{for (final AffectedRow r in state.rows) r.branchId}.length > 1;
    final String lang = context.locale.languageCode;
    return ListView(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s16, bottom: AppSizes.s24),
      children: <Widget>[
        for (final AffectedDay day in state.days)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
            child: AppCard(
              key: ValueKey<String>('absence_day_${day.date}'),
              child: _Day(day: day, lang: lang, showBranch: severalBranches, state: state),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.lang,
    required this.showBranch,
    required this.state,
  });

  final AffectedDay day;
  final String lang;
  final bool showBranch;
  final AbsenceViewState state;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AbsenceCubit cubit = context.read<AbsenceCubit>();
    final bool canDecide = cubit.actions.canDecide && !(state.absence?.isEnded ?? false);
    final DateTime? d = DateTime.tryParse(day.date);
    final bool open = day.rows.any((AffectedRow r) => r.decision == null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                DoctorsStrings.absDayCount.counted(
                  day.rows.length,
                  args: <String>[
                    d == null ? day.date : AppFormat.weekdayDate(d, lang),
                    '${day.rows.length}',
                  ],
                ),
                style: context.type.subtitle.copyWith(color: c.textPrimary),
              ),
            ),
            if (canDecide && open)
              AppChip(
                key: ValueKey<String>('absence_select_day_${day.date}'),
                label: DoctorsStrings.absSelectDay.tr(),
                onPressed: () => cubit.selectDay(day.date),
              ),
          ],
        ),
        for (int i = 0; i < day.rows.length; i++) ...<Widget>[
          if (i > 0) Container(height: 1, color: c.border),
          _Tile(row: day.rows[i], showBranch: showBranch, state: state, canDecide: canDecide),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.row,
    required this.showBranch,
    required this.state,
    required this.canDecide,
  });

  final AffectedRow row;
  final bool showBranch;
  final AbsenceViewState state;
  final bool canDecide;

  @override
  Widget build(BuildContext context) {
    final AbsenceCubit cubit = context.read<AbsenceCubit>();
    final AbsenceEntity? a = state.absence;
    return AffectedRowTile(
      row: row,
      showBranch: showBranch,
      doctorNames: state.doctorNames,
      selected: state.selected.contains(row.appointmentId),
      onSelect: canDecide && row.decision == null ? (_) => cubit.toggle(row.appointmentId) : null,
      onChoose: canDecide && a != null && !state.busy
          ? () => showDecisionMenu(context, cubit: cubit, row: row, written: absenceWritten(a))
          : null,
      onMoney: canDecide && a != null && needsMoneyStep(row)
          ? () => showAbsenceMoneyStep(context, actions: cubit.actions, row: row, absence: a)
          : null,
    );
  }
}
