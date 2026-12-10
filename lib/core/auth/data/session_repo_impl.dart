import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/pin_hasher.dart';
import 'package:synapse/core/auth/data/security_events_writer.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/clock/run_waits.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/app_logger.dart';

class SessionRepoImpl with RepoExecutor implements SessionRepo {
  const SessionRepoImpl({
    required this.local,
    required this.remote,
    this.hasher = const PinHasher(),
    this.afterSignIn,
    this.afterLastSignOut,
    this.waits,
    this.events,
  });

  /// The wait after the 3rd (30 s) and 4th (2 min) wrong PIN in a row (review D item 9).
  static Duration waitAfter(int failed) => switch (failed) {
    3 => const Duration(seconds: 30),
    4 => const Duration(minutes: 2),
    _ => Duration.zero,
  };

  /// Waits counted in the app's running time; null (plain tests) waits for nothing.
  final RunWaits? waits;

  /// Wrong PINs and blocks are noted for the clinic (uploaded later); null (plain tests) notes nothing.
  final SecurityEventsWriter? events;

  /// Five wrong PINs in a row stop PIN unlock for that member on this PC (FR-010).
  static const int maxFailedAttempts = 5;

  /// How long unlock waits for a PIN changed on another PC before using this PC's copy.
  static const Duration pinRefreshTimeout = Duration(seconds: 4);

  final MainSessionDatasource local;
  final SessionRemote remote;
  final PinHasher hasher;

  /// Runs after a member signed in with their password (their saved sign-in is fresh again): the
  /// app sends the changes of theirs that were set aside while they had none.
  final Future<void> Function(String memberId)? afterSignIn;

  /// Runs after the last person signed out of this device and nothing of theirs is waiting to be sent: the
  /// browser build erases its local copy of the clinic here (QA round D); the apps keep theirs (encrypted).
  final Future<void> Function()? afterLastSignOut;

  @override
  Stream<Either<Failure, List<SignedInMemberEntity>>> watchSignedInMembers() {
    return executeStream<List<SignedInMemberEntity>>(() {
      return local.watchSessions().asyncMap((List<SessionRow> rows) async {
        // An account disabled on the server ends the member's session on this PC.
        for (final String id in await local.inactiveMemberIds()) {
          try {
            await remote.forget(memberId: id);
            await local.removeSignIn(id);
          } on Object {
            AppLogger.error('ending the session of a disabled member failed');
          }
        }
        return rows.map((SessionRow r) => r.toEntity()).toList();
      });
    });
  }

  @override
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params}) {
    return execute<MemberEntity>(() async {
      final MemberModel member = await remote.signIn(
        signInName: params.signInName,
        password: params.password,
      );
      if (member.isSystem) {
        // The hidden "Synapse team" member enters only through its own link, in memory: nothing
        // of it may stay on this PC (specs/016 US7).
        await remote.forget(memberId: member.id);
        throw const WrongCredentialsFailure();
      }
      await local.recordSignIn(member);
      await _forgetOtherClinics(member);
      final String? deviceId = await local.registeredDeviceId();
      if (deviceId != null) {
        try {
          await remote.enroll(memberId: member.id, deviceId: deviceId);
        } on Object {
          // Enrolling is repeated at the next sign-in; the member can still work.
          AppLogger.error('enroll after sign-in failed');
        }
      }
      try {
        await afterSignIn?.call(member.id);
      } on Object {
        AppLogger.error('sending set-aside changes after sign-in failed');
      }
      return member;
    });
  }

  @override
  Future<Either<Failure, Unit>> changeOwnPassword({required ChangePasswordRequest request}) {
    return execute<Unit>(() async {
      final SessionRow row = await _requireRow(request.memberId);
      final ValidationFailure? invalid = AuthValidators.newPassword(
        request.params.newPassword,
        signInName: row.signInName,
      );
      if (invalid != null) {
        throw invalid;
      }
      if (request.params.newPassword != request.params.confirm) {
        throw const ValidationFailure(
          field: AuthFields.password,
          messageKey: 'auth.validation.password_mismatch',
        );
      }
      await remote.changePassword(
        memberId: request.memberId,
        newPassword: request.params.newPassword,
      );
      await local.clearNeedsPasswordChange(request.memberId);
      return unit;
    });
  }

  @override
  Future<Either<Failure, int>> requiredPinLength({required String memberId}) {
    return execute<int>(() async {
      final SessionRow row = await _requireRow(memberId);
      return AuthValidators.pinMinFor(row.toCurrent());
    });
  }

  @override
  Future<Either<Failure, Unit>> setPin({required SetPinRequest request}) {
    return execute<Unit>(() async {
      final SessionRow row = await _requireRow(request.memberId);
      // Approvers need 6 digits (review D item 9); a 4-digit PIN they already have keeps working.
      final ValidationFailure? invalid = AuthValidators.pin(
        request.params.pin,
        request.params.confirm,
        minLength: AuthValidators.pinMinFor(row.toCurrent()),
      );
      if (invalid != null) {
        throw invalid;
      }
      final String hash = await hasher.hash(request.params.pin);
      await remote.setPin(memberId: request.memberId, pinHash: hash);
      String? setAt;
      try {
        setAt = (await remote.myPinHash(memberId: request.memberId)).setAt;
      } on Object {
        // Without the server's time the copy reads as "changed elsewhere" once, and is refreshed.
        AppLogger.error('reading the new unlock code time failed');
      }
      await local.storePinHash(request.memberId, hash, setAt: setAt);
      return unit;
    });
  }

  @override
  Future<Either<Failure, CurrentMember>> unlock({required UnlockParams params}) {
    return execute<CurrentMember>(() async {
      SessionRow row = await _requireRow(params.memberId);
      if (row.sessionEnded) {
        throw const SessionEndedFailure();
      }
      if (row.pinStale) {
        row = await _refreshPin(row);
      }
      if (row.pinBlocked) {
        throw const PinBlockedFailure();
      }
      if (!row.hasPin) {
        throw const PinNotSetFailure();
      }
      final String waitKey = 'pin.${row.memberId}';
      final Duration left = await waits?.left(waitKey) ?? Duration.zero;
      if (left > Duration.zero) {
        throw PinWaitFailure(seconds: (left.inMilliseconds / 1000).ceil());
      }
      if (await hasher.verify(params.pin, row.pinHash!)) {
        await local.recordUnlock(row.memberId);
        await waits?.clear(waitKey);
        return row.toCurrent();
      }
      final int failed = row.failedPinAttempts + 1;
      final bool blocked = failed >= maxFailedAttempts;
      await local.recordFailedAttempt(row.memberId, failed: failed, blocked: blocked);
      await events?.record(
        kind: SecurityEventsWriter.pinWrong,
        authorId: row.memberId,
        memberId: row.memberId,
        details: <String, Object?>{'failed': failed},
      );
      if (blocked) {
        await events?.record(
          kind: SecurityEventsWriter.pinBlocked,
          authorId: row.memberId,
          memberId: row.memberId,
        );
        throw const PinBlockedFailure();
      }
      final Duration wait = waitAfter(failed);
      if (wait > Duration.zero) {
        await waits?.start(waitKey, wait);
      }
      throw WrongPinFailure(triesLeft: maxFailedAttempts - failed);
    });
  }

  /// The PIN changed on another PC: fetch the member's own new hash (`my_pin_hash`, quick timeout).
  /// Offline, the copy on this PC keeps working until the next online unlock.
  Future<SessionRow> _refreshPin(SessionRow row) async {
    try {
      final ({String? hash, String? setAt}) pin = await remote.myPinHash(
        memberId: row.memberId,
        timeout: pinRefreshTimeout,
      );
      await local.refreshPinHash(row.memberId, pin.hash, pin.setAt);
      return await _requireRow(row.memberId);
    } on Object {
      AppLogger.error('refreshing an unlock code changed elsewhere failed');
      return row;
    }
  }

  @override
  Future<Either<Failure, Unit>> signOutOfThisPc({required String memberId}) {
    return execute<Unit>(() async {
      final int waiting = await local.waitingChangesOf(memberId);
      if (waiting > 0) {
        throw WaitingChangesFailure(count: waiting);
      }
      final String? deviceId = await local.registeredDeviceId();
      if (deviceId != null) {
        try {
          await remote.revokeDevice(memberId: memberId, deviceId: deviceId);
        } on Object {
          // Offline: the enrolment is closed the next time they sign in and out online. The
          // person is still removed from this PC.
          AppLogger.error('closing the enrolment on sign-out failed');
        }
      }
      await remote.forget(memberId: memberId);
      await local.removeSignIn(memberId);
      if (afterLastSignOut != null && (await local.savedMemberIds()).isEmpty) {
        try {
          await afterLastSignOut!();
        } on Object {
          AppLogger.error('erasing the local copy after the last sign-out failed');
        }
      }
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> discardSignIn({required String memberId}) {
    return execute<Unit>(() async {
      await remote.forget(memberId: memberId);
      await local.removeSignIn(memberId);
      return unit;
    });
  }

  /// Signing in for one clinic removes the people of any other clinic from this PC (a clinic that was
  /// deleted, or a PC moved to a new clinic): their quick sign-in and their saved session. People of the
  /// same clinic stay, whatever branch they work in.
  Future<void> _forgetOtherClinics(MemberModel member) async {
    final String? orgId = member.orgId;
    if (orgId == null || orgId.isEmpty) {
      return;
    }
    for (final String id in await local.otherClinicMemberIds(orgId)) {
      if (id == member.id) {
        continue;
      }
      try {
        await remote.forget(memberId: id);
      } on Object {
        AppLogger.error('forgetting the session of another clinic failed');
      }
      await local.removeSignIn(id);
    }
  }

  Future<SessionRow> _requireRow(String memberId) async {
    final SessionRow? row = await local.read(memberId);
    if (row == null) {
      throw const NotFoundException();
    }
    return row;
  }
}
