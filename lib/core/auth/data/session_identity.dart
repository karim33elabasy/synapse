import 'dart:async';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';

/// The real [CurrentIdentity] (research R17): the clinic, branch and device come from this
/// PC's registration, the author from the member who is unlocked.
///
/// It is created before the database (the database needs an identity to stamp rows), then
/// [attachDatabase] loads the registration and keeps it current. `SessionBloc` calls
/// [setMember] when somebody unlocks or the PC locks.
///
/// Reading a value while nobody is unlocked throws [NoActiveMemberException]: a write must
/// never be stamped with a made-up author.
///
/// [practiceFallback] is only for the build between slice 002 stories, where the app still
/// runs on slice 001's temporary identity until sign-in gates every screen. It is removed
/// when the lock screen is in place (tasks T050).
class SessionIdentity implements CurrentIdentity {
  SessionIdentity({CurrentIdentity? practiceFallback}) : _fallback = practiceFallback;

  final CurrentIdentity? _fallback;

  DeviceRegistrationEntity? _registration;
  CurrentMember? _member;
  StreamSubscription<List<DbRow>>? _subscription;

  DeviceRegistrationEntity? get registration => _registration;
  CurrentMember? get member => _member;

  void setRegistration(DeviceRegistrationEntity? registration) => _registration = registration;

  void setMember(CurrentMember? member) => _member = member;

  /// Loads the registration and follows later changes (registration, re-registration).
  Future<void> attachDatabase(AppDatabase db) async {
    await _subscription?.cancel();
    final Completer<void> first = Completer<void>();
    _subscription = db
        .watch('SELECT * FROM ${Tables.deviceRegistration} LIMIT 1')
        .listen(
          (List<DbRow> rows) {
            _registration = rows.isEmpty ? null : DeviceRegistrationModel.fromRow(rows.first);
            if (!first.isCompleted) {
              first.complete();
            }
          },
          onError: (Object _) {
            if (!first.isCompleted) {
              first.complete();
            }
          },
        );
    await first.future;
  }

  Future<void> dispose() async => _subscription?.cancel();

  DeviceRegistrationEntity _reg() {
    final DeviceRegistrationEntity? r = _registration;
    if (r == null) {
      throw const NoActiveMemberException();
    }
    return r;
  }

  CurrentMember _who() {
    final CurrentMember? m = _member;
    if (m == null) {
      throw const NoActiveMemberException();
    }
    return m;
  }

  bool get _useFallback => _fallback != null && _registration == null;

  @override
  String get orgId => _useFallback ? _fallback!.orgId : _reg().orgId;

  @override
  String get branchId => _useFallback ? _fallback!.branchId : _reg().branchId;

  @override
  String get branchCode => _useFallback ? _fallback!.branchCode : _reg().branchCode;

  @override
  String get deviceId => _useFallback ? _fallback!.deviceId : _reg().deviceId;

  @override
  String get deviceCode => _useFallback ? _fallback!.deviceCode : _reg().deviceCode;

  @override
  String get memberId => _useFallback ? _fallback!.memberId : _who().memberId;
}
