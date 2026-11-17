import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';

/// One line under the header: how many alerts the patient has and which flags they carry.
/// Shows nothing until the profile has loaded, and nothing is broken without it.
class PatientProfileStrip extends StatelessWidget {
  const PatientProfileStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PatientProfileCubit, StreamState<PatientProfile>>(
      builder: (BuildContext context, StreamState<PatientProfile> state) {
        if (state is! SuccessStreamState<PatientProfile>) {
          return const SizedBox.shrink();
        }
        final PatientProfile p = state.data;
        final int n = p.alerts.length;
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppStatusChip(
                label: n == 0
                    ? PatientsStrings.profileNoAlerts.tr()
                    : PatientsStrings.profileAlerts.tr(namedArgs: <String, String>{'count': '$n'}),
                tone: n == 0 ? AppTone.neutral : AppTone.warning,
                icon: n == 0 ? null : AppIcons.warning,
              ),
              for (final flag in p.flags) AppStatusChip(label: flag.name, tone: AppTone.info),
            ],
          ),
        );
      },
    );
  }
}
