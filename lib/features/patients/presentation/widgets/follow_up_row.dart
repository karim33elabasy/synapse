import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/patients/domain/entities/follow_up_list.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/presentation/manager/follow_up_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/filter_touch_chip.dart';

/// The follow-up board on the patient list (specs/031): one chip per leak with its count; a tap shows that list
/// (where "Enter into a flow" and the other bulk actions work on everyone in it). Lists with nobody are hidden.
class FollowUpRow extends StatefulWidget {
  const FollowUpRow({required this.create, required this.filter, super.key});

  final FollowUpCubit Function() create;

  /// The filter now on the list (to show which list is open).
  final PatientFilter filter;

  @override
  State<FollowUpRow> createState() => _FollowUpRowState();
}

class _FollowUpRowState extends State<FollowUpRow> {
  late final FollowUpCubit _cubit = widget.create()..start();

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FollowUpCubit, Map<FollowUpList, int>>(
      bloc: _cubit,
      builder: (BuildContext context, Map<FollowUpList, int> counts) {
        final DateTime today = _cubit.today;
        final FollowUpList? open = FollowUpList.of(widget.filter, today);
        final List<FollowUpList> shown = <FollowUpList>[
          for (final FollowUpList l in FollowUpList.values)
            if ((counts[l] ?? 0) > 0 || l == open) l,
        ];
        if (shown.isEmpty) {
          return const SizedBox.shrink();
        }
        final WatchPatientsCubit list = context.read<WatchPatientsCubit>();
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppInfoLabel(label: PatientsStrings.fuTitle.tr(), help: PatientsStrings.fuHelp.tr()),
              for (final FollowUpList l in shown)
                FilterTouchChip(
                  key: ValueKey<String>('follow_up_${l.name}'),
                  label: PatientsStrings.fuCount.tr(
                    args: <String>[l.nameKey.tr(), '${counts[l] ?? 0}'],
                  ),
                  icon: AppIcons.phone,
                  selected: l == open,
                  onPressed: () => list.applyFilter(
                    l == open ? PatientFilter.none : l.filter(today),
                    sort: PatientSort.recent,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
