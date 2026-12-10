import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:powersync/powersync.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/sync/data/synapse_connector.dart';
import 'package:synapse/core/sync/data/sync_credentials.dart';
import 'package:synapse/core/sync/data/upload_remote.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// Decides when this PC is connected to the clinic's server.
///
/// It connects once the PC is registered and at least one member is signed in on it, stays
/// connected while the screen is locked (a reception PC stays on all day), and disconnects when
/// the last member signs out. Once per connection it asks the server for the time and keeps the
/// latest value seen (FR-019).
class SyncController {
  SyncController({
    required this.database,
    required this.connector,
    required this.watchRegistrationUsecase,
    required this.watchSignedInMembersUsecase,
    required this.remote,
    required this.credentials,
    required this.serverTime,
    this.clinicWatch,
    this.sessionLost = const Stream<String>.empty(),
    this.clinicCheckEvery = const Duration(minutes: 10),
    this.clockCheckEvery = const Duration(minutes: 15),
    this.onRevoked,
    this.onWebOff,
    this.pcNow,
    this.platform,
  });

  /// This PC was removed from the clinic (review D item 19): erase the clinic's data and go back to
  /// registration. Receives the clinic's name for the notice.
  final Future<void> Function(String clinicName)? onRevoked;

  /// The clinic switched web access off (QA round D): this browser erases the clinic's data and signs out.
  final Future<void> Function(String clinicName)? onWebOff;

  /// The PC's own clock (not the trusted one), sent so the server can measure its skew.
  final DateTime Function()? pcNow;

  /// The OS name and version sent with the heartbeat; the running platform when null.
  final ({String os, String version}) Function()? platform;

  final PowerSyncDatabase database;
  final SynapseConnector connector;
  final WatchRegistrationUsecase watchRegistrationUsecase;
  final WatchSignedInMembersUsecase watchSignedInMembersUsecase;
  final UploadRemote remote;
  final SyncCredentials credentials;
  final ServerTimeService serverTime;

  /// Stops this PC when its clinic was deleted on the server (null: never checked).
  final ClinicWatch? clinicWatch;

  /// Member sessions the server ended; one may mean the clinic was deleted.
  final Stream<String> sessionLost;
  final Duration clinicCheckEvery;
  Timer? _clinicTimer;

  /// How often the server's clock is read while connected (review D item 23).
  final Duration clockCheckEvery;
  Timer? _clockTimer;

  DeviceRegistrationEntity? _registration;
  int _members = 0;
  bool _connected = false;
  bool _wasConnectedToServer = false;
  final List<StreamSubscription<Object?>> _subscriptions = <StreamSubscription<Object?>>[];

  /// The rule, on its own so it can be tested: registered, someone signed in, and the build
  /// knows where the sync service is.
  static bool shouldConnect({
    required bool registered,
    required int signedInMembers,
    required bool configured,
  }) => configured && registered && signedInMembers > 0;

  Future<void> start() async {
    _subscriptions
      ..add(
        watchRegistrationUsecase(params: const NoParams())
            .listen((Either<Failure, DeviceRegistrationEntity?> r) {
              final String? before = _registration?.orgId;
              r.fold((Failure _) {}, (DeviceRegistrationEntity? reg) => _registration = reg);
              _evaluate();
              if (_registration != null && _registration!.orgId != before) {
                unawaited(checkClinic());
              }
            }),
      )
      ..add(
        watchSignedInMembersUsecase(params: const NoParams())
            .listen((Either<Failure, List<SignedInMemberEntity>> r) {
              r.fold((Failure _) {}, (List<SignedInMemberEntity> list) => _members = list.length);
              _evaluate();
            }),
      )
      ..add(database.statusStream.listen(_onStatus))
      ..add(sessionLost.listen((String _) => unawaited(checkClinic())));
    if (clinicWatch != null) {
      _clinicTimer = Timer.periodic(clinicCheckEvery, (Timer _) => unawaited(checkClinic()));
    }
    _clockTimer = Timer.periodic(clockCheckEvery, (Timer _) {
      if (_wasConnectedToServer) {
        unawaited(_recordServerTime());
      }
    });
  }

  /// Asks the server whether this PC's clinic still exists; when it was deleted, the PC is wiped
  /// (clinic data, registration, member sessions) and goes back to the sign-in screen. Runs when
  /// the registration is read, on each connection, when a session is lost, and on a timer.
  Future<bool> checkClinic() async {
    final ClinicWatch? watch = clinicWatch;
    final DeviceRegistrationEntity? reg = _registration;
    if (watch == null || reg == null || !AppEnv.isSyncConfigured) {
      return false;
    }
    return watch.check(orgId: reg.orgId, orgName: reg.orgName);
  }

  Future<void> _evaluate() async {
    final bool should = shouldConnect(
      registered: _registration != null,
      signedInMembers: _members,
      configured: AppEnv.isSyncConfigured,
    );
    try {
      if (should && !_connected) {
        _connected = true;
        await database.connect(connector: connector);
      } else if (!should && _connected) {
        _connected = false;
        _wasConnectedToServer = false;
        await database.disconnect();
      }
    } on Object {
      _connected = false;
      AppLogger.error('sync: connect or disconnect failed');
    }
  }

  void _onStatus(SyncStatus status) {
    if (status.connected && !_wasConnectedToServer) {
      _wasConnectedToServer = true;
      unawaited(_recordServerTime());
      unawaited(checkClinic());
    } else if (!status.connected) {
      _wasConnectedToServer = false;
    }
  }

  /// Reads the server's clock now (the clock banner's re-check, review D item 23).
  Future<void> checkServerTime() => _recordServerTime();

  /// Once per connection and every [clockCheckEvery] while connected: the server's clock (it measures this
  /// PC's clock, review D item 23), and a note that this PC was seen.
  Future<void> _recordServerTime() async {
    final DeviceRegistrationEntity? reg = _registration;
    if (reg == null) {
      return;
    }
    try {
      final String? member = await credentials.anyMemberWithSession();
      if (member == null) {
        return;
      }
      DateTime? now;
      String status = 'unknown';
      try {
        final ({String os, String version}) p = (platform ?? _platform)();
        final ({DateTime? now, String status}) beat = await remote.deviceHeartbeat(
          memberId: member,
          deviceId: reg.deviceId,
          appVersion: AppEnv.appVersion,
          os: p.os,
          osVersion: p.version,
          pcTime: (pcNow ?? DateTime.now)(),
        );
        now = beat.now;
        status = beat.status;
      } on Object {
        // A server without the heartbeat yet: the old call.
        now = await remote.serverNow(
          memberId: member,
          deviceId: reg.deviceId,
          appVersion: AppEnv.appVersion,
        );
      }
      if (now != null) {
        await serverTime.raise(now);
      }
      if (status == 'revoked' && onRevoked != null) {
        AppLogger.warn('sync: this PC was removed from the clinic; erasing it');
        await onRevoked!(reg.orgName);
      } else if (status == 'web_off' && onWebOff != null) {
        AppLogger.warn('sync: web access is switched off for this clinic; erasing this browser');
        await onWebOff!(reg.orgName);
      }
    } on Object {
      AppLogger.error('sync: reading the server time failed');
    }
  }

  static ({String os, String version}) _platform() {
    if (kIsWeb) {
      return (os: 'web', version: '');
    }
    try {
      return (os: Platform.operatingSystem, version: Platform.operatingSystemVersion);
    } on Object {
      return (os: 'unknown', version: '');
    }
  }

  Future<void> dispose() async {
    _clinicTimer?.cancel();
    _clinicTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    for (final StreamSubscription<Object?> s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
    if (_connected) {
      _connected = false;
      await database.disconnect();
    }
  }
}
