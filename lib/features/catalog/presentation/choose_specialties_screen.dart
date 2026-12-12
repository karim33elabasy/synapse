import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';

/// Start from your specialties: step 1 ticks the specialties (each with its services and
/// diagnoses counted), step 2 ticks the services of each (already added ones are greyed out).
/// "Add N services" writes them with the specialty's diagnoses and returns to the list. The setup
/// guide embeds the same choice as `SpecialtiesSetupView` (ticks write at once, inline review).
class ChooseSpecialtiesScreen extends StatefulWidget {
  const ChooseSpecialtiesScreen({required this.languageCode, required this.onDone, super.key});

  final String languageCode;

  /// Called after the services were added (the list reloads by itself).
  final VoidCallback onDone;

  @override
  State<ChooseSpecialtiesScreen> createState() => _ChooseSpecialtiesScreenState();
}

class _ChooseSpecialtiesScreenState extends State<ChooseSpecialtiesScreen> {
  bool _servicesStep = false;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChooseSpecialtiesCubit, ChooseSpecialtiesState>(
      listenWhen: (ChooseSpecialtiesState a, ChooseSpecialtiesState b) =>
          a.addedCount != b.addedCount && b.addedCount != null,
      listener: (BuildContext context, ChooseSpecialtiesState state) {
        AppToast.show(
          context,
          message: CatalogStrings.chooseDone.counted(state.addedCount ?? 0),
          tone: AppTone.success,
        );
        widget.onDone();
      },
      builder: (BuildContext context, ChooseSpecialtiesState state) {
        final PresetCatalog? preset = state.preset;
        if (preset == null) {
          return state.failure == null
              ? const AppSkeleton(rows: 4)
              : AppErrorState(
                  message: state.failure!.messageKey.tr(),
                  retryLabel: CommonStrings.back.tr(),
                  onRetry: () => context.read<ChooseSpecialtiesCubit>().load(),
                );
        }
        final List<PresetSpecialty> ticked = <PresetSpecialty>[
          for (final PresetSpecialty s in preset.specialties)
            if (state.selected.contains(s.key)) s,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: _servicesStep
                  ? AppIconButton(
                      key: const ValueKey<String>('choose_back'),
                      icon: AppIcons.back(context),
                      tooltip: CatalogStrings.chooseBack.tr(),
                      onPressed: () => setState(() => _servicesStep = false),
                    )
                  : null,
              title: CatalogStrings.chooseTitle.tr(),
              subtitle: _servicesStep
                  ? CatalogStrings.chooseStepServices.tr()
                  : CatalogStrings.chooseIntro.tr(),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: _servicesStep
                    ? _ServicesStep(specialties: ticked, state: state)
                    : _SpecialtiesStep(specialties: preset.specialties, state: state),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: AppSizes.s12),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _servicesStep
                    ? AppButton(
                        key: const ValueKey<String>('choose_add'),
                        label: CatalogStrings.chooseAdd.counted(state.chosenCount),
                        isLoading: state.busy,
                        onPressed: state.chosenCount == 0 || state.busy
                            ? null
                            : () =>
                                  context.read<ChooseSpecialtiesCubit>().apply(widget.languageCode),
                      )
                    : AppButton(
                        key: const ValueKey<String>('choose_next'),
                        label: CatalogStrings.chooseNext.tr(),
                        onPressed: state.selected.isEmpty
                            ? null
                            : () => setState(() => _servicesStep = true),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SpecialtiesStep extends StatelessWidget {
  const _SpecialtiesStep({required this.specialties, required this.state});

  final List<PresetSpecialty> specialties;
  final ChooseSpecialtiesState state;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // "Other" is named by hand here: the catalog has its own "Add a specialty".
          for (final PresetSpecialty s in specialties.where((PresetSpecialty s) => !s.typedName))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AppCheckbox(
                      key: ValueKey<String>('specialty_${s.key}'),
                      value: state.selected.contains(s.key),
                      label: s.name(context.locale.languageCode),
                      onChanged: (bool _) =>
                          context.read<ChooseSpecialtiesCubit>().toggleSpecialty(s.key),
                    ),
                  ),
                  Text(
                    CatalogStrings.specialtyCounts.counted(
                      s.services.length,
                      args: <String>['${s.services.length}', '${s.diagnoses.length}'],
                    ),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ServicesStep extends StatelessWidget {
  const _ServicesStep({required this.specialties, required this.state});

  final List<PresetSpecialty> specialties;
  final ChooseSpecialtiesState state;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final PresetSpecialty s in specialties)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(s.name(lang), style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
                const SizedBox(height: AppSizes.s8),
                for (final PresetService svc in s.services)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSizes.s4),
                    child: AppCheckbox(
                      key: ValueKey<String>('service_${svc.key}'),
                      value: (state.chosen[s.key] ?? const <String>{}).contains(svc.key),
                      label: state.addedPresetKeys.contains(svc.key)
                          ? '${svc.name(lang)} · ${CatalogStrings.chooseAlready.tr()}'
                          : svc.name(lang),
                      onChanged: state.addedPresetKeys.contains(svc.key)
                          ? null
                          : (bool _) => context.read<ChooseSpecialtiesCubit>().toggleService(
                              s.key,
                              svc.key,
                            ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
