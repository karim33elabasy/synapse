import 'package:equatable/equatable.dart';

/// An ad (or a direct message) that brought a person (`ad_touches`, insert-only).
class AdTouchEntity extends Equatable {
  const AdTouchEntity({required this.id, required this.touchedAt, this.adId, this.headline});

  final String id;

  /// Null means "Direct message".
  final String? adId;
  final String? headline;
  final DateTime touchedAt;

  bool get fromAd => adId != null;

  @override
  List<Object?> get props => <Object?>[id, adId, headline, touchedAt];
}
