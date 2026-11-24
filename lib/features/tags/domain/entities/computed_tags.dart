import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// The computed tags shipped with the app (data-model.md "Computed tags shipped"). They have no
/// rows: each is worked out from the clinic's data when it is shown or filtered on (FR-032), with
/// the local SQL of `ComputedTagSql`. Their ids are `rule:<key>`.
abstract final class ComputedTags {
  static const String idPrefix = 'rule:';

  static const String isLead = 'is_lead';
  static const String isPatient = 'is_patient';
  static const String wroteOnWhatsapp = 'wrote_on_whatsapp';
  static const String cameFromAd = 'came_from_ad';
  static const String directMessage = 'direct_message';
  static const String tempHot = 'temp_hot';
  static const String tempWarm = 'temp_warm';
  static const String tempCold = 'temp_cold';
  static const String tempUnreachable = 'temp_unreachable';
  static const String tempNotInterested = 'temp_not_interested';
  static const String engEngaged = 'eng_engaged';
  static const String engReadsNoReply = 'eng_reads_no_reply';
  static const String engDoesNotRead = 'eng_does_not_read';
  static const String hasWhatsapp = 'has_whatsapp';
  static const String noWhatsapp = 'no_whatsapp';
  static const String noVisit6m = 'no_visit_6m';
  static const String noVisit12m = 'no_visit_12m';
  static const String waitingForReply = 'waiting_for_reply';

  // specs/017 (data model "Computed tags added"): the conversation's rating, the flows, the next step.
  static const String aiHot = 'ai_hot';
  static const String aiWarm = 'ai_warm';
  static const String aiCold = 'ai_cold';
  static const String aiUnrated = 'ai_unrated';
  static const String aiConcernPrice = 'ai_concern_price';
  static const String aiConcernClean = 'ai_concern_clean';
  static const String aiConcernFear = 'ai_concern_fear';
  static const String aiConcernPlace = 'ai_concern_place';
  static const String aiConcernDoctor = 'ai_concern_doctor';
  static const String aiConcernLength = 'ai_concern_length';
  static const String aiLowConfidence = 'ai_low_confidence';
  static const String inAnyFlow = 'in_any_flow';
  static const String inCareFlow = 'in_care_flow';
  static const String inSalesFlow = 'in_sales_flow';
  static const String serviceNoNextStep = 'service_no_next_step';

  /// The bit of each concern tag in `conversations.ai_concerns`.
  static const Map<String, int> concernBits = <String, int>{
    aiConcernPrice: 1,
    aiConcernClean: 2,
    aiConcernFear: 4,
    aiConcernPlace: 8,
    aiConcernDoctor: 16,
    aiConcernLength: 32,
  };

  /// Every shipped rule key, in the order the catalogue and the filter list them.
  static const List<String> keys = <String>[
    isLead,
    isPatient,
    wroteOnWhatsapp,
    cameFromAd,
    directMessage,
    tempHot,
    tempWarm,
    tempCold,
    tempUnreachable,
    tempNotInterested,
    engEngaged,
    engReadsNoReply,
    engDoesNotRead,
    hasWhatsapp,
    noWhatsapp,
    noVisit6m,
    noVisit12m,
    waitingForReply,
    aiHot,
    aiWarm,
    aiCold,
    aiUnrated,
    aiConcernPrice,
    aiConcernClean,
    aiConcernFear,
    aiConcernPlace,
    aiConcernDoctor,
    aiConcernLength,
    aiLowConfidence,
    inAnyFlow,
    inCareFlow,
    inSalesFlow,
    serviceNoNextStep,
  ];

  /// Shown in filters but not on a profile, where the header already says it.
  static const Set<String> hiddenOnProfile = <String>{isPatient};

  static String idOf(String key) => '$idPrefix$key';

  static bool isComputedId(String id) => id.startsWith(idPrefix);

  /// The rule key of a `rule:<key>` id; null for a stored tag's id.
  static String? keyOf(String id) => isComputedId(id) ? id.substring(idPrefix.length) : null;

  /// The shipped computed tag [key] as a catalogue entry (its name is worded by [nameKey]).
  static TagEntity entityOf(String key, {int sort = 0}) => TagEntity(
    id: idOf(key),
    key: key,
    nameEn: key,
    kind: TagKind.computed,
    ruleKey: key,
    owner: TagOwner.system,
    sort: sort,
  );

  /// All shipped computed tags, in [keys] order.
  static List<TagEntity> get all => <TagEntity>[
    for (int i = 0; i < keys.length; i++) entityOf(keys[i], sort: i),
  ];

  /// The translation key of the tag's name; null for an unknown key.
  static String? nameKey(String key) => switch (key) {
    isLead => TagStrings.systemIsLead,
    isPatient => TagStrings.systemIsPatient,
    wroteOnWhatsapp => TagStrings.systemWroteOnWhatsapp,
    cameFromAd => TagStrings.systemCameFromAd,
    directMessage => TagStrings.systemDirectMessage,
    tempHot => InboxStrings.temperatureHot,
    tempWarm => InboxStrings.temperatureWarm,
    tempCold => InboxStrings.temperatureCold,
    tempUnreachable => InboxStrings.temperatureUnreachable,
    tempNotInterested => InboxStrings.temperatureNotInterested,
    engEngaged => InboxStrings.engagementEngaged,
    engReadsNoReply => InboxStrings.engagementReadsNoReply,
    engDoesNotRead => InboxStrings.engagementDoesNotRead,
    hasWhatsapp => TagStrings.systemHasWhatsapp,
    noWhatsapp => TagStrings.systemNoWhatsapp,
    noVisit6m => TagStrings.systemNoVisit6m,
    noVisit12m => TagStrings.systemNoVisit12m,
    waitingForReply => TagStrings.systemWaitingForReply,
    aiHot => TagStrings.systemAiHot,
    aiWarm => TagStrings.systemAiWarm,
    aiCold => TagStrings.systemAiCold,
    aiUnrated => TagStrings.systemAiUnrated,
    aiConcernPrice => TagStrings.systemAiConcernPrice,
    aiConcernClean => TagStrings.systemAiConcernClean,
    aiConcernFear => TagStrings.systemAiConcernFear,
    aiConcernPlace => TagStrings.systemAiConcernPlace,
    aiConcernDoctor => TagStrings.systemAiConcernDoctor,
    aiConcernLength => TagStrings.systemAiConcernLength,
    aiLowConfidence => TagStrings.systemAiLowConfidence,
    inAnyFlow => TagStrings.systemInAnyFlow,
    inCareFlow => TagStrings.systemInCareFlow,
    inSalesFlow => TagStrings.systemInSalesFlow,
    serviceNoNextStep => TagStrings.systemServiceNoNextStep,
    _ => null,
  };

  /// The translation key of "What adds it"; null for an unknown key.
  static String? whyKey(String key) => switch (key) {
    isLead => TagStrings.systemIsLeadWhy,
    isPatient => TagStrings.systemIsPatientWhy,
    wroteOnWhatsapp => TagStrings.systemWroteOnWhatsappWhy,
    cameFromAd => TagStrings.systemCameFromAdWhy,
    directMessage => TagStrings.systemDirectMessageWhy,
    tempHot ||
    tempWarm ||
    tempCold ||
    tempUnreachable ||
    tempNotInterested => TagStrings.systemTemperatureWhy,
    engEngaged || engReadsNoReply || engDoesNotRead => TagStrings.systemEngagementWhy,
    hasWhatsapp => TagStrings.systemHasWhatsappWhy,
    noWhatsapp => TagStrings.systemNoWhatsappWhy,
    noVisit6m || noVisit12m => TagStrings.systemNoVisitWhy,
    waitingForReply => TagStrings.systemWaitingForReplyWhy,
    aiHot ||
    aiWarm ||
    aiCold ||
    aiConcernPrice ||
    aiConcernClean ||
    aiConcernFear ||
    aiConcernPlace ||
    aiConcernDoctor ||
    aiConcernLength => TagStrings.systemAiRatingWhy,
    aiUnrated => TagStrings.systemAiUnratedWhy,
    aiLowConfidence => TagStrings.systemAiLowConfidenceWhy,
    inAnyFlow || inCareFlow || inSalesFlow => TagStrings.systemInFlowWhy,
    serviceNoNextStep => TagStrings.systemServiceNoNextStepWhy,
    _ => null,
  };
}
