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
  // Slice 009: the full patient profile.
  static const String nationalId = 'national_id';
  static const String email = 'email';
  static const String familyRole = 'family_role';
  static const String guardianContactId = 'guardian_contact_id';
  static const String guardianName = 'guardian_name';
  static const String guardianPhoneE164 = 'guardian_phone_e164';
  static const String guardianRelation = 'guardian_relation';
  static const String payerId = 'payer_id';
  static const String payerMemberNo = 'payer_member_no';
  static const String alertKinds = 'alert_kinds';
  static const String mergedIntoId = 'merged_into_id';

  /// Walk-in registered with the minimum details; the profile still needs completing (slice 010).
  static const String needsCompletion = 'needs_completion';
  // Growth engine (specs/016): written on the server only.
  static const String firstTouchId = 'first_touch_id';
  static const String temperature = 'temperature';
  static const String temperatureAt = 'temperature_at';
  static const String doNotMessage = 'do_not_message';

  /// "Share with Meta" (specs/023): on unless the owner turned it off for this person; written by the PC through
  /// `merge_contact`'s own route (reports.money_ads). Null on a PC that has not synced it yet means on.
  static const String adsShare = 'ads_share';

  /// How the caller voice says the name (review A item 10); null = the name itself. Edited in the patient form only.
  static const String spokenName = 'spoken_name';

  /// How many live flows the person is in (specs/017), written by the server for members without automation.view.
  static const String liveFlows = 'live_flows';
  // Milestones stamped once by the server (specs/019 R5); never written by a PC.
  static const String talkedAt = 'talked_at';
  static const String readyAt = 'ready_at';

  // The person's lifecycle stage (specs/031 Person API): worked out by the server from real events and synced
  // down; a PC that has not received it yet works it out locally with the same rule. Never written by a PC.
  static const String stage = 'stage';
  static const String stageAt = 'stage_at';

  /// `lost` or `contacted` when set by hand (`person_set_stage`), with its reason and note.
  static const String stageManual = 'stage_manual';
  static const String stageReason = 'stage_reason';
  static const String stageNote = 'stage_note';
  static const String lastTouchId = 'last_touch_id';

  /// The staff member who looks after this person (`person_assign`).
  static const String ownerMemberId = 'owner_member_id';

  /// specs/031 shared numbers: how this person is related to the PRIMARY OWNER of their main number (`son`,
  /// `daughter`, `husband`, `wife`, `father`, `mother`, `brother`, `sister`, `relative`, `companion`, `other`), or
  /// `unknown` when reception still has to answer "same person, or who?". Null: they hold the number themselves.
  static const String phoneRelation = 'phone_relation';

  /// `phone` (default) or `phone2`: the number to call or message first.
  static const String phonePreferred = 'phone_preferred';
}

/// `phone_owners` (specs/031): the primary owner of each number. Written by the server only; synced down.
abstract class PhoneOwnersCols {
  static const String phoneE164 = 'phone_e164';
  static const String contactId = 'contact_id';
  static const String setAt = 'set_at';
}

abstract class ContactAlertsCols {
  static const String contactId = 'contact_id';
  static const String kind = 'kind';
  static const String text = 'text';
  static const String recordedAt = 'recorded_at';
  static const String recheckOn = 'recheck_on';
}

abstract class PayersCols {
  static const String kind = 'kind';
  static const String name = 'name';
  static const String nameI18n = 'name_i18n';
  static const String isActive = 'is_active';
}

abstract class PatientFlagsCols {
  static const String name = 'name';
  static const String nameI18n = 'name_i18n';
  static const String colorIndex = 'color_index';
  static const String sort = 'sort';
  static const String isActive = 'is_active';
}

abstract class ContactFlagsCols {
  static const String contactId = 'contact_id';
  static const String flagId = 'flag_id';
}

abstract class ChannelConsentsCols {
  static const String channel = 'channel';
  static const String address = 'address';
  static const String status = 'status';
  static const String source = 'source';
  static const String changedAt = 'changed_at';
}

abstract class ConsentChangesCols {
  static const String consentId = 'consent_id';
  static const String contactId = 'contact_id';
  static const String fromStatus = 'from_status';
  static const String toStatus = 'to_status';
  static const String source = 'source';
}

abstract class ContactMergesCols {
  static const String survivorId = 'survivor_id';
  static const String mergedId = 'merged_id';
  static const String choices = 'choices';
  static const String reason = 'reason';
  static const String mergedAt = 'merged_at';
}
