/// Columns of the growth engine tables (specs/016). Never write a column name as a literal elsewhere.
abstract class ChannelConnectionsCols {
  static const String channel = 'channel';
  static const String phoneNumberId = 'phone_number_id';
  static const String displayPhone = 'display_phone';
  static const String status = 'status';
  static const String brokenReason = 'broken_reason';
  static const String quality = 'quality';
  static const String messagingLimit = 'messaging_limit';
  static const String tokenExpiresAt = 'token_expires_at';
  static const String checkedAt = 'checked_at';
  static const String freeServiceUsed = 'free_service_used';
  static const String freeWindowHours = 'free_window_hours';
  static const String replyLimitMinutes = 'reply_limit_minutes';
  static const String manualDailyLimit = 'manual_daily_limit';

  /// The template notices are subscribed (specs/017): set by the first notice or by `wa-templates refresh`.
  static const String wabaStatusFields = 'waba_status_fields';

  /// Why "Connect Facebook & Instagram" did not work (`page_token:pages_messaging`, `no_instagram_account`).
  static const String setupError = 'setup_error';

  /// The WhatsApp business name Meta verified for the number (F32: it should look like the clinic's name).
  static const String verifiedName = 'verified_name';
}

abstract class ChannelIdentitiesCols {
  static const String channel = 'channel';
  static const String address = 'address';
  static const String platformUserId = 'platform_user_id';
  static const String profileName = 'profile_name';
  static const String contactId = 'contact_id';
  static const String waState = 'wa_state';
  static const String waStateBy = 'wa_state_by';
  static const String undeliverableCount = 'undeliverable_count';
  static const String permission = 'permission';
  static const String permissionAt = 'permission_at';
  static const String permissionSource = 'permission_source';
  static const String lastInboundAt = 'last_inbound_at';
  static const String lastDeliveredAt = 'last_delivered_at';
  static const String lastReadAt = 'last_read_at';
  static const String lastReplyAt = 'last_reply_at';
  static const String sent90 = 'sent_90';
  static const String delivered90 = 'delivered_90';
  static const String read90 = 'read_90';
  static const String replied90 = 'replied_90';
  static const String medianReadSecs = 'median_read_secs';
  static const String medianReplySecs = 'median_reply_secs';
  static const String readsKnown = 'reads_known';
  static const String engagement = 'engagement';

  /// Meta's per-person marketing limit (131049): no marketing retried before this time (specs/017).
  static const String marketingHeldUntil = 'marketing_held_until';
}

abstract class AdTouchesCols {
  static const String contactId = 'contact_id';
  static const String identityId = 'identity_id';
  static const String channel = 'channel';
  static const String adId = 'ad_id';
  static const String clickId = 'click_id';
  static const String headline = 'headline';
  static const String sourceUrl = 'source_url';
  static const String sourceType = 'source_type';
  static const String touchedAt = 'touched_at';
}

abstract class ConversationsCols {
  static const String identityId = 'identity_id';
  static const String contactId = 'contact_id';
  static const String connectionId = 'connection_id';
  static const String lastMessageAt = 'last_message_at';
  static const String lastMessagePreview = 'last_message_preview';
  static const String lastDirection = 'last_direction';
  static const String waitingSince = 'waiting_since';
  static const String windowEndsAt = 'window_ends_at';
  static const String freeEndsAt = 'free_ends_at';
  static const String unreadCount = 'unread_count';
  static const String firstTouchId = 'first_touch_id';
  static const String pendingPhone = 'pending_phone';
  static const String pendingPhoneAnswer = 'pending_phone_answer';
  static const String needsPerson = 'needs_person';
  static const String messageCount = 'message_count';
  static const String rating = 'rating';
  static const String ratingSource = 'rating_source';
  static const String ratingAt = 'rating_at';

  // The AI rating (specs/017, station 5). `rating_claim_at` never leaves the server.
  static const String aiItemId = 'ai_item_id';
  static const String aiServiceKey = 'ai_service_key';
  static const String aiConcerns = 'ai_concerns';
  static const String aiScore = 'ai_score';
  static const String aiConfidence = 'ai_confidence';
  static const String aiReason = 'ai_reason';
  static const String ratingChecked = 'rating_checked';
  static const String ratedUptoAt = 'rated_upto_at';
  static const String newSinceRating = 'new_since_rating';
  static const String needsRating = 'needs_rating';
  static const String ratingPriority = 'rating_priority';
}

abstract class MessagesCols {
  static const String conversationId = 'conversation_id';
  static const String direction = 'direction';
  static const String kind = 'kind';
  static const String body = 'body';
  static const String mediaId = 'media_id';
  static const String mediaMime = 'media_mime';
  static const String providerId = 'provider_id';
  static const String sentVia = 'sent_via';
  static const String state = 'state';
  static const String sentAt = 'sent_at';
  static const String deliveredAt = 'delivered_at';
  static const String readAt = 'read_at';
  static const String failedAt = 'failed_at';
  static const String failureCode = 'failure_code';
  static const String senderMemberId = 'sender_member_id';
  static const String occurredAt = 'occurred_at';

  /// Local only (never on the server): the person a manual message is for. `record_manual_message`
  /// takes the person, because a first manual message has no conversation yet.
  static const String contactId = 'contact_id';

  // The engine's sends and their price (specs/017).
  static const String templateId = 'template_id';
  static const String runId = 'run_id';
  static const String sendId = 'send_id';
  static const String replyPayload = 'reply_payload';
  static const String contextProviderId = 'context_provider_id';
  static const String pricingCategory = 'pricing_category';
  static const String billable = 'billable';
  static const String costUsdMicro = 'cost_usd_micro';
  static const String costConfirmed = 'cost_confirmed';

  /// The flow of an engine message (filled by the server from the run), for the lines that name it.
  static const String flowId = 'flow_id';
}

abstract class OpportunitiesCols {
  static const String contactId = 'contact_id';
  static const String subjectKind = 'subject_kind';
  static const String subjectId = 'subject_id';
  static const String subjectText = 'subject_text';
  static const String stage = 'stage';
  static const String lostReason = 'lost_reason';
  static const String touchId = 'touch_id';
  static const String openedAt = 'opened_at';
  static const String stageAt = 'stage_at';
  // One of the nine reasons of a lost journey (specs/019 FR-023); null unless stage = 'lost'. `lost_reason` stays
  // the optional note.
  static const String lostReasonCode = 'lost_reason_code';
}

/// `lead_links` (upload only): the lead [leadId] joins the patient [patientId] (`link_lead`).
abstract class LeadLinksCols {
  static const String leadId = 'lead_id';
  static const String patientId = 'patient_id';
}

abstract class TagsCols {
  static const String key = 'key';
  static const String nameEn = 'name_en';
  static const String nameAr = 'name_ar';
  static const String descriptionEn = 'description_en';
  static const String descriptionAr = 'description_ar';
  static const String colorIndex = 'color_index';
  static const String departmentId = 'department_id';
  static const String subSpecialty = 'sub_specialty';
  static const String kind = 'kind';
  static const String defaultDays = 'default_days';
  static const String stage = 'stage';
  static const String ruleKey = 'rule_key';
  static const String owner = 'owner';
  static const String sort = 'sort';
  static const String archivedAt = 'archived_at';

  /// Tags sharing a group never sit on one person together: adding one replaces the other (review A item 14).
  static const String exclusiveGroup = 'exclusive_group';
}

abstract class ContactTagsCols {
  static const String contactId = 'contact_id';
  static const String tagId = 'tag_id';
  static const String addedByKind = 'added_by_kind';
  static const String addedBy = 'added_by';
  static const String addedAt = 'added_at';
  static const String expiresAt = 'expires_at';
}

abstract class EngagementSettingsCols {
  static const String hotReplyMinutes = 'hot_reply_minutes';
  static const String hotWithinDays = 'hot_within_days';
  static const String readsNoReplyAfter = 'reads_no_reply_after';
  static const String doesNotReadAfter = 'does_not_read_after';
  static const String coldAfterDays = 'cold_after_days';

  // The final temperature (specs/017, decision 6): weight of the AI rating and the two minimums.
  static const String intentWeight = 'intent_weight';
  static const String hotMin = 'hot_min';
  static const String warmMin = 'warm_min';

  // The clinic's own AI rating switch (owner's decision 2026-11-25), and the platform side the device cannot read
  // (ai_settings: on with a key), kept on the row by the server; read-only here.
  static const String aiRating = 'ai_rating';
  static const String aiPlatformOn = 'ai_platform_on';
}

abstract class AppConfigCols {
  static const String switches = 'switches';
  static const String minVersion = 'min_version';
  static const String messageEn = 'message_en';
  static const String messageAr = 'message_ar';
}

/// Local only: inbox alerts already shown on this PC (so a sound plays once per message).
abstract class InboxAlertMarksCols {
  static const String messageId = 'message_id';
  static const String shownAt = 'shown_at';
}
