// Column names of the doctor tables (slice 003). Keep in step with the server migrations.

abstract class DoctorsCols {
  static const String name = 'name';
  static const String title = 'title';
  static const String departmentId = 'department_id';
  static const String phoneE164 = 'phone_e164';
  static const String notes = 'notes';
  static const String branchIds = 'branch_ids';
  static const String offersAllOfSpecialty = 'offers_all_of_specialty';
  static const String isActive = 'is_active';
  static const String searchText = 'search_text';

  /// The doctor's own follow-up rule `{mode, days, fee, max_free}` as JSON; null = like the specialty.
  static const String followUp = 'follow_up';

  /// male / female, null = neutral wording (review A item 12): «دكتور/دكتورة» in calls and messages.
  static const String gender = 'gender';

  /// How the caller voice says the name; null = the name itself (review A item 10).
  static const String spokenName = 'spoken_name';

  /// Shown on the clinic's website (specs/024); on by default.
  static const String shownOnline = 'shown_online';

  /// The name in other languages for the website, `{lang: text}` as JSON (specs/024).
  static const String nameI18n = 'name_i18n';
}

/// The clinic's pronunciation dictionary (phase 3): a written word and how the caller voice says it.
abstract class SpokenWordsCols {
  static const String written = 'written';
  static const String spoken = 'spoken';
  static const String lang = 'lang';
}

abstract class DoctorServicesCols {
  static const String doctorId = 'doctor_id';
  static const String itemId = 'item_id';
  static const String rule = 'rule';
}

abstract class DoctorSchedulesCols {
  static const String doctorId = 'doctor_id';
  static const String kind = 'kind';
  static const String validFrom = 'valid_from';
  static const String validTo = 'valid_to';
  static const String label = 'label';

  /// The period's own booking policy (wire value); null follows the doctor's (phase 2).
  static const String policy = 'policy';
}

abstract class DoctorPeriodsCols {
  static const String scheduleId = 'schedule_id';
  static const String doctorId = 'doctor_id';
  static const String branchId = 'branch_id';
  static const String weekday = 'weekday';
  static const String starts = 'starts';
  static const String ends = 'ends';
  static const String room = 'room';
  static const String label = 'label';

  /// The period's own booking policy (wire value); null follows the doctor's (phase 2).
  static const String policy = 'policy';
}
