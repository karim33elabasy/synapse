import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';

/// The diagnoses of the patient's past visits as tags, the latest first (specs/visit-flow Phase 3).
/// Shows nothing when there are none or the route provides no billing.
class PatientDiagnosesSection extends StatefulWidget {
  const PatientDiagnosesSection({required this.contactId, super.key});

  final String contactId;

  @override
  State<PatientDiagnosesSection> createState() => _PatientDiagnosesSectionState();
}

class _PatientDiagnosesSectionState extends State<PatientDiagnosesSection> {
  Stream<List<PatientDiagnosis>> Function(String contactId)? _watch;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _watch ??= readBillingFactory(context)?.watchPatientDiagnoses;
  }

  @override
  Widget build(BuildContext context) {
    final Stream<List<PatientDiagnosis>> Function(String contactId)? watch = _watch;
    if (watch == null) {
      return const SizedBox.shrink();
    }
    final String lang = context.locale.languageCode;
    return AppWatchBuilder<List<PatientDiagnosis>>(
      watch: () => watch(widget.contactId),
      watchKey: widget.contactId,
      builder: (BuildContext context, AsyncSnapshot<List<PatientDiagnosis>> snap) {
        final List<PatientDiagnosis> list = snap.data ?? const <PatientDiagnosis>[];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            title: VisitStrings.profileDiagnoses.tr(),
            icon: AppIcons.doctors,
            child: Wrap(
              key: const ValueKey<String>('patient_diagnoses'),
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final PatientDiagnosis d in list)
                  AppStatusChip(
                    label: d.lastAt == null
                        ? d.name
                        : '${d.name} · ${AppFormat.date(d.lastAt!, lang)}',
                    tone: AppTone.info,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
