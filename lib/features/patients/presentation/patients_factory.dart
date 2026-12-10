import 'package:flutter/widgets.dart' show BuildContext;
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/came_from_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/follow_up_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/join_family_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/journeys_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/lead_match_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/link_lead_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/merge_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/name_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/national_id_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_alerts_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/person_card_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/profile_extras_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/set_guardian_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart'
    show NationalIdPolicy;
import 'package:synapse/features/tags/presentation/manager/person_tags_cubit.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_cubit.dart';

/// Creates the cubits a patient sheet needs. Provided at the route (the composition
/// root), so sheets and dialogs never read the service locator themselves.
class PatientsFactory {
  const PatientsFactory({
    required this.createPatientCubit,
    required this.createPhoneMatchesCubit,
    required this.createNationalIdMatchesCubit,
    required this.createJoinFamilyCubit,
    required this.createSearchCubit,
    required this.createSetGuardianCubit,
    required this.createAlertsCubit,
    required this.createExtrasCubit,
    required this.createPayersCubit,
    required this.createMergePreviewCubit,
    required this.createMergeCubit,
    required this.createTimelineCubit,
    this.createLeadMatchCubit,
    this.createJourneysCubit,
    this.createCameFromCubit,
    this.createLinkLeadCubit,
    this.createPersonTagsCubit,
    this.createPersonCrmCubit,
    this.createPhonePeopleCubit,
    this.createDuplicatesCubit,
    this.createTreatmentPlansCubit,
    this.createPatientFilesCubit,
    this.createPersonCardCubit,
    this.createFollowUpCubit,
    this.nationalIdPolicy,
    this.heardFromOptions,
    this.createNameMatchesCubit,
  });

  /// Warns about a similar name when registering (QA round F3); null where it is not set up.
  final NameMatchesCubit Function()? createNameMatchesCubit;

  /// The clinic's ID rule, mode and label (for the ID field of quick registration when it is Required).
  final NationalIdPolicy Function(BuildContext context)? nationalIdPolicy;

  /// The answers offered in "How did you hear about us?" (Settings > Patients); empty hides the question.
  final List<String> Function()? heardFromOptions;

  final PatientCubit Function() createPatientCubit;
  final PhoneMatchesCubit Function({String? exceptPatientId}) createPhoneMatchesCubit;
  final NationalIdMatchesCubit Function({String? exceptPatientId}) createNationalIdMatchesCubit;
  final JoinFamilyCubit Function() createJoinFamilyCubit;
  final WatchPatientsCubit Function() createSearchCubit;
  final SetGuardianCubit Function() createSetGuardianCubit;
  final PatientAlertsCubit Function() createAlertsCubit;
  final ProfileExtrasCubit Function() createExtrasCubit;
  final WatchPayersCubit Function() createPayersCubit;
  final MergePreviewCubit Function() createMergePreviewCubit;
  final MergeCubit Function() createMergeCubit;
  final TimelineCubit Function() createTimelineCubit;

  /// Leads and journeys (specs/016 US2). Null where the growth part is not set up (tests of other
  /// screens); the sheet and the profile then simply leave those parts out.
  final LeadMatchCubit Function()? createLeadMatchCubit;
  final JourneysCubit Function()? createJourneysCubit;
  final CameFromCubit Function()? createCameFromCubit;
  final LinkLeadCubit Function()? createLinkLeadCubit;

  /// A person's tags (specs/016 US3); null where tags are not set up.
  final PersonTagsCubit Function(String contactId)? createPersonTagsCubit;

  /// The person model (specs/031): stage by hand, numbers and their owners, possible duplicates. Null where it
  /// is not set up (tests of other screens).
  final PersonCrmCubit Function()? createPersonCrmCubit;
  final PhonePeopleCubit Function()? createPhonePeopleCubit;
  final DuplicatesCubit Function()? createDuplicatesCubit;

  /// Treatment plans (specs/031); null where they are not set up.
  final TreatmentPlansCubit Function()? createTreatmentPlansCubit;

  /// The person's files (specs/031 W-12); null where they are not set up.
  final PatientFilesCubit Function()? createPatientFilesCubit;

  /// The person's 360 card (specs/031 section 7); null where it is not set up (tests).
  final PersonCardCubit Function()? createPersonCardCubit;

  /// The follow-up board's counts (specs/031); null where filtering is not set up.
  final FollowUpCubit Function()? createFollowUpCubit;
}
