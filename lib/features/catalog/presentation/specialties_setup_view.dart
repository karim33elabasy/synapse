import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';
import 'package:synapse/features/catalog/presentation/manager/specialty_setup_cubit.dart';
import 'package:synapse/features/catalog/presentation/name_dialog.dart';
import 'package:synapse/features/catalog/presentation/specialty_form.dart';
import 'package:synapse/features/catalog/presentation/specialty_review.dart';
import 'package:synapse/features/catalog/presentation/specialty_tiles.dart';

/// "Which specialties does your clinic have?" (specs/012 T037), embeddable: the tiles, then the
/// inline review of what ticking brought. It does not scroll by itself: the page that holds it
/// scrolls. Needs a [SpecialtySetupCubit] above it.
class SpecialtiesSetupView extends StatelessWidget {
  const SpecialtiesSetupView({required this.onAddService, this.reviewMode = false, super.key});

  /// "+ Add" on the Services tab: opens the service form for that department.
  final Future<void> Function(BuildContext context, String departmentId) onAddService;

  /// The guide was finished: a summary of what the clinic has comes first.
  final bool reviewMode;

  static String _message(SpecialtyChange c, String lang) {
    final List<String> parts = <String>[
      if (c.servicesAdded + c.diagnosesAdded > 0)
        CatalogStrings.specialtyAdded.counted(
          c.servicesAdded,
          args: <String>['${c.servicesAdded}', '${c.diagnosesAdded}'],
        ),
      if (c.turnedOn > 0) CatalogStrings.specialtyTurnedOn.counted(c.turnedOn),
      if (c.usedKept.length == 1)
        CatalogStrings.specialtyUsedOne.counted(
          c.usedKept.single.uses,
          args: <String>[c.usedKept.single.displayName(lang), '${c.usedKept.single.uses}'],
        )
      else if (c.usedKept.length > 1)
        CatalogStrings.specialtyUsedMany.counted(c.usedKept.length),
      if (c.turnedOff > 0) CatalogStrings.specialtyTurnedOff.counted(c.turnedOff),
      if (c.keptForDoctors != null)
        CatalogStrings.specialtyKeptForDoctors.counted(
          c.keptForDoctors!.activeDoctors,
          args: <String>[c.keptForDoctors!.displayName(lang), '${c.keptForDoctors!.activeDoctors}'],
        ),
    ];
    return parts.isEmpty ? CatalogStrings.specialtyNothingNew.tr() : parts.join(' ');
  }

  void _show(BuildContext context, Failure? f) {
    if (f != null && context.mounted) {
      AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
    }
  }

  Future<void> _onAdd(BuildContext context, ExistingDepartment d, PresetItemKind kind) async {
    if (kind == PresetItemKind.service) {
      return onAddService(context, d.id);
    }
    final SpecialtySetupCubit cubit = context.read<SpecialtySetupCubit>();
    final String lang = context.locale.languageCode;
    await showNameDialog(
      context,
      title: CatalogStrings.specialtyAddDiagnosisTitle.tr(args: <String>[d.displayName(lang)]),
      label: CatalogStrings.fieldName.tr(),
      onSave: (String name) => cubit.addDiagnosis(d.id, lang, name),
    );
  }

  Future<void> _onRename(BuildContext context, ExistingItem item) async {
    final SpecialtySetupCubit cubit = context.read<SpecialtySetupCubit>();
    final String lang = context.locale.languageCode;
    await showNameDialog(
      context,
      title: CatalogStrings.specialtyRename.tr(),
      label: CatalogStrings.fieldName.tr(),
      initial: item.displayName(lang),
      onSave: (String name) => cubit.rename(item, lang, name),
    );
  }

  Future<void> _onOther(BuildContext context, PresetSpecialty s) async {
    final SpecialtySetupCubit cubit = context.read<SpecialtySetupCubit>();
    await showSpecialtyForm(
      context,
      member: cubit.member,
      colorIndex: s.colorIndex,
      save: cubit.addOther,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocConsumer<SpecialtySetupCubit, SpecialtySetupState>(
      listenWhen: (SpecialtySetupState a, SpecialtySetupState b) =>
          a.changeSeq != b.changeSeq || (b.failure != null && a.failure != b.failure),
      listener: (BuildContext context, SpecialtySetupState state) {
        if (state.failure != null && state.loaded) {
          _show(context, state.failure);
        } else if (state.change != null) {
          AppToast.show(context, message: _message(state.change!, lang), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, SpecialtySetupState state) {
        final SpecialtySetupCubit cubit = context.read<SpecialtySetupCubit>();
        if (!state.loaded) {
          return state.failure == null
              ? const AppSkeleton(rows: 4)
              : AppErrorState(
                  message: state.failure!.messageKey.tr(),
                  retryLabel: CatalogStrings.tryAgain.tr(),
                  onRetry: cubit.load,
                );
        }
        final List<ExistingDepartment> ticked = state.ticked;
        final int services = <ExistingItem>[
          for (final ExistingDepartment d in ticked) ...state.itemsOf(d.id, PresetItemKind.service),
        ].where((ExistingItem i) => i.isActive).length;
        final int diagnoses = <ExistingItem>[
          for (final ExistingDepartment d in ticked)
            ...state.itemsOf(d.id, PresetItemKind.diagnosis),
        ].where((ExistingItem i) => i.isActive).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (ticked.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppStatusChip(
                  key: const ValueKey<String>('specialty_summary'),
                  label: CatalogStrings.specialtySummary.counted(
                    ticked.length,
                    args: <String>['${ticked.length}', '$services', '$diagnoses'],
                  ),
                  tone: AppTone.success,
                ),
              )
            else
              Text(
                CatalogStrings.specialtyPick.tr(),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            SpecialtyTiles(
              state: state,
              onTick: cubit.tick,
              onUntick: cubit.untick,
              onTurnOn: cubit.turnOn,
              onOther: (PresetSpecialty s) => _onOther(context, s),
            ),
            if (ticked.isNotEmpty)
              SpecialtyReview(
                state: state,
                reviewMode: reviewMode,
                onToggle: (ExistingItem i, bool on) async {
                  final Failure? f = await cubit.setItemActive(i, on);
                  if (context.mounted) {
                    _show(context, f);
                  }
                },
                onRename: (ExistingItem i) => _onRename(context, i),
                onAdd: (ExistingDepartment d, PresetItemKind k) => _onAdd(context, d, k),
              ),
          ],
        );
      },
    );
  }
}
