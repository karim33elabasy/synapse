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

/// Where a lead's first message came from (research R2, R11).
enum LeadSource {
  ad('ad'),
  post('post'),
  direct('direct'),
  unknown('unknown');

  const LeadSource(this.key);

  /// The server's key (`growth_report` funnel source, the leads split).
  final String key;
}

/// One period's figures worked out from the clinic's rows (research R11), before they become tiles.
class PeriodFigures extends Equatable {
  const PeriodFigures({
    this.leadsBySource = const <LeadSource, int>{},
    this.bookings = 0,
    this.bookingsNew = 0,
    this.bookingsCancelled = 0,
    this.arrivals = 0,
    this.arrivalsNew = 0,
    this.recallNotBooked,
    this.lateSharePermille,
    this.medianReplyMinutes,
    this.repliesKnown = true,
    this.leadIds = const <String>[],
    this.recallIds = const <String>[],
  });

  final Map<LeadSource, int> leadsBySource;

  /// The people behind the leads and recall-not-booked figures (the tiles' lists, FR-019).
  final List<String> leadIds;
  final List<String> recallIds;
  final int bookings;
  final int bookingsNew;
  final int bookingsCancelled;
  final int arrivals;
  final int arrivalsNew;

  /// Null when the PC does not hold the runs of the period (R6).
  final int? recallNotBooked;
  final int? lateSharePermille;
  final int? medianReplyMinutes;

  /// False when the PC does not hold the period's messages (30 days, R6).
  final bool repliesKnown;

  int get leads => leadsBySource.values.fold(0, (int a, int b) => a + b);

  @override
  List<Object?> get props => <Object?>[
    leadsBySource,
    bookings,
    bookingsNew,
    bookingsCancelled,
    arrivals,
    arrivalsNew,
    recallNotBooked,
    lateSharePermille,
    medianReplyMinutes,
    repliesKnown,
    leadIds,
    recallIds,
  ];
}

/// The clinic's WhatsApp number as last read (whole clinic, R11).
class WhatsAppHealth extends Equatable {
  const WhatsAppHealth({this.quality, this.messagingLimit, this.checkedAt, this.connected = true});

  /// `high`, `medium`, `low`, `unknown` or null (not read yet).
  final String? quality;
  final String? messagingLimit;
  final DateTime? checkedAt;
  final bool connected;

  @override
  List<Object?> get props => <Object?>[quality, messagingLimit, checkedAt, connected];
}

/// The ten tiles of FR-018 for a period (research R11), each with the period before. Money tiles ([spendMinor],
/// [roasX1000]) are null for a member without reports.money_ads (never computed, not merely hidden).
class DashboardTiles extends Equatable {
  const DashboardTiles({
    required this.leads,
    required this.bookings,
    required this.arrivals,
    required this.revenueMinor,
    required this.recallNotBooked,
    this.leadsBySource = const <LeadSource, int>{},
    this.bookingsNew = 0,
    this.bookingsExisting = 0,
    this.bookingsCancelled = 0,
    this.arrivalsNew = 0,
    this.arrivalsExisting = 0,
    this.spendMinor,
    this.roasX1000,
    this.debtsMinor,
    this.plannedMinor = 0,
    this.plannedWithoutItem = 0,
    this.waitingNow = 0,
    this.lateNow = 0,
    this.lateShare = const TileValue(),
    this.medianReplyMinutes,
    this.whatsApp,
    this.branchChosen = false,
    this.leadIds = const <String>[],
    this.recallIds = const <String>[],
  });

  final TileValue leads;

  /// The people behind the leads and recall-not-booked tiles (their lists, FR-019); empty when the figure came
  /// from the server.
  final List<String> leadIds;
  final List<String> recallIds;
  final Map<LeadSource, int> leadsBySource;
  final TileValue bookings;
  final int bookingsNew;
  final int bookingsExisting;
  final int bookingsCancelled;
  final TileValue arrivals;
  final int arrivalsNew;
  final int arrivalsExisting;
  final TileValue revenueMinor;
  final TileValue? spendMinor;
  final TileValue? roasX1000;

  /// Pending money now: the Debts report's total (null when it could not be read) and the planned services.
  final int? debtsMinor;
  final int plannedMinor;
  final int plannedWithoutItem;
  final TileValue recallNotBooked;
  final int waitingNow;
  final int lateNow;

  /// The period's share of first replies after the limit, in permille (a dash beyond the PC's 30 days, offline).
  final TileValue lateShare;
  final int? medianReplyMinutes;

  /// Null when the clinic has no WhatsApp connection.
  final WhatsAppHealth? whatsApp;

  /// A branch is chosen: spend, ROAS and the number say "whole clinic" (FR-020).
  final bool branchChosen;

  int? get pendingMinor => debtsMinor == null ? null : debtsMinor! + plannedMinor;

  @override
  List<Object?> get props => <Object?>[
    leads,
    leadsBySource,
    bookings,
    bookingsNew,
    bookingsExisting,
    bookingsCancelled,
    arrivals,
    arrivalsNew,
    arrivalsExisting,
    revenueMinor,
    spendMinor,
    roasX1000,
    debtsMinor,
    plannedMinor,
    plannedWithoutItem,
    recallNotBooked,
    waitingNow,
    lateNow,
    lateShare,
    medianReplyMinutes,
    whatsApp,
    branchChosen,
    leadIds,
    recallIds,
  ];
}
