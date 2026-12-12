import 'package:equatable/equatable.dart';

/// Where a person first came from (specs/016 "Came from"): the first ad, a direct message, or the
/// desk. The ad's details are read only by members who see the Inbox (ad touches sync to them).
enum CameFromKind { ad, directMessage, walkIn, form, heard }

class CameFrom extends Equatable {
  const CameFrom({
    required this.kind,
    this.headline,
    this.at,
    this.page,
    this.campaign,
    this.heard,
  });

  final CameFromKind kind;

  /// The ad's headline (ads only; may be empty when Meta sent none).
  final String? headline;

  /// When the ad was clicked (ads only).
  final DateTime? at;

  /// A website form (specs/024): the page it was filled on (`home` or a slug), and the campaign when the link had one.
  final String? page;
  final String? campaign;

  /// The answer to "How did you hear about us?" (referral, ad, website, other) when reception recorded one.
  final String? heard;

  @override
  List<Object?> get props => <Object?>[kind, headline, at, page, campaign, heard];
}
