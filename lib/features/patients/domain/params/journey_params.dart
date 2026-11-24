import 'package:synapse/features/patients/domain/entities/journey.dart';

/// "+ New" journey for [contactId]: a specialty or service by [subjectId], or [subjectText].
class OpenJourneyParams {
  const OpenJourneyParams({
    required this.contactId,
    required this.subjectKind,
    this.subjectId,
    this.subjectText,
  });

  final String contactId;
  final JourneySubjectKind subjectKind;
  final String? subjectId;
  final String? subjectText;
}

/// Moves journey [journeyId] to [stage]; [lostReason] is required for [JourneyStage.lost].
class JourneyStageParams {
  const JourneyStageParams({required this.journeyId, required this.stage, this.lostReason});

  final String journeyId;
  final JourneyStage stage;
  final String? lostReason;
}

/// Lead [leadId] joins patient [patientId].
class LinkLeadParams {
  const LinkLeadParams({required this.leadId, required this.patientId});

  final String leadId;
  final String patientId;
}
