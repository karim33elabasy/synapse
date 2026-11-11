# Domain Contract: repositories and use cases

The interfaces the presentation layer depends on. Signatures are binding; bodies are not written
here. All return `Either<Failure, T>` (one-shot) or `Stream<Either<Failure, T>>` (live).

## patients

```dart
abstract class PatientsRepo {
  /// Live list. Empty [query] = most recently changed first. Otherwise ranked matches (research R4).
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchPatients({required String query, int limit = 50});

  /// Live single patient. Emits Left(NotFoundFailure) when the id does not exist.
  Stream<Either<Failure, PatientEntity>> watchPatient({required String id});

  /// Other members of the same family, without the patient itself.
  Stream<Either<Failure, List<PatientSummaryEntity>>> watchFamilyMembers({required String patientId});

  /// History of one patient, newest first.
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> watchPatientHistory({required String patientId});

  /// Patients already registered on this number (E.164), excluding [exceptPatientId] when editing.
  Future<Either<Failure, List<PatientSummaryEntity>>> findByPhone({required PhoneNumber phone, String? exceptPatientId});

  /// Insert the patient, its number, its family link and its event in one transaction.
  Future<Either<Failure, PatientEntity>> registerPatient({required RegisterPatientParams params});

  /// Update details, family link and event in one transaction. The code never changes.
  Future<Either<Failure, PatientEntity>> updatePatient({required UpdatePatientParams params});
}
```

| Use case | Type | Rule it owns |
| --- | --- | --- |
| `WatchPatientsUsecase` | stream | Normalises the query before passing it on |
| `WatchPatientUsecase` | stream | pass-through |
| `WatchFamilyMembersUsecase` | stream | pass-through |
| `WatchPatientHistoryUsecase` | stream | pass-through |
| `FindPatientsByPhoneUsecase` | future | Parses raw input to `PhoneNumber`; invalid input → empty list, no failure |
| `RegisterPatientUsecase` | future | Validates name and phone; returns `ValidationFailure` without writing |
| `UpdatePatientUsecase` | future | Validates all fields; converts age to an estimated birth date |

Pure domain helpers (unit-tested with shared case tables): `SearchNormalizer.normalize(String)`,
`PhoneUtil.parse(String, {defaultRegion})`, `PatientValidators`, `AgeUtil.birthDateFromAge` /
`ageFrom`, `PatientCodeFormat.format(branchCode, deviceCode, serial)` / `parseSerial`.

## settings (core)

```dart
abstract class DeviceSettingsRepo {
  Stream<Either<Failure, ThemeModeSetting>> watchThemeMode();
  Future<Either<Failure, void>> setThemeMode({required ThemeModeSetting mode});
}
```

Use cases: `WatchThemeModeUsecase`, `SetThemeModeUsecase`.

## alerts (core)

```dart
abstract class AlertsRepo {
  Stream<Either<Failure, List<AlertEntity>>> watchAlerts();
  /// Adds to the in-app list and raises an operating-system toast where supported.
  Future<Either<Failure, void>> raiseAlert({required AlertEntity alert});
  Future<Either<Failure, void>> markAllRead();
}
```

Use cases: `WatchAlertsUsecase`, `RaiseAlertUsecase`, `MarkAlertsReadUsecase`.

## dev tools (dev_gallery)

```dart
abstract class SampleDataRepo {
  /// Inserts [count] generated patients in batches. Dev tools only.
  Future<Either<Failure, int>> loadSamplePatients({required int count});
  Future<Either<Failure, int>> clearSamplePatients();
}
```

Use cases: `LoadSamplePatientsUsecase`, `ClearSamplePatientsUsecase`. Sample rows are marked with
`source = 'import'` and a code prefix `SMP-`, so clearing them cannot touch a real patient.

## Core services (interfaces)

| Interface | Purpose | Implementation in this slice |
| --- | --- | --- |
| `CurrentIdentity` | org, branch, member, device ids and codes for stamps | Fixed temporary constants |
| `ClockService` | `now()` in UTC | Device clock; fake in tests |
| `NumberingService` | Next patient number, inside a transaction | `local_counters` |
| `SecureStore` | Read / write the database key | `flutter_secure_storage` |
| `AppDatabase` | `watch`, `getAll`, `writeTransaction`, stamped `insert` / `update`, `insertEvent`; no delete | PowerSync, encrypted, not connected |
| `AlertsService` | Operating-system toast | `flutter_local_notifications`; no-op where unsupported |

## Failures

| Failure | When | Shown as |
| --- | --- | --- |
| `ValidationFailure(field, messageKey)` | A domain rule fails | Message under the field; focus moves to it |
| `NotFoundFailure` | Unknown patient id | Not-found page |
| `StorageFailure` | Database read or write error | Toast, or error state with "Try again" |
| `StorageLockedFailure` | Database exists but its key is missing or wrong | Blocking screen; the file is never recreated |
| `Failure` (unknown) | Anything else | Generic plain sentence |

`errorMessage` of any failure carries ids and exception types only, never patient data.
