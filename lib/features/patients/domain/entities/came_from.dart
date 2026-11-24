import 'package:equatable/equatable.dart';

/// Where a person first came from (specs/016 "Came from"): the first ad, a direct message, or the
/// desk. The ad's details are read only by members who see the Inbox (ad touches sync to them).
enum CameFromKind { ad, directMessage, walkIn }

class CameFrom extends Equatable {
  const CameFrom({required this.kind, this.headline, this.at});

  final CameFromKind kind;

  /// The ad's headline (ads only; may be empty when Meta sent none).
  final String? headline;

  /// When the ad was clicked (ads only).
  final DateTime? at;

  @override
  List<Object?> get props => <Object?>[kind, headline, at];
}
