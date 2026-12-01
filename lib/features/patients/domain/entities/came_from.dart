import 'package:equatable/equatable.dart';

/// Where a person first came from (specs/016 "Came from"): the first ad, a direct message, or the
/// desk. The ad's details are read only by members who see the Inbox (ad touches sync to them).
enum CameFromKind { ad, directMessage, walkIn, form }

class CameFrom extends Equatable {
  const CameFrom({required this.kind, this.headline, this.at, this.page, this.campaign});

  final CameFromKind kind;

  /// The ad's headline (ads only; may be empty when Meta sent none).
  final String? headline;

  /// When the ad was clicked (ads only).
  final DateTime? at;

  /// A website form (specs/024): the page it was filled on (`home` or a slug), and the campaign when the link had one.
  final String? page;
  final String? campaign;

  @override
  List<Object?> get props => <Object?>[kind, headline, at, page, campaign];
}
