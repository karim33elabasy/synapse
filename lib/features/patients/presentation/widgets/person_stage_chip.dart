import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// The translation key of a stage.
String personStageLabel(PersonStage s) => switch (s) {
  PersonStage.newLead => PatientsStrings.stageNew,
  PersonStage.contacted => PatientsStrings.stageContacted,
  PersonStage.booked => PatientsStrings.stageBooked,
  PersonStage.patient => PatientsStrings.stagePatient,
  PersonStage.inTreatment => PatientsStrings.stageInTreatment,
  PersonStage.dormant => PatientsStrings.stageDormant,
  PersonStage.lost => PatientsStrings.stageLost,
  PersonStage.archived => PatientsStrings.stageArchived,
};

/// The translation key of a relation to a number's primary owner.
String phoneRelationLabel(PhoneRelation r) => switch (r) {
  PhoneRelation.son => PatientsStrings.relSon,
  PhoneRelation.daughter => PatientsStrings.relDaughter,
  PhoneRelation.husband => PatientsStrings.relHusband,
  PhoneRelation.wife => PatientsStrings.relWife,
  PhoneRelation.father => PatientsStrings.relFather,
  PhoneRelation.mother => PatientsStrings.relMother,
  PhoneRelation.brother => PatientsStrings.relBrother,
  PhoneRelation.sister => PatientsStrings.relSister,
  PhoneRelation.relative => PatientsStrings.relRelative,
  PhoneRelation.companion => PatientsStrings.relCompanion,
  PhoneRelation.other => PatientsStrings.relOther,
  PhoneRelation.unknown => PatientsStrings.relUnknown,
};

AppTone personStageTone(PersonStage s) => switch (s) {
  PersonStage.newLead => AppTone.info,
  PersonStage.contacted || PersonStage.booked => AppTone.primary,
  PersonStage.patient || PersonStage.inTreatment => AppTone.success,
  PersonStage.dormant => AppTone.warning,
  PersonStage.lost || PersonStage.archived => AppTone.neutral,
};

IconData _icon(PersonStage s) => switch (s) {
  PersonStage.newLead => AppIcons.emptyPatients,
  PersonStage.contacted => AppIcons.phone,
  PersonStage.booked => AppIcons.calendar,
  PersonStage.patient => AppIcons.checkCircle,
  PersonStage.inTreatment => AppIcons.stepStage,
  PersonStage.dormant => AppIcons.calendar,
  PersonStage.lost => AppIcons.close,
  PersonStage.archived => AppIcons.archived,
};

/// The person's lifecycle stage as a small chip (lists, the profile, the Inbox). The stage is worked out by the
/// server from real events; [reason] (a hand-set "not interested" reason) shows in the tooltip.
class PersonStageChip extends StatelessWidget {
  const PersonStageChip({required this.stage, this.reason, super.key});

  final PersonStage stage;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final String? why = reason;
    return Tooltip(
      message: why == null
          ? PatientsStrings.stageTip.tr()
          : PatientsStrings.stageReasonOf.tr(args: <String>[why]),
      child: AppStatusChip(
        key: ValueKey<String>('stage_chip_${stage.value}'),
        label: personStageLabel(stage).tr(),
        tone: personStageTone(stage),
        icon: _icon(stage),
      ),
    );
  }
}
