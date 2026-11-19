import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';

/// The booking a substitute is looked for: whose it is, the service, the absent doctor's department
/// and the branch.
class SubstituteBooking extends Equatable {
  const SubstituteBooking({
    required this.doctorId,
    required this.branchId,
    this.departmentId,
    this.serviceId,
  });

  /// The absent doctor.
  final String doctorId;
  final String branchId;

  /// The absent doctor's department (used when the booking has no service, and for grouping).
  final String? departmentId;
  final String? serviceId;

  @override
  List<Object?> get props => <Object?>[doctorId, branchId, departmentId, serviceId];
}

/// One doctor of the clinic as the substitute rule sees him for one booking's date and time.
class SubstituteCandidate extends Equatable {
  const SubstituteCandidate({
    required this.id,
    required this.name,
    this.departmentId,
    this.branchIds,
    this.serviceIds = const <String>{},
    this.onShift = false,
    this.absent = false,
    this.load = 0,
  });

  final String id;
  final String name;
  final String? departmentId;

  /// Null: every branch.
  final List<String>? branchIds;

  /// The services he offers (`doctor_services` plus his specialty when he offers all of it).
  final Set<String> serviceIds;

  /// He works at the booking's branch at its time.
  final bool onShift;

  /// He is away at that time too.
  final bool absent;

  /// His bookings around that time.
  final int load;

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    departmentId,
    branchIds,
    serviceIds,
    onShift,
    absent,
    load,
  ];
}

/// Who can cover a booking (specs/011 domain-contract `SubstituteFit.rank`, research R6). Pure.
abstract final class SubstituteFit {
  /// The doctors who qualify for [booking], in order:
  /// 1. on shift, same department; 2. on shift; 3. not on shift; inside each, least busy, then by
  ///    name.
  ///
  /// A doctor qualifies when he offers the booked service (or, when the booking has none, is in the
  /// same department), works at the branch, and is not away himself. [defaultSubstituteId] is
  /// marked `suggested` when he qualifies.
  static SubstituteRanking rank({
    required SubstituteBooking booking,
    required List<SubstituteCandidate> doctors,
    String? defaultSubstituteId,
  }) {
    final List<SubstituteOption> out = <SubstituteOption>[];
    final Map<String, SubstituteExclusion> excluded = <String, SubstituteExclusion>{};
    for (final SubstituteCandidate d in doctors) {
      final SubstituteExclusion? why = check(booking, d);
      if (why != null) {
        excluded[d.id] = why;
        continue;
      }
      final bool sameDept = booking.departmentId != null && d.departmentId == booking.departmentId;
      out.add(
        SubstituteOption(
          doctorId: d.id,
          name: d.name,
          group: !d.onShift
              ? SubstituteGroup.notOnShift
              : (sameDept ? SubstituteGroup.onShiftSameDept : SubstituteGroup.onShift),
          load: d.load,
          suggested: d.id == defaultSubstituteId,
        ),
      );
    }
    out.sort((SubstituteOption a, SubstituteOption b) {
      final int byGroup = a.group.index.compareTo(b.group.index);
      if (byGroup != 0) {
        return byGroup;
      }
      final int byLoad = a.load.compareTo(b.load);
      return byLoad != 0 ? byLoad : a.name.compareTo(b.name);
    });
    return SubstituteRanking(options: out, excluded: excluded);
  }

  /// Why [d] cannot cover [booking]; null when he can.
  static SubstituteExclusion? check(SubstituteBooking booking, SubstituteCandidate d) {
    if (d.id == booking.doctorId) {
      return SubstituteExclusion.self;
    }
    final String? service = booking.serviceId;
    final bool offers = service != null
        ? d.serviceIds.contains(service)
        : (booking.departmentId != null && d.departmentId == booking.departmentId);
    if (!offers) {
      return SubstituteExclusion.noService;
    }
    final List<String>? branches = d.branchIds;
    if (branches != null && branches.isNotEmpty && !branches.contains(booking.branchId)) {
      return SubstituteExclusion.otherBranch;
    }
    if (d.absent) {
      return SubstituteExclusion.absent;
    }
    return null;
  }
}
