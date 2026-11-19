import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';

/// Whether one member can actually work: they chose their own password and PIN, and signed in on a PC
/// (specs/012 data-model §7).
class MemberReadiness extends Equatable {
  const MemberReadiness({required this.memberId, required this.ready, this.firstDeviceAt});

  final String memberId;
  final bool ready;

  /// When they first signed in on a PC; null when never.
  final DateTime? firstDeviceAt;

  @override
  List<Object?> get props => <Object?>[memberId, ready, firstDeviceAt];
}

/// The clinic's readiness list, from the server or, offline, the last copy kept on this PC.
class StaffReadiness extends Equatable {
  const StaffReadiness({
    this.members = const <String, MemberReadiness>{},
    this.checkedAt,
    this.live = false,
  });

  /// Nothing known yet: never checked on this PC and the server cannot be reached.
  static const StaffReadiness unknown = StaffReadiness();

  /// By member id.
  final Map<String, MemberReadiness> members;

  /// When the server last answered; null when it never did on this PC.
  final DateTime? checkedAt;

  /// True when this is the server's answer of a moment ago; false for the kept copy.
  final bool live;

  bool get known => checkedAt != null;

  /// Null when the member is not in the list (added after the last check, or never checked).
  bool? isReady(String memberId) => members[memberId]?.ready;

  StaffReadiness kept() => StaffReadiness(members: members, checkedAt: checkedAt);

  @override
  List<Object?> get props => <Object?>[members, checkedAt, live];
}

abstract class StaffReadinessRepo {
  /// The server's answer, asked again every minute or so while listened to. The
  /// kept copy comes first; when the server cannot be reached the kept copy is emitted again.
  Stream<Either<Failure, StaffReadiness>> watch();
}
