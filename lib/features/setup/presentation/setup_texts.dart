import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// The words of one page of the setup guide: its short name, its question, why it matters and the
/// longer explanation behind its info icon. All are translation keys.
class SetupPageTexts {
  const SetupPageTexts({
    required this.name,
    required this.question,
    required this.why,
    required this.info,
  });

  final String name;
  final String question;
  final String? why;
  final String? info;

  static SetupPageTexts of(SetupPage page) => switch (page) {
    SetupPage.identity => const SetupPageTexts(
      name: SetupStrings.pageIdentity,
      question: SetupStrings.identityQuestion,
      why: SetupStrings.identityWhy,
      info: SetupStrings.identityInfo,
    ),
    SetupPage.branches => const SetupPageTexts(
      name: SetupStrings.pageBranches,
      question: SetupStrings.branchesQuestion,
      why: SetupStrings.branchesWhy,
      info: SetupStrings.branchesInfo,
    ),
    SetupPage.specialties => const SetupPageTexts(
      name: SetupStrings.pageSpecialties,
      question: SetupStrings.specQuestion,
      why: SetupStrings.specWhy,
      info: SetupStrings.specInfo,
    ),
    SetupPage.prices => const SetupPageTexts(
      name: SetupStrings.pagePrices,
      question: SetupStrings.priceQuestion,
      why: SetupStrings.priceWhy,
      info: SetupStrings.priceInfo,
    ),
    SetupPage.doctors => const SetupPageTexts(
      name: SetupStrings.pageDoctors,
      question: SetupStrings.docQuestion,
      why: SetupStrings.docWhy,
      info: SetupStrings.docInfo,
    ),
    SetupPage.bookingStyle => const SetupPageTexts(
      name: SetupStrings.pageStyle,
      question: SetupStrings.styleQuestion,
      why: SetupStrings.styleWhy,
      info: SetupStrings.styleInfo,
    ),
    SetupPage.money => const SetupPageTexts(
      name: SetupStrings.pageMoney,
      question: SetupStrings.moneyQuestion,
      why: SetupStrings.moneyWhy,
      info: SetupStrings.moneyInfo,
    ),
    SetupPage.staff => const SetupPageTexts(
      name: SetupStrings.pageStaff,
      question: SetupStrings.staffQuestion,
      why: SetupStrings.staffWhy,
      info: SetupStrings.staffInfo,
    ),
    SetupPage.finish => const SetupPageTexts(
      name: SetupStrings.pageFinish,
      question: SetupStrings.finishAlmost,
      why: null,
      info: null,
    ),
  };
}

/// What Next says is still missing on [page] (a translation key and its arguments), or null.
(String, List<String>)? setupMissingHint(SetupPage page, SetupStatus s) {
  if (!page.required || s.isPageDone(page)) {
    return null;
  }
  return switch (page) {
    SetupPage.identity =>
      s.clinicName.trim().isEmpty || s.clinicPhone.trim().isEmpty
          ? (SetupStrings.missIdentity, const <String>[])
          : null,
    SetupPage.branches => (SetupStrings.missBranches, const <String>[]),
    SetupPage.specialties => (SetupStrings.missSpecialties, const <String>[]),
    SetupPage.prices =>
      s.services == 0
          ? (SetupStrings.priceNoServices, const <String>[])
          : (SetupStrings.priceMissing, <String>['${s.unpriced}']),
    SetupPage.doctors =>
      s.doctors == 0
          ? (SetupStrings.docNone, const <String>[])
          : (SetupStrings.docHoursMissing, <String>['${s.doctorsWithoutHours}']),
    SetupPage.bookingStyle => null,
    SetupPage.money =>
      s.methodsWithoutDestination > 0
          ? (SetupStrings.missDestinations, <String>['${s.methodsWithoutDestination}'])
          : null,
    SetupPage.staff || SetupPage.finish => null,
  };
}

/// The name of a kind of clinic (a translation key).
String kindNameKey(ClinicKind k) => switch (k) {
  ClinicKind.solo => SetupStrings.kindSolo,
  ClinicKind.polyclinic => SetupStrings.kindPolyclinic,
  ClinicKind.dental => SetupStrings.kindDental,
  ClinicKind.sessions => SetupStrings.kindSessions,
  ClinicKind.withCashier => SetupStrings.kindWithCashier,
  ClinicKind.charity => SetupStrings.kindCharity,
  ClinicKind.other => SetupStrings.kindOther,
};

/// One line under the kind's name: what such a clinic looks like (a translation key).
String kindDescKey(ClinicKind k) => switch (k) {
  ClinicKind.solo => SetupStrings.kindSoloDesc,
  ClinicKind.polyclinic => SetupStrings.kindPolyclinicDesc,
  ClinicKind.dental => SetupStrings.kindDentalDesc,
  ClinicKind.sessions => SetupStrings.kindSessionsDesc,
  ClinicKind.withCashier => SetupStrings.kindWithCashierDesc,
  ClinicKind.charity => SetupStrings.kindCharityDesc,
  ClinicKind.other => SetupStrings.kindOtherDesc,
};

/// Who works at the front in this kind of clinic ("your assistant", "your receptionists").
String frontNounKey(ClinicKind? k) => switch (k) {
  ClinicKind.solo => SetupStrings.frontAssistant,
  ClinicKind.withCashier => SetupStrings.frontReceptionCashier,
  _ => SetupStrings.frontReception,
};

/// The picture for a kind of clinic (`assets/images/clinic_kinds`).
String kindAsset(ClinicKind k) => 'assets/images/clinic_kinds/${k.wire}.svg';
