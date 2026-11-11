/// Columns of `contacts` used so far (Master Plan section 6.3). Patients are stored here.
abstract class ContactsCols {
  static const String code = 'code';
  static const String fullName = 'full_name';
  static const String phoneE164 = 'phone_e164';
  static const String phone2 = 'phone2';
  static const String gender = 'gender';
  static const String birthDate = 'birth_date';
  static const String birthDateIsEstimate = 'birth_date_is_estimate';
  static const String area = 'area';
  static const String notes = 'notes';
  static const String familyId = 'family_id';
  static const String source = 'source';
  static const String lifecycle = 'lifecycle';
  static const String firstBranchId = 'first_branch_id';
  static const String searchText = 'search_text';
}
