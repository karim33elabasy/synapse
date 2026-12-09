/// `patient_files` (specs/031 W-12): X-rays, photos, consent forms, lab slips and letters of one patient. The file
/// itself is in the clinic's storage under [storageKey]; this row is what every PC knows about it.
abstract class PatientFilesCols {
  static const String branchId = 'branch_id';
  static const String contactId = 'contact_id';

  /// `xray`, `photo`, `consent`, `lab`, `referral`, `other`.
  static const String kind = 'kind';
  static const String title = 'title';

  /// The day the picture was taken or the paper was signed (`YYYY-MM-DD`).
  static const String takenAt = 'taken_at';

  /// FDI tooth numbers, comma separated ("11,21"); null when not about a tooth.
  static const String teeth = 'teeth';
  static const String visitId = 'visit_id';
  static const String planId = 'plan_id';

  /// `before` or `after` for a pair of photos; [pairOf] on the "after" names its "before".
  static const String phase = 'phase';
  static const String pairOf = 'pair_of';
  static const String sizeBytes = 'size_bytes';

  /// `image/jpeg`, `image/png` or `application/pdf`.
  static const String mime = 'mime';

  /// `<org>/patients/<contact>/<file id>.<ext>` in the `clinic-files` bucket.
  static const String storageKey = 'storage_key';
}
