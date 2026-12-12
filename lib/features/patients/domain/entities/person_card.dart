import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// Where a person came from (an ad / post / page touch, or the record's own source).
class PersonSource extends Equatable {
  const PersonSource({this.channel, this.headline, this.url, this.kind, this.at});

  /// `whatsapp`, `messenger`, `instagram`, `form`, `call`, `walk_in` …
  final String? channel;

  /// The ad / post headline or the campaign.
  final String? headline;
  final String? url;

  /// `ad`, `post`, `page`, `direct`.
  final String? kind;
  final DateTime? at;

  bool get isEmpty => (channel ?? '').isEmpty && (headline ?? '').isEmpty && (url ?? '').isEmpty;

  @override
  List<Object?> get props => <Object?>[channel, headline, url, kind, at];
}

/// The next booking of a person, today or later.
class PersonNextBooking extends Equatable {
  const PersonNextBooking({
    required this.id,
    required this.date,
    this.starts,
    this.confirmed = false,
    this.isRequest = false,
  });

  final String id;

  /// Clinic date (midnight UTC of that day).
  final DateTime date;

  /// `HH:MM`, or null for a booking by number.
  final String? starts;

  /// The person said yes on the reminder call / message.
  final bool confirmed;

  /// A website request that waits for reception (not a booking yet).
  final bool isRequest;

  @override
  List<Object?> get props => <Object?>[id, date, starts, confirmed, isRequest];
}

/// Everything the 360° card shows about one person, read from this PC (specs/031 section 7).
class PersonCardData extends Equatable {
  const PersonCardData({
    required this.id,
    required this.code,
    required this.name,
    required this.phone,
    this.stage,
    this.stageReason,
    this.temperature,
    this.doNotMessage = false,
    this.ownerName,
    this.firstSource = const PersonSource(),
    this.lastSource = const PersonSource(),
    this.since,
    this.lastVisit,
    this.nextBooking,
    this.noShows = 0,
    this.openRequest = false,
    this.openCalls = 0,
    this.planAwaiting,
    this.planStepsLeft = 0,
    this.owedMinor = 0,
    this.tags = const <String>[],
    this.whatsappConsent,
    this.conversationId,
    this.lastNote,
    this.currency = 'EGP',
    this.instalmentOverdueMinor = 0,
    this.instalmentNextMinor,
    this.instalmentNextOn,
  });

  /// What the instalment plan asks for now: the overdue amount, else the next instalment (the same figure as
  /// Reports > Instalments due, QA2 F48). Not an invoice debt: it is shown beside the balance, never inside it.
  int get planDueMinor =>
      instalmentOverdueMinor > 0 ? instalmentOverdueMinor : (instalmentNextMinor ?? 0);

  /// The same card with the person's instalments (specs/032 `InstalmentDigest`; money roles only).
  PersonCardData withInstalments({required int overdueMinor, int? nextMinor, DateTime? nextOn}) =>
      PersonCardData(
        id: id,
        code: code,
        name: name,
        phone: phone,
        stage: stage,
        stageReason: stageReason,
        temperature: temperature,
        doNotMessage: doNotMessage,
        ownerName: ownerName,
        firstSource: firstSource,
        lastSource: lastSource,
        since: since,
        lastVisit: lastVisit,
        nextBooking: nextBooking,
        noShows: noShows,
        openRequest: openRequest,
        openCalls: openCalls,
        planAwaiting: planAwaiting,
        planStepsLeft: planStepsLeft,
        owedMinor: owedMinor,
        tags: tags,
        whatsappConsent: whatsappConsent,
        conversationId: conversationId,
        lastNote: lastNote,
        currency: currency,
        instalmentOverdueMinor: overdueMinor,
        instalmentNextMinor: nextMinor,
        instalmentNextOn: nextOn,
      );

  final String id;
  final String code;
  final String name;
  final String phone;
  final PersonStage? stage;
  final String? stageReason;
  final String? temperature;
  final bool doNotMessage;

  /// The staff member who looks after them (`contacts.owner_member_id`).
  final String? ownerName;
  final PersonSource firstSource;
  final PersonSource lastSource;

  /// When the record was made (the first contact).
  final DateTime? since;
  final DateTime? lastVisit;
  final PersonNextBooking? nextBooking;
  final int noShows;

  /// A website request is waiting for reception.
  final bool openRequest;

  /// Open call tasks about them.
  final int openCalls;

  /// The title of a plan proposed and not answered yet.
  final String? planAwaiting;

  /// Steps left on accepted plans.
  final int planStepsLeft;

  /// What they owe (positive) or hold in credit (negative); only shown to roles that see money.
  final int owedMinor;
  final List<String> tags;

  /// `agreed` / `refused` / null (not asked).
  final String? whatsappConsent;

  /// Their latest conversation (on PCs that hold the inbox).
  final String? conversationId;
  final String? lastNote;

  /// The clinic's currency (for [owedMinor]).
  final String currency;

  /// Instalments past their day and not paid; the next one and its day (specs/032).
  final int instalmentOverdueMinor;
  final int? instalmentNextMinor;
  final DateTime? instalmentNextOn;

  @override
  List<Object?> get props => <Object?>[
    id,
    code,
    name,
    phone,
    stage,
    stageReason,
    temperature,
    doNotMessage,
    ownerName,
    firstSource,
    lastSource,
    since,
    lastVisit,
    nextBooking,
    noShows,
    openRequest,
    openCalls,
    planAwaiting,
    planStepsLeft,
    owedMinor,
    tags,
    whatsappConsent,
    conversationId,
    lastNote,
    currency,
    instalmentOverdueMinor,
    instalmentNextMinor,
    instalmentNextOn,
  ];
}

/// The one thing to do next about a person, in order of what loses the clinic most when left.
enum PersonNextAction {
  /// A website request waits: call and confirm or decline it.
  confirmRequest,

  /// Booked within two days and not confirmed yet.
  confirmBooking,

  /// Someone asked us to call (an open call task).
  callBack,

  /// A lead nobody has talked to, or one who talked and never booked.
  callLead,

  /// A treatment plan was proposed and the person has not answered.
  answerPlan,

  /// Accepted plan, steps left, nothing booked.
  bookNextStep,

  /// An instalment is overdue or falls due within [instalmentSoonDays] (money roles only).
  instalmentDue,

  /// They owe money (only for roles that see money).
  collect,

  /// A patient whose last visit is older than the recall period, nothing booked.
  recall,
  none;

  /// Recall after this many months without a visit (the follow-up board uses the same).
  static const int recallMonths = 6;

  /// An instalment this close is the next step.
  static const int instalmentSoonDays = 3;

  static PersonNextAction of(
    PersonCardData p, {
    required DateTime today,
    bool canSeeMoney = false,
  }) {
    final PersonStage? stage = p.stage;
    if (stage == PersonStage.archived) {
      return none;
    }
    final PersonNextBooking? next = p.nextBooking;
    if (p.openRequest || (next != null && next.isRequest)) {
      return confirmRequest;
    }
    if (next != null && !next.confirmed && next.date.difference(_day(today)).inDays <= 2) {
      return confirmBooking;
    }
    if (p.openCalls > 0) {
      return callBack;
    }
    final bool lost = stage == PersonStage.lost;
    if (next == null && !lost && (stage == PersonStage.newLead || stage == PersonStage.contacted)) {
      return callLead;
    }
    if (p.planAwaiting != null && !lost) {
      return answerPlan;
    }
    if (p.planStepsLeft > 0 && next == null) {
      return bookNextStep;
    }
    final DateTime? inst = p.instalmentNextOn;
    if (canSeeMoney &&
        (p.instalmentOverdueMinor > 0 ||
            (inst != null && _day(inst).difference(_day(today)).inDays <= instalmentSoonDays))) {
      return instalmentDue;
    }
    if (canSeeMoney && p.owedMinor > 0) {
      return collect;
    }
    final DateTime? last = p.lastVisit;
    if (next == null &&
        !lost &&
        last != null &&
        _day(last).isBefore(DateTime.utc(today.year, today.month - recallMonths, today.day))) {
      return recall;
    }
    return none;
  }

  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
}
