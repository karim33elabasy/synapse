import 'package:synapse/core/strings/setup_strings.dart';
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
    SetupPage.basics => const SetupPageTexts(
      name: SetupStrings.pageBasics,
      question: SetupStrings.basicsQuestion,
      why: SetupStrings.basicsWhy,
      info: SetupStrings.basicsInfo,
    ),
    SetupPage.specialties => const SetupPageTexts(
      name: SetupStrings.pageSpecialties,
      question: SetupStrings.specQuestion,
      why: SetupStrings.specWhy,
      info: SetupStrings.specInfo,
    ),
    SetupPage.doctors => const SetupPageTexts(
      name: SetupStrings.pageDoctors,
      question: SetupStrings.docQuestion,
      why: SetupStrings.docWhy,
      info: SetupStrings.docInfo,
    ),
    SetupPage.prices => const SetupPageTexts(
      name: SetupStrings.pagePrices,
      question: SetupStrings.priceQuestion,
      why: SetupStrings.priceWhy,
      info: SetupStrings.priceInfo,
    ),
    SetupPage.work => const SetupPageTexts(
      name: SetupStrings.pageWork,
      question: SetupStrings.workQuestion,
      why: SetupStrings.workWhy,
      info: SetupStrings.workInfo,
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
