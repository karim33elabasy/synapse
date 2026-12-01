import 'package:equatable/equatable.dart';

/// One line of an appointment's story (review A item 22).
enum StoryStepKind {
  booked,
  confirmed,
  confirmCall,
  rescheduled,
  arrived,
  called,
  wentIn,
  out,
  notHere,
  left,
  doctorChanged,
  visitRecorded,
  cancelled,
  noShow,

  /// A website request that held a place (specs/024 FR-034a), and how it was answered.
  requested,
  requestConfirmed,
  requestDeclined,
  requestExpired,
}

class StoryStep extends Equatable {
  const StoryStep({
    required this.kind,
    required this.at,
    this.by,
    this.detail,
    this.undone = false,
  });

  final StoryStepKind kind;
  final DateTime at;

  /// Who did it (the member's display name), when known on this PC.
  final String? by;

  /// A reason code or text, when the step has one.
  final String? detail;

  /// A queue step that was undone later (shown struck through).
  final bool undone;

  @override
  List<Object?> get props => <Object?>[kind, at, by, detail, undone];
}

class StoryMoney extends Equatable {
  const StoryMoney({
    required this.receiptNo,
    required this.kind,
    required this.amountMinor,
    required this.at,
  });

  final String receiptNo;

  /// payment, deposit, refund, credit_use.
  final String kind;
  final int amountMinor;
  final DateTime at;

  @override
  List<Object?> get props => <Object?>[receiptNo, kind, amountMinor, at];
}

/// Everything that happened to one appointment, put together from the PC's own tables: the booking, confirmations,
/// reschedules, the queue steps, the visit and its services, and the money taken for it.
class AppointmentStory extends Equatable {
  const AppointmentStory({
    required this.id,
    required this.date,
    required this.status,
    required this.source,
    required this.kind,
    required this.steps,
    this.startsMin,
    this.bookingNo,
    this.doctorName,
    this.serviceName,
    this.items = const <String>[],
    this.currency = 'EGP',
    this.invoicedMinor = 0,
    this.money = const <StoryMoney>[],
    this.waitedMin,
    this.insideMin,
  });

  final String id;
  final String date;
  final String status;
  final String source;
  final String kind;
  final int? startsMin;
  final int? bookingNo;
  final String? doctorName;
  final String? serviceName;
  final List<StoryStep> steps;

  /// The visit's services and diagnoses, by name.
  final List<String> items;
  final String currency;
  final int invoicedMinor;
  final List<StoryMoney> money;

  /// Minutes between arrival and going in, and spent inside (from the queue ticket).
  final int? waitedMin;
  final int? insideMin;

  int get paidMinor => money.fold<int>(0, (int s, StoryMoney m) => s + m.amountMinor);

  @override
  List<Object?> get props => <Object?>[
    id,
    date,
    status,
    source,
    kind,
    startsMin,
    bookingNo,
    doctorName,
    serviceName,
    steps,
    items,
    currency,
    invoicedMinor,
    money,
    waitedMin,
    insideMin,
  ];
}
