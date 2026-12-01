// Column names of the catalog tables (slice 003). Keep in step with the server migrations.

abstract class DepartmentsCols {
  static const String name = 'name';
  static const String nameI18n = 'name_i18n';
  static const String colorIndex = 'color_index';

  /// The specialty's own follow-up policy (JSON text), null = the clinic's.
  static const String followUp = 'follow_up';
  static const String presetKey = 'preset_key';
  static const String isActive = 'is_active';
}

abstract class CatalogItemsCols {
  static const String departmentId = 'department_id';
  static const String kind = 'kind';
  static const String serviceType = 'service_type';
  static const String name = 'name';
  static const String nameI18n = 'name_i18n';
  static const String code = 'code';
  static const String durationMin = 'duration_min';

  /// 1–4 slots in a row per booking; null = from the length (phase 2 scheduling model).
  static const String slots = 'slots';
  static const String defaultPriceMinor = 'default_price_minor';
  static const String presetKey = 'preset_key';
  static const String searchText = 'search_text';
  static const String isActive = 'is_active';

  /// How the item's lab or material cost is known (specs/015 R5): none, fixed or percent.
  static const String costKind = 'cost_kind';

  /// Minor units when fixed (per unit), basis points of the price when percent.
  static const String costValue = 'cost_value';

  /// Shown on the clinic's website (specs/024); on by default.
  static const String shownOnline = 'shown_online';
}

abstract class ItemPricesCols {
  static const String itemId = 'item_id';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String payerId = 'payer_id';
  static const String priceMinor = 'price_minor';
}

abstract class PriceChangesCols {
  static const String itemId = 'item_id';
  static const String scope = 'scope';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String oldMinor = 'old_minor';
  static const String newMinor = 'new_minor';
  static const String currency = 'currency';
  static const String bulkId = 'bulk_id';
  static const String note = 'note';
  static const String changedAt = 'changed_at';
}

/// `visit_charge_rules` (phase 2): exactly one of department_id / doctor_id.
abstract class VisitChargeRulesCols {
  static const String departmentId = 'department_id';
  static const String doctorId = 'doctor_id';
  static const String itemId = 'item_id';

  /// `every_visit`, `new_visit` or `first_visit`.
  static const String appliesOn = 'applies_on';
  static const String isActive = 'is_active';
  static const String sort = 'sort';
}
