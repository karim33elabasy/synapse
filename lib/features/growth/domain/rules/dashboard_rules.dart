import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';

/// A lead of a period (research R11): a live person whose first touch falls in the period and who was not known
/// before it (the SQL keeps only those), or a message-channel lead with no touch at all ([LeadSource.unknown]).
class LeadFact extends Equatable {
  const LeadFact({
    required this.contactId,
    required this.at,
    required this.source,
    this.adId,
    this.campaignId,
    this.phone,
  });

  final String contactId;

  /// The first touch (or, for an unknown lead, the moment the person was made), UTC.
  final DateTime at;
  final LeadSource source;
  final String? adId;
  final String? campaignId;
  final String? phone;

  /// R2: an ad id with source type `ad` or none is from an ad; a boosted post is not; no ad id is a direct message.
  static LeadSource sourceOf({String? adId, String? sourceType}) =>
      adId == null ? LeadSource.direct : (sourceType == 'post' ? LeadSource.post : LeadSource.ad);

  @override
  List<Object?> get props => <Object?>[contactId, at, source, adId, campaignId, phone];
}

/// An appointment made in the period.
class BookingFact extends Equatable {
  const BookingFact({
    required this.contactId,
    required this.status,
    required this.existing,
    this.phone,
  });

  final String contactId;
  final String status;

  /// The person had a visit or an arrived ticket before the booking.
  final bool existing;
  final String? phone;

  @override
  List<Object?> get props => <Object?>[contactId, status, existing, phone];
}

/// A person's first arrival of the period.
class ArrivalFact extends Equatable {
  const ArrivalFact({required this.contactId, required this.existing, this.phone});

  final String contactId;
  final bool existing;
  final String? phone;

  @override
  List<Object?> get props => <Object?>[contactId, existing, phone];
}

/// A bring-back or next-treatment run and the first booking its person made at or after entering it.
class RecallRunFact extends Equatable {
  const RecallRunFact({
    required this.contactId,
    required this.enteredAt,
    required this.status,
    required this.reportGroup,
    this.endedAt,
    this.reached = true,
    this.isTest = false,
    this.firstBookingAt,
    this.phone,
  });

  final String contactId;
  final DateTime enteredAt;
  final DateTime? endedAt;
  final String status;
  final String reportGroup;
  final bool reached;
  final bool isTest;
  final DateTime? firstBookingAt;
  final String? phone;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    enteredAt,
    endedAt,
    status,
    reportGroup,
    reached,
    isTest,
    firstBookingAt,
    phone,
  ];
}

/// A conversation's first inbound message of the period and the first reply after it.
class ReplyFact extends Equatable {
  const ReplyFact({required this.askedAt, required this.limitMinutes, this.repliedAt});

  final DateTime askedAt;
  final DateTime? repliedAt;
  final int limitMinutes;

  @override
  List<Object?> get props => <Object?>[askedAt, repliedAt, limitMinutes];
}

/// The dashboard's definitions over facts read from the PC's rows (research R11), the same as the server's
/// `_growth_period_figures`. Test numbers are left out of every count (R10); revenue and debts come from the
/// Reports domain, spend and ROAS from 018's.
abstract final class DashboardRules {
  static String _digits(String? s) => (s ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  static bool isTest(String? phone, Set<String> testDigits) {
    final String d = _digits(phone);
    return d.isNotEmpty && testDigits.contains(d);
  }

  /// The leads of the period by source.
  static Map<LeadSource, int> leads(Iterable<LeadFact> facts, Set<String> testDigits) {
    final Map<LeadSource, int> out = <LeadSource, int>{
      for (final LeadSource s in LeadSource.values) s: 0,
    };
    for (final LeadFact f in facts) {
      if (!isTest(f.phone, testDigits)) {
        out[f.source] = out[f.source]! + 1;
      }
    }
    return out;
  }

  /// People with an eligible run (bring back or next treatment, reached, not a test) entered by the period's end,
  /// not ended before it began, not ended with its goal inside it, and no booking from the entry until the period's
  /// end (or [now], if earlier).
  static int recallNotBooked(
    Iterable<RecallRunFact> runs,
    Set<String> testDigits, {
    required DateTime fromUtc,
    required DateTime toUtc,
    required DateTime now,
  }) => recallPeople(runs, testDigits, fromUtc: fromUtc, toUtc: toUtc, now: now).length;

  /// The people behind [recallNotBooked] (the tile's list).
  static Set<String> recallPeople(
    Iterable<RecallRunFact> runs,
    Set<String> testDigits, {
    required DateTime fromUtc,
    required DateTime toUtc,
    required DateTime now,
  }) {
    final DateTime until = now.isBefore(toUtc) ? now : toUtc;
    final Set<String> people = <String>{};
    for (final RecallRunFact r in runs) {
      if (r.isTest ||
          !r.reached ||
          isTest(r.phone, testDigits) ||
          (r.reportGroup != 'bring_back' && r.reportGroup != 'next_treatment') ||
          r.status == 'merged' ||
          !r.enteredAt.isBefore(toUtc)) {
        continue;
      }
      final DateTime? end = r.endedAt;
      if (end != null && end.isBefore(fromUtc)) {
        continue;
      }
      if (r.status == 'goal' && end != null && end.isBefore(toUtc)) {
        continue;
      }
      final DateTime? booked = r.firstBookingAt;
      if (booked != null && booked.isBefore(until)) {
        continue;
      }
      people.add(r.contactId);
    }
    return people;
  }

  /// The share of first replies after the limit (or still unanswered past it at [now]), in permille, and the median
  /// first reply in whole minutes (the lower middle value, as the server's percentile_disc).
  static (int?, int?) replies(Iterable<ReplyFact> facts, DateTime now) {
    int n = 0;
    int late = 0;
    final List<int> minutes = <int>[];
    for (final ReplyFact f in facts) {
      n++;
      final DateTime limit = f.askedAt.add(Duration(minutes: f.limitMinutes));
      if ((f.repliedAt ?? now).isAfter(limit)) {
        late++;
      }
      if (f.repliedAt != null) {
        minutes.add(f.repliedAt!.difference(f.askedAt).inSeconds ~/ 60);
      }
    }
    return (n == 0 ? null : late * 1000 ~/ n, median(minutes));
  }

  /// The lower median (percentile_disc 0.5) of [values]; null when empty.
  static int? median(List<int> values) {
    if (values.isEmpty) {
      return null;
    }
    final List<int> v = List<int>.of(values)..sort();
    return v[((v.length + 1) ~/ 2) - 1];
  }

  /// One period's figures.
  static PeriodFigures figures({
    required Iterable<LeadFact> leads,
    required Iterable<BookingFact> bookings,
    required Iterable<ArrivalFact> arrivals,
    required Set<String> testDigits,
    Set<String>? recall,
    (int?, int?)? replies,
  }) {
    final List<BookingFact> b = <BookingFact>[
      for (final BookingFact x in bookings)
        if (!isTest(x.phone, testDigits)) x,
    ];
    final List<ArrivalFact> a = <ArrivalFact>[
      for (final ArrivalFact x in arrivals)
        if (!isTest(x.phone, testDigits)) x,
    ];
    return PeriodFigures(
      leadsBySource: DashboardRules.leads(leads, testDigits),
      bookings: b.length,
      bookingsNew: b.where((BookingFact x) => !x.existing).length,
      bookingsCancelled: b.where((BookingFact x) => x.status == 'cancelled').length,
      arrivals: a.length,
      arrivalsNew: a.where((ArrivalFact x) => !x.existing).length,
      recallNotBooked: recall?.length,
      recallIds: recall == null ? const <String>[] : (recall.toList()..sort()),
      leadIds: <String>[
        for (final LeadFact l in leads)
          if (!isTest(l.phone, testDigits)) l.contactId,
      ],
      lateSharePermille: replies?.$1,
      medianReplyMinutes: replies?.$2,
      repliesKnown: replies != null,
    );
  }
}
