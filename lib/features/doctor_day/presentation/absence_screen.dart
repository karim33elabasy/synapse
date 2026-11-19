import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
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
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/affected_row_tile.dart';

/// One absence and every booking it touches, grouped by day, here now first (specs/011 US1). The
/// list is a live query: every PC sees it, and a booking that syncs in later joins it.
class AbsenceScreen extends StatelessWidget {
  const AbsenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AbsenceCubit, AbsenceViewState>(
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
    final String doctor = state.doctorNames[absence.doctorId] ?? '';
    final (String, AppTone) look = absenceStateLook(state.absenceState ?? AbsenceState.allDecided);
    final String note = (absence.reasonText ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppPageHeader(
          title: DoctorsStrings.absScreenTitle.tr(args: <String>[doctor]),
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
            AppStatusChip(label: absenceReasonLabel(absence.reason), tone: AppTone.neutral),
            if (note.isNotEmpty)
              Text(note, style: context.type.body.copyWith(color: c.textSecondary)),
            Text(
              state.rows.isEmpty
                  ? DoctorsStrings.absNoneAffected.tr()
                  : DoctorsStrings.absAffected.tr(args: <String>['${state.rows.length}']),
              key: const ValueKey<String>('absence_affected_count'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ],
        ),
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
              child: _Day(day: day, lang: lang, showBranch: severalBranches),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.lang, required this.showBranch});

  final AffectedDay day;
  final String lang;
  final bool showBranch;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final DateTime? d = DateTime.tryParse(day.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          DoctorsStrings.absDayCount.tr(
            args: <String>[
              d == null ? day.date : AppFormat.weekdayDate(d, lang),
              '${day.rows.length}',
            ],
          ),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        for (int i = 0; i < day.rows.length; i++) ...<Widget>[
          if (i > 0) Container(height: 1, color: c.border),
          AffectedRowTile(row: day.rows[i], showBranch: showBranch),
        ],
      ],
    );
  }
}
