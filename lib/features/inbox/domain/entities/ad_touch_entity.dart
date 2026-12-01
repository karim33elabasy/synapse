import 'package:equatable/equatable.dart';

/// An ad (or a direct message) that brought a person (`ad_touches`, insert-only).
class AdTouchEntity extends Equatable {
  const AdTouchEntity({
    required this.id,
    required this.touchedAt,
    this.adId,
    this.headline,
    this.formPage,
  });

  final String id;

  /// Null means "Direct message".
  final String? adId;
  final String? headline;
  final DateTime touchedAt;

  /// A touch of the website form (specs/024): the page it was filled on (`home` or a slug); null for any other touch.
  final String? formPage;

  /// The page of a form touch: the `page:<slug>` headline, else the last part of the page's URL (`home` for none).
  static String formPageOf(String headline, String sourceUrl) {
    if (headline.startsWith('page:')) {
      return headline.substring(5);
    }
    final List<String> parts = (Uri.tryParse(sourceUrl)?.pathSegments ?? const <String>[])
        .where((String s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'home' : parts.last;
  }

  bool get fromForm => formPage != null;

  /// The campaign of a form touch, when its link had one (the headline holds `page:<slug>` when it had none).
  String? get formCampaign =>
      !fromForm || (headline ?? '').isEmpty || headline!.startsWith('page:') ? null : headline;

  bool get fromAd => adId != null && !fromForm;

  @override
  List<Object?> get props => <Object?>[id, adId, headline, touchedAt, formPage];
}
