import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/patient_files_strings.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';

String patientFileKindLabel(PatientFileKind k) => switch (k) {
  PatientFileKind.xray => PatientFilesStrings.kindXray,
  PatientFileKind.photo => PatientFilesStrings.kindPhoto,
  PatientFileKind.consent => PatientFilesStrings.kindConsent,
  PatientFileKind.lab => PatientFilesStrings.kindLab,
  PatientFileKind.referral => PatientFilesStrings.kindReferral,
  PatientFileKind.other => PatientFilesStrings.kindOther,
};

IconData patientFileKindIcon(PatientFileKind k) => switch (k) {
  PatientFileKind.xray || PatientFileKind.photo => AppIcons.image,
  _ => AppIcons.file,
};

String addProblemKey(AddFileProblem p) => switch (p) {
  AddFileProblem.notSupported => PatientFilesStrings.errNotSupported,
  AddFileProblem.tooLarge => PatientFilesStrings.errTooLarge,
  AddFileProblem.storageFull => PatientFilesStrings.errStorageFull,
  AddFileProblem.failed => PatientFilesStrings.errFailed,
};
