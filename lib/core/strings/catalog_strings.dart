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

  static const String priceEntryTitle = 'catalog.price_entry.title';
  static const String priceEntryOpen = 'catalog.price_entry.open';
  static const String priceEntryRemaining = 'catalog.price_entry.remaining';
  static const String bulkTitle = 'catalog.bulk.title';
  static const String bulkOpen = 'catalog.bulk.open';
  static const String bulkRaise = 'catalog.bulk.raise';
  static const String bulkLower = 'catalog.bulk.lower';
  static const String bulkPercent = 'catalog.bulk.percent';
  static const String bulkRounding = 'catalog.bulk.rounding';
  static const String bulkScope = 'catalog.bulk.scope';
  static const String bulkScopeAll = 'catalog.bulk.scope_all';
  static const String bulkScopeSpecialty = 'catalog.bulk.scope_specialty';
  static const String bulkNote = 'catalog.bulk.note';
  static const String bulkApply = 'catalog.bulk.apply';
  static const String bulkDone = 'catalog.bulk.done';
  static const String bulkSkipUnpriced = 'catalog.bulk.skip_unpriced';
  static const String bulkSkipZero = 'catalog.bulk.skip_zero';
  static const String bulkColumnNew = 'catalog.bulk.column_new';
  static const String roundNone = 'catalog.round.none';
  static const String roundOne = 'catalog.round.one';
  static const String roundFive = 'catalog.round.five';
  static const String roundTen = 'catalog.round.ten';
  static const String roundFifty = 'catalog.round.fifty';
  static const String detailPrice = 'catalog.detail.price';
  static const String detailEdit = 'catalog.detail.edit';
  static const String detailHistory = 'catalog.detail.history';
  static const String detailNoHistory = 'catalog.detail.no_history';
  static const String detailFromTo = 'catalog.detail.from_to';
  static const String detailBy = 'catalog.detail.by';
  static const String detailNote = 'catalog.detail.note';
  static const String bulkPercentInvalid = 'catalog.validation.bulk_percent';
}
