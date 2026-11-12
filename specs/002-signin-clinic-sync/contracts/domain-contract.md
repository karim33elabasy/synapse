# Domain Contract: repositories, use cases and services

The interfaces the presentation layer depends on. Signatures are binding; bodies are not written
here. All return `Either<Failure, T>` (one-shot) or `Stream<Either<Failure, T>>` (live), through the
shared `RepoExecutor` (which never checks connectivity).

Placement follows `docs/ARCHITECTURE.md`: identity and sync are app-wide, so they live in
`lib/core/auth` and `lib/core/sync`, each with `domain/`, `data/`, `manager/` like slice 001's
`core/alerts` and `core/settings`. Screens live in features: `features/sign_in`,
`features/settings` (This PC, Staff, Clinic), `features/sync_issues`.

## core/auth

```dart
abstract class DeviceRepo {
  /// Live. Null when this PC is not registered.
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration();
  /// Branches of the signed-in Owner's clinic, fetched online for the registration screen.
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId});
  /// Clears practice data (research R15), calls register_device, stores device_registration.
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({required String memberId, required RegisterDeviceParams params});
  Future<Either<Failure, bool>> hasPracticeData();
}

abstract class SessionRepo {
  /// Members signed in on this PC, live (joins member_sessions with synced members).
  Stream<Either<Failure, List<SignedInMemberEntity>>> watchSignedInMembers();
  /// Online. Signs in, enrolls this PC, stores the session, upserts member_sessions.
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params});
  Future<Either<Failure, Unit>> changeOwnPassword({required String memberId, required ChangePasswordParams params});
  /// Hashes in an isolate; online (set_my_pin).
  Future<Either<Failure, Unit>> setPin({required String memberId, required SetPinParams params});
  /// Offline. Checks the hash (stored on this PC, overridden by the synced member row);
  /// counts failures; blocks after five. `PinNotSetFailure` when the member has no PIN.
  Future<Either<Failure, CurrentMember>> unlock({required UnlockParams params});
  /// Refused with WaitingChangesFailure(count) while the member has queued or parked changes.
  Future<Either<Failure, Unit>> signOutOfThisPc({required String memberId});
}
```

Use cases (one class each): `WatchRegistrationUsecase`, `FetchBranchesUsecase`,
`RegisterDeviceUsecase`, `HasPracticeDataUsecase`, `WatchSignedInMembersUsecase`, `SignInUsecase`,
`ChangeOwnPasswordUsecase`, `SetPinUsecase`, `UnlockUsecase`, `SignOutOfThisPcUsecase`.

Services (registered in DI by abstract type):

| Service | Job |
| --- | --- |
| `MemberSessionPool` | One `SupabaseClient` per signed-in member; `signIn(memberId, email, password)` (the id is passed in because sessions are stored under `session.<member_id>` and a member id is not the Auth user id), `restoreAll`, `recoverPending` (expired session restored while offline), `sessionLost` stream, `remove` (research R3) |
| `PinHasher` | `hash(pin)`, `verify(pin, stored)`; PBKDF2 in an isolate (research R11) |
| `SessionIdentity implements CurrentIdentity` | Real org, branch, device and member for stamps (research R17) |
| `ActivityMonitor` | Idle timer from the clinic's minutes; emits `idle` |
| `DraftRegistry` | Forms register unsaved text; `hasDrafts`, `discardAll()` |

`SessionBloc` (app-wide, Bloc with events): events `Started`, `Unlocked(member)`, `LockRequested`,
`IdleElapsed`, `SwitchUserRequested`, `SignedOut(memberId)`, `MembersChanged(list)`; states
`SessionStarting` (initial), `SessionNoMember`, `SessionLocked(lastMemberId?, members)`, `SessionUnlocked(CurrentMember)`. The PIN check is `UnlockUsecase`, called by the lock screen's `LockCubit`, which then sends `Unlocked`. A member who
becomes inactive or loses their PIN while unlocked is locked out at once.

## core/sync

```dart
abstract class SyncRepo {
  Stream<Either<Failure, SyncStatusEntity>> watchStatus();
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true});
  /// Replays the stored entries through the connector path with the original member's session.
  Future<Either<Failure, Unit>> retryIssue({required String issueId});
  /// Owner only; marks resolved and inserts the audit_log row.
  Future<Either<Failure, Unit>> discardIssue({required String memberId, required DiscardIssueParams params});
}
```

Use cases: `WatchSyncStatusUsecase`, `WatchSyncIssuesUsecase`, `RetrySyncIssueUsecase`,
`DiscardSyncIssueUsecase`.

Services: `SynapseConnector` (PowerSync connector: `fetchCredentials` per research R9,
`uploadData` per research R6), `UploadClassifier` (pure: error → `retry` / `park(reason)`, with its
own case-table test), `SyncController` (connects after registration and a first sign-in, keeps the
connection while locked, disconnects on sign-out of the last member).

`SyncStatusCubit` (app-wide) subscribes to `WatchSyncStatusUsecase`.

## features/settings (staff and clinic, online)

```dart
abstract class StaffRepo {
  Stream<Either<Failure, List<StaffMemberEntity>>> watchStaff();   // from synced members
  Future<Either<Failure, Unit>> createMember({required CreateStaffParams params});
  Future<Either<Failure, Unit>> resetPassword({required ResetPasswordParams params});
  Future<Either<Failure, Unit>> setActive({required SetActiveParams params});
  Future<Either<Failure, Unit>> setRole({required SetRoleParams params});
}

abstract class ClinicSettingsRepo {
  Stream<Either<Failure, ClinicEntity>> watchClinic();
  Future<Either<Failure, Unit>> setIdleLockMinutes({required SetIdleLockParams params});
}
```

Use cases: `WatchStaffUsecase`, `CreateStaffMemberUsecase`, `ResetStaffPasswordUsecase`,
`SetStaffActiveUsecase`, `SetStaffRoleUsecase`, `WatchClinicUsecase`, `SetIdleLockMinutesUsecase`.

## Failures (new)

| Failure | When | Message key |
| --- | --- | --- |
| `NeedsInternetFailure` | An online-only action without a connection or after the 10 s timeout | `errors.needs_internet` |
| `WrongCredentialsFailure` | Sign-in refused | `auth.errors.wrong_credentials` |
| `AccountDisabledFailure` | Sign-in of a disabled member | `auth.errors.account_disabled` |
| `WrongPinFailure(triesLeft)` | Unlock with a wrong PIN | `auth.errors.wrong_pin` |
| `PinBlockedFailure` | Fifth wrong PIN, or unlock while blocked | `auth.errors.pin_blocked` |
| `NotAllowedFailure` | Permission missing on the PC or `not_allowed` from the server | `errors.not_allowed` |
| `LastOwnerFailure` | Disabling or demoting the last Owner | `staff.errors.last_owner` |
| `SignInNameTakenFailure` | `sign_in_name_taken` | `staff.errors.name_taken` |
| `WaitingChangesFailure(count)` | Sign-out with unsent changes | `auth.errors.waiting_changes` |
| `NotRegisteredFailure` | A receptionist on an unregistered PC | `devices.errors.owner_must_register` |

`FailureMapper` gains the Supabase `AuthException`, `PostgrestException` and `FunctionException`
cases; none of them puts a server message on screen.

## Changes to slice 001 code

| Where | Change |
| --- | --- |
| `core/db/schema.dart` | New tables; `trackMetadata` on `contacts`, `events`; `audit_log` insert-only |
| `PowerSyncAppDatabase.insert/update` | Write `_metadata`; take the actor from `CurrentIdentity` (now `SessionIdentity`) |
| `NumberingService` | Counter key from real branch and device codes |
| `ClockService` | `lastServerTime` (research R10) |
| `AppRouter` | Redirects: unregistered → sign-in/registration; registered → lock overlay until unlocked; Settings routes by permission |
| `app_providers.dart` | Adds `SessionBloc`, `SyncStatusCubit` (the latter existed as a fixed "saved on this device") |
| `services_locator.dart` | Sections: Secure storage → Database and sync → Auth → data sources → repos → use cases |
| `TemporaryIdentity` | Kept only for tests and the gallery's sample data |
