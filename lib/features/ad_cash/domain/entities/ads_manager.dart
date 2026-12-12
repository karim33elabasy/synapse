import 'package:equatable/equatable.dart';

/// An ad account the clinic's Meta connection can use (specs/029 US1), with any problem as a short code the screen
/// has words for (`account_disabled`, `account_unpaid`, `account_review`, `account_closed`, `unknown_currency`,
/// `account_in_other_clinic`).
class AvailableAdAccount extends Equatable {
  const AvailableAdAccount({
    required this.metaAccountId,
    required this.name,
    required this.currency,
    required this.timezoneName,
    this.connected = false,
    this.problem,
  });

  final String metaAccountId;
  final String name;
  final String currency;
  final String timezoneName;

  /// Already connected to this clinic.
  final bool connected;
  final String? problem;

  /// Whether the owner may tick it: a closed account, one of another clinic or one in a currency the app cannot
  /// count is shown with its reason and cannot be chosen.
  bool get selectable =>
      problem == null || problem == 'account_unpaid' || problem == 'account_review';

  @override
  List<Object?> get props => <Object?>[
    metaAccountId,
    name,
    currency,
    timezoneName,
    connected,
    problem,
  ];
}

/// What the connection may do besides reading spend.
class AdAccountChoices extends Equatable {
  const AdAccountChoices({
    this.accounts = const <AvailableAdAccount>[],
    this.canManage = false,
    this.canEvents = false,
    this.canLeads = false,
  });

  final List<AvailableAdAccount> accounts;

  /// Pause, resume and budget changes from inside the app.
  final bool canManage;

  /// Sending outcomes (Conversions API).
  final bool canEvents;

  /// Reading instant-form leads.
  final bool canLeads;

  @override
  List<Object?> get props => <Object?>[accounts, canManage, canEvents, canLeads];
}

/// A campaign or ad set as it is at Meta right now.
class AdNode extends Equatable {
  const AdNode({
    required this.level,
    required this.metaId,
    required this.name,
    required this.status,
    required this.effectiveStatus,
    required this.metaAccountId,
    required this.currency,
    this.parentMetaId,
    this.dailyBudgetMinor,
    this.hasLifetimeBudget = false,
  });

  /// `campaign` or `adset`.
  final String level;
  final String metaId;
  final String? parentMetaId;
  final String name;

  /// What the owner set (`ACTIVE` / `PAUSED`).
  final String status;

  /// What is really happening (`ACTIVE`, `PAUSED`, `CAMPAIGN_PAUSED`, `WITH_ISSUES`, `PENDING_REVIEW`…).
  final String effectiveStatus;
  final String metaAccountId;
  final String currency;

  /// Null when the daily budget is not set at this level (set on the other level, or a lifetime budget).
  final int? dailyBudgetMinor;
  final bool hasLifetimeBudget;

  bool get isOn => status == 'ACTIVE';

  /// Running for real: on, and nothing above it is paused or under review.
  bool get isDelivering => effectiveStatus == 'ACTIVE';

  AdNode copyWith({String? status, String? effectiveStatus, int? dailyBudgetMinor}) => AdNode(
    level: level,
    metaId: metaId,
    name: name,
    status: status ?? this.status,
    effectiveStatus: effectiveStatus ?? this.effectiveStatus,
    metaAccountId: metaAccountId,
    currency: currency,
    parentMetaId: parentMetaId,
    dailyBudgetMinor: dailyBudgetMinor ?? this.dailyBudgetMinor,
    hasLifetimeBudget: hasLifetimeBudget,
  );

  @override
  List<Object?> get props => <Object?>[
    level,
    metaId,
    parentMetaId,
    name,
    status,
    effectiveStatus,
    metaAccountId,
    currency,
    dailyBudgetMinor,
    hasLifetimeBudget,
  ];
}

/// The campaigns and ad sets of the clinic's connected accounts.
class AdStructure extends Equatable {
  const AdStructure({this.nodes = const <AdNode>[], this.sample = false, this.canManage = true});

  final List<AdNode> nodes;

  /// A sample clinic: nothing here is at Meta, and a change is only recorded as a sample.
  final bool sample;
  final bool canManage;

  AdNode? find(String level, String metaId) {
    for (final AdNode n in nodes) {
      if (n.level == level && n.metaId == metaId) {
        return n;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[nodes, sample, canManage];
}

/// One change made from inside the app (the owner's log).
class AdActionEntry extends Equatable {
  const AdActionEntry({
    required this.action,
    required this.name,
    required this.state,
    required this.at,
    this.level = 'campaign',
    this.fromValue,
    this.toValue,
    this.memberName,
    this.code,
  });

  /// `pause`, `resume` or `budget`.
  final String action;
  final String level;
  final String name;

  /// `done`, `refused` or `sample`.
  final String state;
  final DateTime at;
  final String? fromValue;
  final String? toValue;
  final String? memberName;
  final String? code;

  @override
  List<Object?> get props => <Object?>[
    action,
    level,
    name,
    state,
    at,
    fromValue,
    toValue,
    memberName,
    code,
  ];
}

/// How fast the clinic answers leads from ad forms (last 30 days).
class AdLeadSpeed extends Equatable {
  const AdLeadSpeed({
    this.leads = 0,
    this.waiting = 0,
    this.answered = 0,
    this.medianMinutes,
    this.oldestWaitingAt,
  });

  final int leads;
  final int waiting;
  final int answered;
  final int? medianMinutes;
  final DateTime? oldestWaitingAt;

  @override
  List<Object?> get props => <Object?>[leads, waiting, answered, medianMinutes, oldestWaitingAt];
}

/// The owner's online view of the connection (no Meta call): whether a Meta sign-in is stored, the recent changes
/// and the speed to lead.
class AdsOverview extends Equatable {
  const AdsOverview({
    this.hasToken = false,
    this.mode = 'off',
    this.canManage = false,
    this.hasPage = false,
    this.actions = const <AdActionEntry>[],
    this.actionsLeft = 0,
    this.leadSpeed = const AdLeadSpeed(),
  });

  final bool hasToken;
  final String mode;
  final bool canManage;

  /// A Facebook Page is known, so instant-form leads can be read.
  final bool hasPage;
  final List<AdActionEntry> actions;
  final int actionsLeft;
  final AdLeadSpeed leadSpeed;

  @override
  List<Object?> get props => <Object?>[
    hasToken,
    mode,
    canManage,
    hasPage,
    actions,
    actionsLeft,
    leadSpeed,
  ];
}

/// The answer of a change: done at Meta, or only recorded because the clinic is a sample.
class AdChangeResult extends Equatable {
  const AdChangeResult({this.sample = false});

  final bool sample;

  @override
  List<Object?> get props => <Object?>[sample];
}
