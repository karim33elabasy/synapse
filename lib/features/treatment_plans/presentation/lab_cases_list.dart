import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/plans_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/treatment_plans/data/lab_cases.dart';

/// "Lab cases" for the doctor's assistant (specs/031 F-08): what is at the lab (late ones first, in red), and what
/// came back and waits for its try-in. A tap opens the patient. Shows nothing when there is none.
class LabCasesList extends StatelessWidget {
  const LabCasesList({required this.cases, required this.today, super.key});

  final Stream<List<LabCase>> cases;

  /// The clinic day (to mark late cases).
  final DateTime today;

  String _state(BuildContext context, LabCase l) {
    final String lang = context.locale.languageCode;
    if (l.receivedOn != null) {
      return PlansStrings.labCaseBack.tr(args: <String>[AppFormat.date(l.tryInOn!, lang)]);
    }
    if (l.dueOn == null) {
      return PlansStrings.labCaseNoDate.tr();
    }
    return (l.lateOn(today) ? PlansStrings.labCaseLate : PlansStrings.labCaseDue).tr(
      args: <String>[AppFormat.date(l.dueOn!, lang)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return StreamBuilder<List<LabCase>>(
      stream: cases,
      builder: (BuildContext context, AsyncSnapshot<List<LabCase>> snap) {
        final List<LabCase> list = snap.data ?? const <LabCase>[];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          key: const ValueKey<String>('lab_cases'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(
              '${PlansStrings.labCasesTitle.tr()} (${list.length})',
              style: context.type.title.copyWith(color: c.textSecondary),
            ),
            for (final LabCase l in list.take(6))
              InkWell(
                key: ValueKey<String>('lab_case_${l.stepId}'),
                borderRadius: BorderRadius.circular(AppSizes.rMd),
                onTap: () => context.go(AppRoutes.patient(l.contactId)),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s4),
                  child: Row(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          <String>[
                            l.patientName,
                            l.name,
                            if ((l.site ?? '').isNotEmpty) l.site!,
                            if ((l.labName ?? '').isNotEmpty) l.labName!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.body.copyWith(color: c.textPrimary),
                        ),
                      ),
                      AppStatusChip(
                        label: _state(context, l),
                        tone: l.lateOn(today)
                            ? AppTone.danger
                            : (l.receivedOn != null ? AppTone.success : AppTone.warning),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
