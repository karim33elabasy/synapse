import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/presentation/manager/patient_ads_share_cubit.dart';

/// "Share with Meta" on the profile (specs/023 US1): the owner's per-patient switch, with one line of help. Shown only
/// where the route provided a [PatientAdsShareCubit] (members with `reports.money_ads`); nothing otherwise.
class PatientAdsShareSection extends StatelessWidget {
  const PatientAdsShareSection({this.canWrite = true, super.key});

  /// False while the licence does not allow writing.
  final bool canWrite;

  static PatientAdsShareCubit? _cubit(BuildContext context) {
    try {
      return BlocProvider.of<PatientAdsShareCubit>(context);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final PatientAdsShareCubit? cubit = _cubit(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<PatientAdsShareCubit, PatientAdsShareState>(
      bloc: cubit,
      builder: (BuildContext context, PatientAdsShareState s) {
        final bool? on = s.on;
        if (on == null) {
          return const SizedBox.shrink();
        }
        Future<void> change(bool value) async {
          final Failure? f = await cubit.set(on: value);
          if (!context.mounted) {
            return;
          }
          AppToast.show(
            context,
            message: f == null
                ? (value ? AdCashStrings.shareOnSaved : AdCashStrings.shareOffSaved).tr()
                : f.messageKey.tr(),
            tone: f == null ? AppTone.success : AppTone.danger,
          );
        }

        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppCard(
            child: AppCheckbox(
              key: const ValueKey<String>('profile_ads_share'),
              value: on,
              label: AdCashStrings.shareLabel.tr(),
              description: AdCashStrings.shareDesc.tr(),
              onChanged: canWrite && !s.busy ? (bool v) => unawaited(change(v)) : null,
            ),
          ),
        );
      },
    );
  }
}
