import 'package:equatable/equatable.dart';

/// Why a figure shows a dash (FR-021).
enum TileDash { adsNotConnected, needsInternet, notRead, notConnected }

/// One tile's figure with the same figure for the period before; [dash] when it cannot be computed.
class TileValue extends Equatable {
  const TileValue({this.current, this.previous, this.dash});

  const TileValue.dash(TileDash this.dash) : current = null, previous = null;

  final int? current;
  final int? previous;
  final TileDash? dash;

  @override
  List<Object?> get props => <Object?>[current, previous, dash];
}

/// The ten tiles of FR-018 for a period (research R11). Money tiles are null for a member without
/// reports.money_ads (never computed, not merely hidden).
class DashboardTiles extends Equatable {
  const DashboardTiles({
    required this.leads,
    required this.bookings,
    required this.arrivals,
    required this.revenueMinor,
    required this.pendingMinor,
    required this.recallNotBooked,
    required this.unansweredNow,
    this.leadsByAd = 0,
    this.leadsByPost = 0,
    this.leadsDirect = 0,
    this.leadsUnknown = 0,
    this.spendMinor,
    this.roasX1000,
  });

  final TileValue leads;
  final int leadsByAd;
  final int leadsByPost;
  final int leadsDirect;
  final int leadsUnknown;
  final TileValue bookings;
  final TileValue arrivals;
  final TileValue revenueMinor;
  final TileValue? spendMinor;
  final TileValue? roasX1000;
  final TileValue pendingMinor;
  final TileValue recallNotBooked;
  final TileValue unansweredNow;

  @override
  List<Object?> get props => <Object?>[
    leads,
    leadsByAd,
    leadsByPost,
    leadsDirect,
    leadsUnknown,
    bookings,
    arrivals,
    revenueMinor,
    spendMinor,
    roasX1000,
    pendingMinor,
    recallNotBooked,
    unansweredNow,
  ];
}
