import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/profile_extras_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';

/// The patient's flags as coloured chips, with a button to change them.
class PatientFlagChips extends StatelessWidget {
  const PatientFlagChips({required this.patientId, required this.canEdit, super.key});

  final String patientId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocBuilder<PatientProfileCubit, StreamState<PatientProfile>>(
      builder: (BuildContext context, StreamState<PatientProfile> state) {
        if (state is! SuccessStreamState<PatientProfile>) {
          return const SizedBox.shrink();
        }
        final PatientProfile profile = state.data;
        final bool writable = canEdit && LicenceWriteScope.canWrite(context);
        final bool anyFlag = profile.flagCatalogue.any((PatientFlag f) => f.isActive);
        if (profile.flags.isEmpty && !(writable && anyFlag)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final PatientFlag f in profile.flags)
                if (f.isCheckPhone)
                  // A call found the number wrong (specs/011 US3): shown as a warning.
                  AppStatusChip(
                    key: const ValueKey<String>('profile_flag_check_phone'),
                    label: f.nameFor(lang),
                    tone: AppTone.warning,
                    icon: AppIcons.phone,
                  )
                else
                  AppStatusChip(label: f.nameFor(lang), tagIndex: f.colorIndex),
              if (writable && anyFlag)
                AppButton(
                  key: const ValueKey<String>('profile_flags_edit'),
                  label: PatientsStrings.flagsAdd.tr(),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _open(context),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _open(BuildContext context) {
    final PatientsFactory factory = context.read<PatientsFactory>();
    final PatientProfileCubit profile = context.read<PatientProfileCubit>();
    return showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext dialogContext) => MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<PatientProfileCubit>.value(value: profile),
          BlocProvider<ProfileExtrasCubit>(create: (_) => factory.createExtrasCubit()),
        ],
        child: _FlagsDialog(patientId: patientId),
      ),
    );
  }
}

class _FlagsDialog extends StatelessWidget {
  const _FlagsDialog({required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocListener<ProfileExtrasCubit, ProfileExtrasState>(
      listener: (BuildContext context, ProfileExtrasState state) {
        if (state is FailureProfileExtrasState) {
          AppToast.show(
            context,
            message: PatientsStrings.flagToggleFail.tr(),
            tone: AppTone.danger,
          );
        }
      },
      child: AppDialog(
        title: PatientsStrings.flagsTitle.tr(),
        body: BlocBuilder<PatientProfileCubit, StreamState<PatientProfile>>(
          builder: (BuildContext context, StreamState<PatientProfile> state) {
            final PatientProfile profile = state is SuccessStreamState<PatientProfile>
                ? state.data
                : const PatientProfile();
            final Set<String> on = profile.flagLinks.map((ContactFlag l) => l.flagId).toSet();
            final bool saving =
                context.watch<ProfileExtrasCubit>().state is SavingProfileExtrasState;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final PatientFlag f in profile.flagCatalogue)
                  if (f.isActive || on.contains(f.id))
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                      child: AppCheckbox(
                        value: on.contains(f.id),
                        label: f.nameFor(lang),
                        onChanged: saving
                            ? null
                            : (bool v) => context.read<ProfileExtrasCubit>().toggleFlag(
                                ToggleFlagParams(contactId: patientId, flagId: f.id, on: v),
                              ),
                      ),
                    ),
              ],
            );
          },
        ),
        actions: <Widget>[
          AppButton(label: CommonStrings.close.tr(), onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
