import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/presentation/setup_screen.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';
import 'package:synapse/features/setup/presentation/widgets/setup_choice_card.dart';

/// "What kind of clinic is this?": seven picture answers. The answer picks the recommended answers
/// on later pages; it never changes a saved setting. Works offline (waits on this PC).
class ClinicKindPicker extends StatelessWidget {
  const ClinicKindPicker({required this.selected, super.key});

  final ClinicKind? selected;

  static IconData iconOf(ClinicKind k) => switch (k) {
    ClinicKind.solo => AppIcons.user,
    ClinicKind.polyclinic => AppIcons.doctors,
    ClinicKind.dental => AppIcons.pulse,
    ClinicKind.sessions => AppIcons.clock,
    ClinicKind.withCashier => AppIcons.wallet,
    ClinicKind.charity => AppIcons.family,
    ClinicKind.other => AppIcons.hint,
  };

  Future<void> _pick(BuildContext context, ClinicKind k) async {
    final Either<Failure, Unit> r = await context.read<SetupCubit>().setKind(k);
    if (!context.mounted) {
      return;
    }
    r.fold(
      (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      key: const ValueKey<String>('setup_kind_picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppInfoLabel(
          label: SetupStrings.kindQuestion.tr(),
          help: SetupStrings.kindInfo.tr(),
          helpTitle: SetupStrings.kindQuestion.tr(),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        Text(SetupStrings.kindWhy.tr(), style: context.type.body.copyWith(color: c.textSecondary)),
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            for (final ClinicKind k in ClinicKind.values)
              SetupChoiceCard(
                key: ValueKey<String>('setup_kind_${k.wire}'),
                icon: iconOf(k),
                title: kindNameKey(k).tr(),
                subtitle: kindDescKey(k).tr(),
                selected: selected == k,
                onPressed: () => unawaited(_pick(context, k)),
              ),
          ],
        ),
      ],
    );
  }
}
