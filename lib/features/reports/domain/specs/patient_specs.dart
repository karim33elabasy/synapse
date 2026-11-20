import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

/// The words for a "heard from" key (the patient's source).
ReportLabel sourceLabel(String? key) => switch (key) {
  'walk_in' => const ReportLabel.key(PatientsStrings.heardWalkIn),
  'referral' => const ReportLabel.key(PatientsStrings.heardReferral),
  'ad' => const ReportLabel.key(PatientsStrings.heardAd),
  'website' => const ReportLabel.key(PatientsStrings.heardWebsite),
  'other' => const ReportLabel.key(PatientsStrings.heardOther),
  'import' => const ReportLabel.key(PatientsStrings.heardImport),
  null || '' => const ReportLabel.key(ReportStrings.noSource),
  _ => ReportLabel.text(key),
};

/// New and returning patients (FR-023): patients seen (with a visit) in the period; new when the
/// visit is their first ever, returning otherwise. By day, month or how they heard of the clinic.
class PatientsSpec extends ReportSpec<List<VisitFact>> {
  const PatientsSpec();

  @override
  String get id => 'patients';

  @override
  String get titleKey => ReportStrings.patientsTitle;

  @override
  String get hintKey => ReportStrings.patientsHint;

  @override
  ReportSection get section => ReportSection.patients;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.doctor,
    ReportFilterKind.groupBy,
  };

  @override
  List<ReportGroupBy> get groupBys => const <ReportGroupBy>[
    ReportGroupBy.day,
    ReportGroupBy.source,
    ReportGroupBy.month,
  ];

  @override
  Future<List<VisitFact>> query(ReportSource source, ReportFilter f) =>
      source.visits(f.fromDay, f.toDay, branchId: f.branchId, doctorId: f.doctorId);

  @override
  ReportTable toRows(List<VisitFact> visits, ReportFilter f) {
    final ReportGroupBy? g = groupOf(f);
    final Map<String, ReportGroup> groups = <String, ReportGroup>{};
    final Map<String, Set<String>> seen = <String, Set<String>>{};
    final Map<String, Set<String>> fresh = <String, Set<String>>{};
    final Set<String> allSeen = <String>{};
    final Set<String> allNew = <String>{};
    for (final VisitFact v in visits) {
      final ReportGroup group = switch (g) {
        ReportGroupBy.source => ReportGroup(v.source ?? '~', sourceLabel(v.source)),
        ReportGroupBy.month => dayGroup(v.day, month: true),
        _ => dayGroup(v.day),
      };
      groups.putIfAbsent(group.id, () => group);
      (seen[group.id] ??= <String>{}).add(v.contactId);
      allSeen.add(v.contactId);
      if (v.isNew) {
        (fresh[group.id] ??= <String>{}).add(v.contactId);
        allNew.add(v.contactId);
      }
    }
    List<Object?> cells(Object label, int s, int n) => <Object?>[
      label,
      s,
      n,
      s - n,
      basisPoints(n, s),
    ];
    final List<ReportGroup> order = groups.values.toList()
      ..sort((ReportGroup a, ReportGroup b) {
        if (g == ReportGroupBy.source) {
          return seen[b.id]!.length.compareTo(seen[a.id]!.length);
        }
        return a.sort.compareTo(b.sort);
      });
    return ReportTable(
      columns: <ReportColumn>[
        groupColumn(g),
        const ReportColumn('seen', ReportStrings.colSeen, ReportColumnKind.count),
        const ReportColumn('new', ReportStrings.colNew, ReportColumnKind.count),
        const ReportColumn('returning', ReportStrings.colReturning, ReportColumnKind.count),
        const ReportColumn('new_share', ReportStrings.colNewShare, ReportColumnKind.percent),
      ],
      rows: <ReportRow>[
        for (final ReportGroup r in order)
          ReportRow(cells(r.label, seen[r.id]!.length, fresh[r.id]?.length ?? 0)),
      ],
      // A patient seen on two days is one patient in the total.
      totals: ReportRow(cells(totalLabel, allSeen.length, allNew.length)),
      chartLabel: 0,
      chartValue: 1,
    );
  }
}

/// Appointments (FR-023): booked, attended, no-show and cancelled, and the show rate, by day,
/// doctor, hour or weekday (the busiest hours and days).
class AppointmentsSpec extends ReportSpec<AppointmentsData> {
  const AppointmentsSpec();

  @override
  String get id => 'appointments';

  @override
  String get titleKey => ReportStrings.apptsTitle;

  @override
  String get hintKey => ReportStrings.apptsHint;

  @override
  ReportSection get section => ReportSection.patients;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.doctor,
    ReportFilterKind.groupBy,
  };

  @override
  List<ReportGroupBy> get groupBys => const <ReportGroupBy>[
    ReportGroupBy.day,
    ReportGroupBy.hour,
    ReportGroupBy.weekday,
    ReportGroupBy.doctor,
  ];

  @override
  Future<AppointmentsData> query(ReportSource source, ReportFilter f) async => AppointmentsData(
    appts: await source.appointments(
      f.fromDay,
      f.toDay,
      branchId: f.branchId,
      doctorId: f.doctorId,
    ),
    names: await source.names(),
  );

  @override
  ReportTable toRows(AppointmentsData d, ReportFilter f) {
    final ReportGroupBy? g = groupOf(f);
    final GroupSums sums = GroupSums(4);
    for (final ApptFact a in d.appts) {
      final ReportGroup group = switch (g) {
        ReportGroupBy.hour => hourGroup(a.starts),
        ReportGroupBy.weekday => weekdayGroup(a.day),
        ReportGroupBy.doctor => ReportGroup(
          a.doctorId ?? '~',
          nameOf(d.names.doctors, a.doctorId, ReportStrings.noDoctor),
        ),
        _ => dayGroup(a.day),
      };
      sums.add(group, 0, 1);
      if (a.attended) {
        sums.add(group, 1, 1);
      } else if (a.status == 'no_show') {
        sums.add(group, 2, 1);
      } else if (a.status == 'cancelled') {
        sums.add(group, 3, 1);
      }
    }
    List<Object?> cells(Object label, List<int> v) => <Object?>[
      label,
      v[0],
      v[1],
      v[2],
      v[3],
      basisPoints(v[1], v[1] + v[2]),
    ];
    return ReportTable(
      columns: <ReportColumn>[
        groupColumn(g),
        const ReportColumn('booked', ReportStrings.colBooked, ReportColumnKind.count),
        const ReportColumn('attended', ReportStrings.colAttended, ReportColumnKind.count),
        const ReportColumn('no_show', ReportStrings.colNoShow, ReportColumnKind.count),
        const ReportColumn('cancelled', ReportStrings.colCancelled, ReportColumnKind.count),
        const ReportColumn('show_rate', ReportStrings.colShowRate, ReportColumnKind.percent),
      ],
      rows: <ReportRow>[
        for (final ReportGroup r in sums.ordered(time: g != ReportGroupBy.doctor))
          ReportRow(cells(r.label, sums.of(r.id))),
      ],
      totals: ReportRow(cells(totalLabel, sums.totals())),
      chartLabel: 0,
      chartValue: 1,
    );
  }
}

class AppointmentsData extends Equatable {
  const AppointmentsData({required this.appts, this.names = const ReportNames()});

  final List<ApptFact> appts;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[appts, names];
}
