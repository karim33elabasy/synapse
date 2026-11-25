import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// "6 done, 2 not possible: Dr Mona does not do 'Laser'" (specs/011 ui-contract).
String sameForAllText(SameForAllOutcome o, RowChoice? choice, Map<String, String> names) {
  final int notDone = o.notFit.length + o.failed.length;
  if (notDone == 0) {
    return DoctorsStrings.absAllDone.tr(args: <String>['${o.done}']);
  }
  final String doctor = names[choice?.doctorId] ?? '';
  String why;
  if (o.notFit.isNotEmpty) {
    final (AffectedRow row, NotFitReason reason) = o.notFit.first;
    why = switch (reason) {
      NotFitReason.substituteNoService => DoctorsStrings.absWhyNoService.tr(
        args: <String>[doctor, row.serviceName ?? ''],
      ),
      NotFitReason.substituteAway => DoctorsStrings.absWhyAway.tr(args: <String>[doctor]),
      NotFitReason.noFreePlace => DoctorsStrings.absWhyNoPlace.tr(),
      NotFitReason.notForWalkIn => DoctorsStrings.absWhyWalkIn.tr(),
      NotFitReason.notHereNow => DoctorsStrings.absWhyNotHere.tr(),
    };
  } else {
    final Failure f = o.failed.first.$2;
    why = f.messageKey.tr();
  }
  return DoctorsStrings.absSomeNotPossible.tr(args: <String>['${o.done}', '$notDone', why]);
}

/// The bar under the list while rows are selected: one choice for all of them.
class AbsenceSelectBar extends StatelessWidget {
  const AbsenceSelectBar({
    required this.state,
    required this.cubit,
    required this.written,
    super.key,
  });

  final AbsenceViewState state;
  final AbsenceCubit cubit;
  final String written;

  Future<void> _substitute(BuildContext context) async {
    final String? absent = state.absence?.doctorId;
    final DoctorEntity? d = await showAppDialog<DoctorEntity>(
      context,
      builder: (BuildContext c) => AppDialog(
        title: DoctorsStrings.absPickDoctor.tr(),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final DoctorEntity x in state.doctors)
              if (x.id != absent)
                AppListTile(
                  key: ValueKey<String>('absence_all_doctor_${x.id}'),
                  title: x.displayName,
                  onPressed: () => Navigator.of(c).pop(x),
                ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(c).pop(),
          ),
        ],
      ),
    );
    if (d != null) {
      await cubit.sameForAll(RowChoice.substitute(d.id), written: written);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int n = state.selectedRows.length;
    final bool anyHere = state.selectedRows.any((AffectedRow r) => r.hereNow);
    return Container(
      key: const ValueKey<String>('absence_select_bar'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s12,
      ),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
      ),
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            '${DoctorsStrings.absSelected.tr(args: <String>['$n'])} · '
            '${DoctorsStrings.absSameForAll.tr()}',
            style: context.type.subtitle.copyWith(color: c.textPrimary),
          ),
          AppButton(
            key: const ValueKey<String>('absence_all_substitute'),
            label: DoctorsStrings.absAllSubstitute.tr(),
            isLoading: state.busy,
            onPressed: state.busy ? null : () => _substitute(context),
          ),
          AppButton(
            key: const ValueKey<String>('absence_all_new_time'),
            label: DoctorsStrings.absNextFree.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: state.busy
                ? null
                : () => cubit.sameForAll(
                    const RowChoice(kind: AbsenceChoiceKind.newTime),
                    written: written,
                  ),
          ),
          AppButton(
            key: const ValueKey<String>('absence_all_cancel'),
            label: DoctorsStrings.absCancelBooking.tr(),
            variant: AppButtonVariant.danger,
            onPressed: state.busy
                ? null
                : () => cubit.sameForAll(const RowChoice.cancel(), written: written),
          ),
          if (anyHere)
            AppButton(
              key: const ValueKey<String>('absence_all_send_home'),
              label: DoctorsStrings.absSendHome.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: state.busy
                  ? null
                  : () => cubit.sameForAll(const RowChoice.sendHome(), written: written),
            ),
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: cubit.clearSelection,
          ),
        ],
      ),
    );
  }
}
