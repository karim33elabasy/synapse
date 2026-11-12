/// Keys for services, prices and doctors (`catalog.*`). Placeholders: `{}` takes one value.
abstract class CatalogStrings {
  static const String priceInvalid = 'catalog.validation.price_invalid';
  static const String priceNegative = 'catalog.validation.price_negative';
  static const String priceTooHigh = 'catalog.validation.price_too_high';
  static const String priceDecimals = 'catalog.validation.price_decimals';

  static const String title = 'catalog.title';
  static const String searchHint = 'catalog.search_hint';
  static const String needsPriceChip = 'catalog.needs_price_chip';
  static const String allSpecialties = 'catalog.all_specialties';
  static const String emptyTitle = 'catalog.empty_title';
  static const String emptyBody = 'catalog.empty_body';
  static const String columnName = 'catalog.columns.name';
  static const String columnSpecialty = 'catalog.columns.specialty';
  static const String columnMinutes = 'catalog.columns.minutes';
  static const String columnPrice = 'catalog.columns.price';
  static const String minutes = 'catalog.minutes';
  static const String priceNeeds = 'catalog.price.needs';
  static const String priceFree = 'catalog.price.free';
  static const String servicesCount = 'catalog.services_count';
  static const String noSearchResults = 'catalog.no_search_results';

  static const String chooseTitle = 'catalog.choose.title';
  static const String chooseIntro = 'catalog.choose.intro';
  static const String chooseNext = 'catalog.choose.next';
  static const String chooseBack = 'catalog.choose.back';
  static const String chooseAdd = 'catalog.choose.add';
  static const String chooseNothing = 'catalog.choose.nothing';
  static const String chooseAlready = 'catalog.choose.already';
  static const String chooseDone = 'catalog.choose.done';
  static const String chooseStepSpecialties = 'catalog.choose.step_specialties';
  static const String chooseStepServices = 'catalog.choose.step_services';
}
