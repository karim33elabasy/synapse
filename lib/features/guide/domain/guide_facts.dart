import 'package:equatable/equatable.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// This PC's cash day, as far as the guided steps need it.
class GuideCashFacts extends Equatable {
  const GuideCashFacts({
    this.known = false,
    this.open = false,
    this.dayId,
    this.openedBy,
    this.openedByName = '',
    this.openedAt,
  });

  /// The cash day was read (a PC with no drawer has nothing to say about the day).
  final bool known;
  final bool open;
  final String? dayId;
  final String? openedBy;
  final String openedByName;
  final DateTime? openedAt;

  @override
  List<Object?> get props => <Object?>[known, open, dayId, openedBy, openedByName, openedAt];
}

/// A doctor whose period started a while ago with nobody called and the doctor not in (research P8).
class GuideLateDoctor extends Equatable {
  const GuideLateDoctor({
    required this.id,
    required this.name,
    required this.lateMinutes,
    required this.since,
  });

  final String id;
  final String name;
  final int lateMinutes;
  final DateTime since;

  @override
  List<Object?> get props => <Object?>[id, name, lateMinutes, since];
}

/// The practice run's counts at its start and now (specs/012 US9).
class GuidePracticeFacts extends Equatable {
  const GuidePracticeFacts({required this.start, required this.now, this.ended = false});

  final PracticeCounts start;
  final PracticeCounts now;
  final bool ended;

  @override
  List<Object?> get props => <Object?>[start, now, ended];
}

/// A step ticked by hand or skipped (a synced `guide_marks` row).
class GuideMark extends Equatable {
  const GuideMark({
    required this.id,
    required this.flow,
    required this.step,
    required this.subjectId,
    required this.skipped,
  });

  final String id;
  final String flow;
  final String step;
  final String subjectId;
  final bool skipped;

  /// The key the engine looks marks up by.
  static String keyOf(String flow, String step, String subjectId) => '$flow|$step|$subjectId';

  String get key => keyOf(flow, step, subjectId);

  @override
  List<Object?> get props => <Object?>[id, flow, step, subjectId, skipped];
}

/// Who is looking: their permissions, and the permissions held by others on duty today.
class GuideAccess extends Equatable {
  const GuideAccess({
    this.memberId,
    this.permissions = const <String>{},
    this.othersOnDuty = const <String>{},
    this.all = false,
  });

  final String? memberId;
  final Set<String> permissions;

  /// Permissions held by another active member of this branch who signed in today (research R4).
  final Set<String> othersOnDuty;

  /// The owner (every permission).
  final bool all;

  bool can(String? permission) => permission == null || all || permissions.contains(permission);

  @override
  List<Object?> get props => <Object?>[memberId, permissions, othersOnDuty, all];
}

/// Everything the engine reads, joined from the desk's live data (specs/013 research R2). Pure data:
/// the engine never queries.
class GuideFacts extends Equatable {
  const GuideFacts({
    required this.now,
    required this.money,
    this.branchId,
    this.today = const TodayData(),
    this.attention = const <DoNowItem>[],
    this.urgentTickets = const <String>{},
    this.walkInTickets = const <String>{},
    this.needsCompletion = const <String>{},
    this.feeOnArrival = true,
    this.workModes = const <String, String>{},
    this.followUps = const <String, bool>{},
    this.cash = const GuideCashFacts(),
    this.lastContactAt,
    this.licenceDaysLeft,
    this.openSyncIssues = 0,
    this.lateDoctors = const <GuideLateDoctor>[],
    this.practice,
    this.dueExpenses = const <({String id, String name, int amountMinor})>[],
    this.doctorsDue = 0,
    this.doctorPayUsed = false,
    this.doctorsWithoutPlan = const <({String id, String name})>[],
    this.settings = const GuideSettings(),
    this.marks = const <String, GuideMark>{},
    this.access = const GuideAccess(),
  });

  final DateTime now;
  final String Function(int minor) money;
  final String? branchId;
  final TodayData today;

  /// The desk's attention items (Do now, duties and money tasks), already ranked.
  final List<DoNowItem> attention;
  final Set<String> urgentTickets;
  final Set<String> walkInTickets;

  /// Contacts saved with "name and phone only" that must be completed on arrival.
  final Set<String> needsCompletion;

  /// The clinic takes the visit fee on arrival (money settings, slice 005).
  final bool feeOnArrival;

  /// Doctor id → work mode (`reception_all` or `doctor_records`), resolved per doctor.
  final Map<String, String> workModes;

  /// Doctor id → the doctor's follow-up rule gives a follow-up visit.
  final Map<String, bool> followUps;
  final GuideCashFacts cash;
  final DateTime? lastContactAt;
  final int? licenceDaysLeft;
  final int openSyncIssues;
  final List<GuideLateDoctor> lateDoctors;
  final GuidePracticeFacts? practice;

  /// Monthly expense bills due now and not recorded this month (specs/014 US4): template id, its
  /// name (item and payee) and the usual amount.
  final List<({String id, String name, int amountMinor})> dueExpenses;

  /// How many doctors have money due now (specs/015 US3, `day_end.pay_doctors`).
  final int doctorsDue;

  /// Some doctor has a pay plan or pay rows: the clinic pays doctors through the app.
  final bool doctorPayUsed;

  /// Active doctors with no pay arrangement (specs/015 T023), by name.
  final List<({String id, String name})> doctorsWithoutPlan;
  final GuideSettings settings;
  final Map<String, GuideMark> marks;
  final GuideAccess access;

  @override
  List<Object?> get props => <Object?>[
    now,
    branchId,
    today,
    attention,
    urgentTickets,
    walkInTickets,
    needsCompletion,
    feeOnArrival,
    workModes,
    followUps,
    cash,
    lastContactAt,
    licenceDaysLeft,
    openSyncIssues,
    lateDoctors,
    practice,
    dueExpenses,
    doctorsDue,
    doctorPayUsed,
    doctorsWithoutPlan,
    settings,
    marks,
    access,
  ];
}
