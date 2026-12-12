import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/merge_patients_dialog.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';

/// "Possible duplicates (n)" on the patient list: shown only when there are some.
class DuplicatesButton extends StatefulWidget {
  const DuplicatesButton({required this.factory, required this.canMerge, super.key});

  final PatientsFactory factory;

  /// `patients.merge`: may merge; without it the list still shows (to tell someone who can).
  final bool canMerge;

  @override
  State<DuplicatesButton> createState() => _DuplicatesButtonState();
}

class _DuplicatesButtonState extends State<DuplicatesButton> {
  DuplicatesCubit? _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = widget.factory.createDuplicatesCubit?.call()?..watch();
  }

  @override
  void dispose() {
    unawaited(_cubit?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DuplicatesCubit? cubit = _cubit;
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<DuplicatesCubit, StreamState<List<DuplicatePair>>>(
      bloc: cubit,
      builder: (BuildContext context, StreamState<List<DuplicatePair>> s) {
        final int n = s is SuccessStreamState<List<DuplicatePair>> ? s.data.length : 0;
        if (n == 0) {
          return const SizedBox.shrink();
        }
        return AppButton(
          key: const ValueKey<String>('patients_duplicates'),
          label: PatientsStrings.dupOpen.tr(args: <String>['$n']),
          icon: AppIcons.patients,
          variant: AppButtonVariant.ghost,
          onPressed: () => unawaited(
            showAppSideSheet<void>(
              context,
              builder: (_) => BlocProvider<DuplicatesCubit>.value(
                value: cubit,
                child: _DuplicatesSheet(factory: widget.factory, canMerge: widget.canMerge),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DuplicatesSheet extends StatelessWidget {
  const _DuplicatesSheet({required this.factory, required this.canMerge});

  final PatientsFactory factory;
  final bool canMerge;

  @override
  Widget build(BuildContext context) {
    final StreamState<List<DuplicatePair>> s = context.watch<DuplicatesCubit>().state;
    final List<DuplicatePair> pairs = s is SuccessStreamState<List<DuplicatePair>>
        ? s.data
        : const <DuplicatePair>[];
    return AppSideSheet(
      title: PatientsStrings.dupTitle.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            PatientsStrings.dupHelp.tr(),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          if (s is! SuccessStreamState<List<DuplicatePair>>)
            const AppSkeleton(rows: 3)
          else if (pairs.isEmpty)
            Text(PatientsStrings.dupNone.tr())
          else
            for (final DuplicatePair p in pairs)
              _PairCard(pair: p, factory: factory, canMerge: canMerge),
        ],
      ),
    );
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({required this.pair, required this.factory, required this.canMerge});

  final DuplicatePair pair;
  final PatientsFactory factory;
  final bool canMerge;

  Widget _who(BuildContext context, PatientSummaryEntity p) {
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        AppButton(
          label: p.fullName,
          variant: AppButtonVariant.ghost,
          onPressed: () {
            Navigator.of(context).pop();
            context.go(AppRoutes.patient(p.id));
          },
        ),
        AppCodeText(p.code),
        PersonStageChip(stage: p.stage),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: ValueKey<String>('dup_${pair.a.id}_${pair.b.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppPhoneText(pair.a.phone),
          _who(context, pair.a),
          _who(context, pair.b),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (canMerge)
                AppButton(
                  key: ValueKey<String>('dup_merge_${pair.b.id}'),
                  label: PatientsStrings.dupMerge.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(
                    showMergePatientsSheet(
                      context,
                      factory: factory,
                      patientId: pair.b.id,
                      other: pair.a,
                    ),
                  ),
                ),
              AppButton(
                key: ValueKey<String>('dup_family_${pair.b.id}'),
                label: PatientsStrings.dupNotSame.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => unawaited(context.read<DuplicatesCubit>().notSame(pair.b.id)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
