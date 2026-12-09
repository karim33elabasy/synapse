import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';

/// How the patient list is ordered.
enum PatientSort {
  /// Most recently changed first (the plain list), or best match first while searching.
  recent('recent'),
  name('name'),
  newest('newest'),
  lastVisit('last_visit'),
  balance('balance'),

  /// Hot, warm, cold, not yet, not interested, cannot be reached (specs/016 "Hottest first").
  hottest('hottest');

  const PatientSort(this.value);

  final String value;

  static PatientSort fromValue(Object? v) =>
      PatientSort.values.firstWhere((PatientSort s) => s.value == v, orElse: () => recent);
}

/// The upcoming-booking part of a filter.
enum BookingFilter {
  hasUpcoming('has_upcoming'),
  noUpcoming('no_upcoming');

  const BookingFilter(this.value);

  final String value;

  static BookingFilter? fromValue(Object? v) {
    for (final BookingFilter b in BookingFilter.values) {
      if (b.value == v) {
        return b;
      }
    }
    return null;
  }
}

/// The treatment plan part of a filter (specs/031).
enum PlanFilter {
  /// A plan proposed and not answered yet ("examined, not started").
  proposed('proposed'),

  /// An accepted plan with steps still to do.
  unfinished('unfinished');

  const PlanFilter(this.value);

  final String value;

  static PlanFilter? fromValue(Object? v) {
    for (final PlanFilter p in PlanFilter.values) {
      if (p.value == v) {
        return p;
      }
    }
    return null;
  }
}

/// The money part of a filter.
enum MoneyFilter {
  /// Balance above zero (or above [PatientFilter.owesMoreThanMinor] when set).
  owes('owes'),

  /// Paid ahead: the balance is below zero.
  credit('credit');

  const MoneyFilter(this.value);

  final String value;

  static MoneyFilter? fromValue(Object? v) {
    for (final MoneyFilter m in MoneyFilter.values) {
      if (m.value == v) {
        return m;
      }
    }
    return null;
  }
}

/// The plain filters of the patient list. Every part is optional; an empty filter keeps
/// the plain list. Dates are business dates (day only, the clinic's calendar).
class PatientFilter extends Equatable {
  const PatientFilter({
    this.gender,
    this.ageFrom,
    this.ageTo,
    this.includeEstimatedAge = true,
    this.area,
    this.source,
    this.firstBranchId,
    this.tags = TagFilter.empty,
    this.alertKinds = const <AlertKind>{},
    this.payerId,
    this.incompleteOnly = false,
    this.lastVisitFrom,
    this.lastVisitTo,
    this.notSeenMonths,
    this.doctorId,
    this.departmentId,
    this.diagnosisId,
    this.minVisits,
    this.registeredFrom,
    this.registeredTo,
    this.booking,
    this.minNoShows,
    this.money,
    this.owesMoreThanMinor,
    this.leadsOnly = false,
    this.stages = const <PersonStage>{},
    this.plan,
  });

  /// The built-in "Leads" view (specs/016 T033): people who wrote and are not patients yet.
  static const PatientFilter leads = PatientFilter(leadsOnly: true);

  static const PatientFilter none = PatientFilter();

  /// [payerId] value meaning "has any payer".
  static const String anyPayer = '*';

  /// [payerId] value meaning "pays for themselves" (no payer).
  static const String noPayer = '-';

  /// `male` or `female`.
  final String? gender;
  final int? ageFrom;
  final int? ageTo;

  /// When false, ages entered as "about N years" are left out of the age range.
  final bool includeEstimatedAge;
  final String? area;

  /// The "heard from" key (`walk_in`, `referral`, ...).
  final String? source;
  final String? firstBranchId;

  /// Has all / any / none of these tags (stored or computed, specs/016 US3).
  final TagFilter tags;

  /// Has any of these alert kinds.
  final Set<AlertKind> alertKinds;

  /// A payer id, [anyPayer] or [noPayer].
  final String? payerId;
  final bool incompleteOnly;
  final DateTime? lastVisitFrom;
  final DateTime? lastVisitTo;

  /// Came at least once, but not in the last N months.
  final int? notSeenMonths;
  final String? doctorId;
  final String? departmentId;
  final String? diagnosisId;
  final int? minVisits;
  final DateTime? registeredFrom;
  final DateTime? registeredTo;
  final BookingFilter? booking;
  final int? minNoShows;
  final MoneyFilter? money;

  /// With [MoneyFilter.owes]: owes more than this amount (minor units).
  final int? owesMoreThanMinor;

  /// Only leads (`lifecycle = 'lead'`).
  final bool leadsOnly;

  /// At any of these lifecycle stages (specs/031).
  final Set<PersonStage> stages;

  /// Has a treatment plan in this state.
  final PlanFilter? plan;

  /// True when nothing is chosen.
  bool get isEmpty => activeCount == 0;

  /// How many separate filters are on (an age range counts once).
  int get activeCount => <bool>[
    gender != null,
    ageFrom != null || ageTo != null,
    area != null,
    source != null,
    firstBranchId != null,
    tags.all.isNotEmpty,
    tags.any.isNotEmpty,
    tags.none.isNotEmpty,
    alertKinds.isNotEmpty,
    payerId != null,
    incompleteOnly,
    lastVisitFrom != null || lastVisitTo != null,
    notSeenMonths != null,
    doctorId != null,
    departmentId != null,
    diagnosisId != null,
    minVisits != null,
    registeredFrom != null || registeredTo != null,
    booking != null,
    minNoShows != null,
    money != null,
    leadsOnly,
    stages.isNotEmpty,
    plan != null,
  ].where((bool b) => b).length;

  /// Needs the visit summary (last visit date, count).
  bool get usesVisitStats =>
      lastVisitFrom != null || lastVisitTo != null || notSeenMonths != null || minVisits != null;

  bool get usesBalance => money != null;

  PatientFilter copyWith({
    String? Function()? gender,
    int? Function()? ageFrom,
    int? Function()? ageTo,
    bool? includeEstimatedAge,
    String? Function()? area,
    String? Function()? source,
    String? Function()? firstBranchId,
    TagFilter? tags,
    Set<AlertKind>? alertKinds,
    String? Function()? payerId,
    bool? incompleteOnly,
    DateTime? Function()? lastVisitFrom,
    DateTime? Function()? lastVisitTo,
    int? Function()? notSeenMonths,
    String? Function()? doctorId,
    String? Function()? departmentId,
    String? Function()? diagnosisId,
    int? Function()? minVisits,
    DateTime? Function()? registeredFrom,
    DateTime? Function()? registeredTo,
    BookingFilter? Function()? booking,
    int? Function()? minNoShows,
    MoneyFilter? Function()? money,
    int? Function()? owesMoreThanMinor,
    bool? leadsOnly,
    Set<PersonStage>? stages,
    PlanFilter? Function()? plan,
  }) {
    return PatientFilter(
      gender: gender == null ? this.gender : gender(),
      ageFrom: ageFrom == null ? this.ageFrom : ageFrom(),
      ageTo: ageTo == null ? this.ageTo : ageTo(),
      includeEstimatedAge: includeEstimatedAge ?? this.includeEstimatedAge,
      area: area == null ? this.area : area(),
      source: source == null ? this.source : source(),
      firstBranchId: firstBranchId == null ? this.firstBranchId : firstBranchId(),
      tags: tags ?? this.tags,
      alertKinds: alertKinds ?? this.alertKinds,
      payerId: payerId == null ? this.payerId : payerId(),
      incompleteOnly: incompleteOnly ?? this.incompleteOnly,
      lastVisitFrom: lastVisitFrom == null ? this.lastVisitFrom : lastVisitFrom(),
      lastVisitTo: lastVisitTo == null ? this.lastVisitTo : lastVisitTo(),
      notSeenMonths: notSeenMonths == null ? this.notSeenMonths : notSeenMonths(),
      doctorId: doctorId == null ? this.doctorId : doctorId(),
      departmentId: departmentId == null ? this.departmentId : departmentId(),
      diagnosisId: diagnosisId == null ? this.diagnosisId : diagnosisId(),
      minVisits: minVisits == null ? this.minVisits : minVisits(),
      registeredFrom: registeredFrom == null ? this.registeredFrom : registeredFrom(),
      registeredTo: registeredTo == null ? this.registeredTo : registeredTo(),
      booking: booking == null ? this.booking : booking(),
      minNoShows: minNoShows == null ? this.minNoShows : minNoShows(),
      money: money == null ? this.money : money(),
      owesMoreThanMinor: owesMoreThanMinor == null ? this.owesMoreThanMinor : owesMoreThanMinor(),
      leadsOnly: leadsOnly ?? this.leadsOnly,
      stages: stages ?? this.stages,
      plan: plan == null ? this.plan : plan(),
    );
  }

  static String? _date(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDate(Object? v) {
    final DateTime? d = DateTime.tryParse(v as String? ?? '');
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  static int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : null);

  static String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

  /// For saved views. Only the parts that are on.
  Map<String, Object?> toJson() => <String, Object?>{
    'gender': ?gender,
    'age_from': ?ageFrom,
    'age_to': ?ageTo,
    if (!includeEstimatedAge) 'estimated': false,
    'area': ?area,
    'source': ?source,
    'first_branch': ?firstBranchId,
    if (!tags.isEmpty) 'tags': tags.toJson(),
    if (alertKinds.isNotEmpty) 'alerts': alertKinds.map((AlertKind k) => k.value).toList(),
    'payer': ?payerId,
    if (incompleteOnly) 'incomplete': true,
    'last_visit_from': ?_date(lastVisitFrom),
    'last_visit_to': ?_date(lastVisitTo),
    'not_seen_months': ?notSeenMonths,
    'doctor': ?doctorId,
    'department': ?departmentId,
    'diagnosis': ?diagnosisId,
    'min_visits': ?minVisits,
    'registered_from': ?_date(registeredFrom),
    'registered_to': ?_date(registeredTo),
    'booking': ?booking?.value,
    'min_no_shows': ?minNoShows,
    'money': ?money?.value,
    'owes_more_than': ?owesMoreThanMinor,
    if (leadsOnly) 'leads': true,
    if (stages.isNotEmpty) 'stages': stages.map((PersonStage s) => s.value).toList(),
    'plan': ?plan?.value,
  };

  /// Reads what [toJson] wrote; unknown or broken parts are left off.
  static PatientFilter fromJson(Map<String, Object?> j) {
    return PatientFilter(
      gender: _str(j['gender']),
      ageFrom: _int(j['age_from']),
      ageTo: _int(j['age_to']),
      includeEstimatedAge: j['estimated'] != false,
      area: _str(j['area']),
      source: _str(j['source']),
      firstBranchId: _str(j['first_branch']),
      // Views saved before tags kept "has any of these flags"; flags became tags with their ids.
      tags: j['tags'] != null
          ? TagFilter.fromJson(j['tags'])
          : TagFilter(
              any: <String>{if (j['flags'] case final List<Object?> l) ...l.whereType<String>()},
            ),
      alertKinds: <AlertKind>{
        if (j['alerts'] case final List<Object?> l)
          for (final Object? v in l)
            if (AlertKind.fromValue(v as String?) case final AlertKind k) k,
      },
      payerId: _str(j['payer']),
      incompleteOnly: j['incomplete'] == true,
      lastVisitFrom: _parseDate(j['last_visit_from']),
      lastVisitTo: _parseDate(j['last_visit_to']),
      notSeenMonths: _int(j['not_seen_months']),
      doctorId: _str(j['doctor']),
      departmentId: _str(j['department']),
      diagnosisId: _str(j['diagnosis']),
      minVisits: _int(j['min_visits']),
      registeredFrom: _parseDate(j['registered_from']),
      registeredTo: _parseDate(j['registered_to']),
      booking: BookingFilter.fromValue(j['booking']),
      minNoShows: _int(j['min_no_shows']),
      money: MoneyFilter.fromValue(j['money']),
      owesMoreThanMinor: _int(j['owes_more_than']),
      leadsOnly: j['leads'] == true,
      stages: <PersonStage>{
        if (j['stages'] case final List<Object?> l)
          for (final Object? v in l)
            if (PersonStage.fromValue(v) case final PersonStage s) s,
      },
      plan: PlanFilter.fromValue(j['plan']),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    gender,
    ageFrom,
    ageTo,
    includeEstimatedAge,
    area,
    source,
    firstBranchId,
    tags,
    (alertKinds.map((AlertKind k) => k.value).toList()..sort()).join(','),
    payerId,
    incompleteOnly,
    lastVisitFrom,
    lastVisitTo,
    notSeenMonths,
    doctorId,
    departmentId,
    diagnosisId,
    minVisits,
    registeredFrom,
    registeredTo,
    booking,
    minNoShows,
    money,
    owesMoreThanMinor,
    leadsOnly,
    (stages.map((PersonStage s) => s.value).toList()..sort()).join(','),
    plan,
  ];
}

/// A named filter (and order) kept on this PC: "Didn't come back in 6 months".
class SavedPatientView extends Equatable {
  const SavedPatientView({
    required this.id,
    required this.name,
    required this.filter,
    this.sort = PatientSort.recent,
  });

  final String id;
  final String name;
  final PatientFilter filter;
  final PatientSort sort;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'sort': sort.value,
    'filter': filter.toJson(),
  };

  static SavedPatientView? fromJson(Object? j) {
    if (j is! Map<String, Object?>) {
      return null;
    }
    final Object? id = j['id'];
    final Object? name = j['name'];
    if (id is! String || name is! String || name.trim().isEmpty) {
      return null;
    }
    final Object? f = j['filter'];
    return SavedPatientView(
      id: id,
      name: name,
      sort: PatientSort.fromValue(j['sort']),
      filter: f is Map<String, Object?> ? PatientFilter.fromJson(f) : PatientFilter.none,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, filter, sort];
}

/// One choice of a filter list (a doctor, a payer, a branch...).
class FilterOption extends Equatable {
  const FilterOption({
    required this.id,
    required this.name,
    this.nameI18n = const <String, String>{},
    this.colorIndex,
  });

  final String id;
  final String name;
  final Map<String, String> nameI18n;

  /// The tag colour, when it has one.
  final int? colorIndex;

  String nameFor(String languageCode) {
    final String? t = nameI18n[languageCode];
    return t == null || t.trim().isEmpty ? name : t;
  }

  @override
  List<Object?> get props => <Object?>[id, name, nameI18n, colorIndex];
}

/// What the filter sheet offers, read from this PC's data.
class PatientFilterOptions extends Equatable {
  const PatientFilterOptions({
    this.areas = const <String>[],
    this.sources = const <String>[],
    this.branches = const <FilterOption>[],
    this.tags = const <TagEntity>[],
    this.payers = const <FilterOption>[],
    this.doctors = const <FilterOption>[],
    this.departments = const <FilterOption>[],
    this.diagnoses = const <FilterOption>[],
    this.currency = 'EGP',
  });

  final List<String> areas;
  final List<String> sources;
  final List<FilterOption> branches;

  /// The clinic's tags (archived ones too: people keep them) and the computed tags.
  final List<TagEntity> tags;
  final List<FilterOption> payers;
  final List<FilterOption> doctors;
  final List<FilterOption> departments;
  final List<FilterOption> diagnoses;

  /// The clinic currency code, for the "owes more than" amount.
  final String currency;

  @override
  List<Object?> get props => <Object?>[
    areas,
    sources,
    branches,
    tags,
    payers,
    doctors,
    departments,
    diagnoses,
    currency,
  ];
}

/// One page of the filtered list, the number of all matches, and per-row extras.
class FilteredPatients extends Equatable {
  const FilteredPatients({
    required this.patients,
    required this.total,
    this.lastVisits = const <String, DateTime>{},
    this.balances = const <String, int>{},
  });

  final List<PatientSummaryEntity> patients;

  /// Every patient that matches, not only the page shown.
  final int total;

  /// Last visit per patient id, when the order or a filter needed it.
  final Map<String, DateTime> lastVisits;

  /// Balance per patient id (minor units; positive = owes), when the order or a filter needed it.
  final Map<String, int> balances;

  @override
  List<Object?> get props => <Object?>[patients, total, lastVisits, balances];
}
