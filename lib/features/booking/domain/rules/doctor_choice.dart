import 'package:equatable/equatable.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// One day of a doctor at a branch: the Book sheet's day picker and the doctor picker read it.
class DayChoice extends Equatable {
  const DayChoice({
    required this.day,
    required this.works,
    required this.free,
    this.firstFreeMin,
    this.open = false,
  });

  final DateTime day;

  /// The doctor has hours that day at the branch.
  final bool works;

  /// Free times left (0 when full or not working). For a period or booking-order doctor: the
  /// places left in the day's periods.
  final int free;

  /// The first free minute of the day (a period doctor: the start of the first period with room);
  /// null when there is none.
  final int? firstFreeMin;

  /// A period or booking-order doctor with no maximum per period: the day has room without a count.
  final bool open;

  @override
  List<Object?> get props => <Object?>[day, works, free, firstFreeMin, open];
}

/// What reception sees about one doctor when she chooses who will see the patient.
class DoctorOption extends Equatable {
  const DoctorOption({
    required this.doctor,
    this.known = false,
    this.worksToday = false,
    this.nextWorkDay,
    this.freeDay,
    this.freeMin,
    this.waiting,
  });

  /// Builds the row from the doctor's next days ([days] starts at [today]; null = not loaded yet).
  /// The free time is looked for from [wanted] on (the day reception is booking for).
  factory DoctorOption.of({
    required DoctorEntity doctor,
    required List<DayChoice>? days,
    required DateTime today,
    required DateTime wanted,
    int? waiting,
  }) {
    if (days == null) {
      return DoctorOption(doctor: doctor, waiting: waiting);
    }
    DayChoice? work;
    DayChoice? free;
    bool worksToday = false;
    for (final DayChoice c in days) {
      if (c.works && c.day == today) {
        worksToday = true;
      }
      if (c.works && work == null) {
        work = c;
      }
      if ((c.free > 0 || c.open) && free == null && !c.day.isBefore(wanted)) {
        free = c;
      }
    }
    return DoctorOption(
      doctor: doctor,
      known: true,
      worksToday: worksToday,
      nextWorkDay: work?.day,
      freeDay: free?.day,
      freeMin: free?.firstFreeMin,
      waiting: waiting,
    );
  }

  final DoctorEntity doctor;

  /// The doctor's days have arrived; false while they load.
  final bool known;
  final bool worksToday;

  /// The first day, from today, the doctor has hours at the branch.
  final DateTime? nextWorkDay;

  /// The first day, from the wanted day, with a free time.
  final DateTime? freeDay;

  /// The first free minute of [freeDay].
  final int? freeMin;

  /// Patients waiting for the doctor now; null when the queue is not known.
  final int? waiting;

  @override
  List<Object?> get props => <Object?>[
    doctor,
    known,
    worksToday,
    nextWorkDay,
    freeDay,
    freeMin,
    waiting,
  ];
}

/// "Who will see the patient": the one picker of the Book sheet and the walk-in sheet.
///
/// Reception thinks specialty first. The app then picks the doctor itself (the first available one);
/// she taps another row only when the patient asked for a doctor by name.
class DoctorPicker extends Equatable {
  const DoctorPicker({
    required this.doctors,
    required this.today,
    this.departments = const <DepartmentEntity>[],
    this.bookBy = BookBy.both,
    this.departmentId,
    this.todayOnly = false,
    this.query = '',
    this.days = const <String, List<DayChoice>>{},
    this.waiting,
    this.wanted,
    this.walkIn = false,
  });

  /// The active doctors of the branch.
  final List<DoctorEntity> doctors;
  final DateTime today;
  final List<DepartmentEntity> departments;

  /// The clinic's setting `visit.book_by`.
  final BookBy bookBy;

  /// The specialty reception tapped; see [specialtyId] for the one in effect.
  final String? departmentId;

  /// "Today's doctors": only doctors working today, of every specialty.
  final bool todayOnly;

  /// The doctor's name as typed; searches every doctor of the branch.
  final String query;

  /// Each doctor's next days (doctor id → days from today); a missing id is still loading.
  final Map<String, List<DayChoice>> days;

  /// Patients waiting now per doctor; null when the queue is not known.
  final Map<String, int>? waiting;

  /// The day being booked (null = today).
  final DateTime? wanted;

  /// A walk-in is for now: working today and the shortest queue come first.
  final bool walkIn;

  /// Specialties that have a doctor at the branch.
  List<DepartmentEntity> get specialties => <DepartmentEntity>[
    for (final DepartmentEntity dep in departments)
      if (dep.isActive && doctors.any((DoctorEntity d) => d.departmentId == dep.id)) dep,
  ];

  /// Chips are shown when there is a choice to make and the clinic books by specialty.
  bool get showsSpecialties => bookBy != BookBy.doctor && specialties.length > 1;

  /// The specialty in effect: the only one the clinic has, or the chosen one (none under
  /// "Today's doctors", which lists every specialty).
  String? get specialtyId {
    if (bookBy == BookBy.doctor) {
      return null;
    }
    final List<DepartmentEntity> s = specialties;
    return s.length == 1 ? s.first.id : (todayOnly ? null : departmentId);
  }

  bool get _searching => query.trim().isNotEmpty;

  /// "Specialty first" clinics list no doctor until a specialty (or a shortcut) is chosen.
  bool get waitsForSpecialty =>
      bookBy == BookBy.specialty &&
      showsSpecialties &&
      departmentId == null &&
      !todayOnly &&
      !_searching;

  /// Every doctor of the branch with what is known about them.
  List<DoctorOption> get options {
    final DateTime w = wanted ?? today;
    return <DoctorOption>[
      for (final DoctorEntity d in doctors)
        DoctorOption.of(
          doctor: d,
          days: days[d.id],
          today: today,
          wanted: w.isBefore(today) ? today : w,
          waiting: waiting == null ? null : (waiting![d.id] ?? 0),
        ),
    ];
  }

  /// The rows to show, best first.
  List<DoctorOption> get rows {
    if (waitsForSpecialty) {
      return const <DoctorOption>[];
    }
    final String q = SearchNormalizer.normalize(query);
    final String? dep = specialtyId;
    final List<DoctorOption> list = <DoctorOption>[
      for (final DoctorOption o in options)
        if (q.isNotEmpty
            ? SearchNormalizer.normalize(o.doctor.displayName).contains(q)
            : (todayOnly ? o.worksToday : (dep == null || o.doctor.departmentId == dep)))
          o,
    ];
    return list..sort(walkIn ? _byQueue : _byFreeTime);
  }

  /// The doctor the app picks by itself, or null when it must not choose: nothing narrows the list
  /// (no specialty, several doctors), the rows are still loading, or nobody is available.
  DoctorOption? get firstAvailable {
    if (_searching) {
      return null;
    }
    final List<DoctorOption> r = rows;
    if (r.isEmpty || r.any((DoctorOption o) => !o.known)) {
      return null;
    }
    if (specialtyId == null && r.length > 1) {
      return null;
    }
    final DoctorOption best = r.first;
    return (walkIn ? best.worksToday : best.freeDay != null) ? best : null;
  }

  /// The rows are loaded, so [firstAvailable] is final (even when it is null).
  bool get settled => rows.every((DoctorOption o) => o.known);

  static const int _never = 1 << 40;

  static int _freeKey(DoctorOption o) {
    final DateTime? d = o.freeDay;
    if (d == null) {
      return _never;
    }
    return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 60000 + (o.freeMin ?? 0);
  }

  /// Booking: the soonest free time first, then the shorter queue, then the name.
  static int _byFreeTime(DoctorOption a, DoctorOption b) {
    final int byTime = _freeKey(a).compareTo(_freeKey(b));
    if (byTime != 0) {
      return byTime;
    }
    final int byQueue = (a.waiting ?? 0).compareTo(b.waiting ?? 0);
    return byQueue != 0 ? byQueue : a.doctor.name.compareTo(b.doctor.name);
  }

  /// Walk-in: doctors on shift today first, then the shorter queue, then the soonest free time.
  static int _byQueue(DoctorOption a, DoctorOption b) {
    if (a.worksToday != b.worksToday) {
      return a.worksToday ? -1 : 1;
    }
    final int byQueue = (a.waiting ?? 0).compareTo(b.waiting ?? 0);
    if (byQueue != 0) {
      return byQueue;
    }
    final int byTime = _freeKey(a).compareTo(_freeKey(b));
    return byTime != 0 ? byTime : a.doctor.name.compareTo(b.doctor.name);
  }

  @override
  List<Object?> get props => <Object?>[
    doctors,
    today,
    departments,
    bookBy,
    departmentId,
    todayOnly,
    query,
    days,
    waiting,
    wanted,
    walkIn,
  ];
}
