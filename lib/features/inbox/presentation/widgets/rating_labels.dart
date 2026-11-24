import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_rating_card.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';

/// The words of a conversation's rating (specs/017 ui-contract "Rating card").
abstract final class RatingLabels {
  static AppTemperature? grade(String? g) => switch (g) {
    'hot' => AppTemperature.hot,
    'warm' => AppTemperature.warm,
    'cold' => AppTemperature.cold,
    _ => null,
  };

  static AppRatingConfidence? confidence(String? c) => switch (c) {
    'high' => AppRatingConfidence.high,
    'medium' => AppRatingConfidence.medium,
    'low' => AppRatingConfidence.low,
    _ => null,
  };

  static String concern(RatingConcern c) => switch (c) {
    RatingConcern.price => AutomationStrings.concernPrice,
    RatingConcern.clean => AutomationStrings.concernClean,
    RatingConcern.fear => AutomationStrings.concernFear,
    RatingConcern.place => AutomationStrings.concernPlace,
    RatingConcern.doctor => AutomationStrings.concernDoctor,
    RatingConcern.length => AutomationStrings.concernLength,
  }.tr();

  /// The service asked about, in words; null when none.
  static String? service(ConversationRating r) => switch (r.serviceKey) {
    RatingServiceKey.item => r.itemName,
    RatingServiceKey.generalCheckup => AutomationStrings.ratingGeneralCheckup.tr(),
    RatingServiceKey.unclear => AutomationStrings.ratingUnclear.tr(),
    _ => null,
  };

  /// "AI · 24 Nov 23:10", "Automatic", "Changed by Mona".
  static String source(ConversationRating r, String lang) => switch (r.source) {
    RatingSource.ai => AutomationStrings.ratingSourceAi.tr(
      args: <String>[r.ratedAt == null ? '' : AppFormat.dateTime(r.ratedAt!, lang)],
    ),
    RatingSource.automatic => AutomationStrings.ratingSourceAutomatic.tr(),
    RatingSource.manual =>
      (r.byName?.trim().isNotEmpty ?? false)
          ? AutomationStrings.ratingSourceManual.tr(args: <String>[r.byName!.trim()])
          : AutomationStrings.ratingSourceHand.tr(),
    null => '',
  };
}
