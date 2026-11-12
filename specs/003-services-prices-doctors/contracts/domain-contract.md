# Domain Contract: Services, Prices and Doctors

Signatures the presentation layer depends on. `Either<Failure, T>` for actions,
`Stream<Either<Failure, T>>` for live reads. One use case per action (constitution VIII).

## catalog (feature folder `lib/features/catalog`)

```dart
abstract class CatalogRepo {
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments({bool includeInactive = false});
  /// [query] already normalised; empty = all. Filters combine.
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '', String? departmentId, bool onlyNeedingPrice = false, bool includeInactive = false,
  });
  Stream<Either<Failure, int>> watchNeedingPriceCount();
  Stream<Either<Failure, List<ItemPriceEntity>>> watchItemPrices({required String itemId});
  Stream<Either<Failure, List<PriceChangeEntity>>> watchPriceHistory({required String itemId});

  /// Departments and services from the preset, in one transaction. Returns how many were added.
  Future<Either<Failure, int>> applyPreset({required ApplyPresetParams params});
  Future<Either<Failure, DepartmentEntity>> saveDepartment({required SaveDepartmentParams params});
  Future<Either<Failure, void>> setDepartmentActive({required String id, required bool active});
  Future<Either<Failure, ServiceEntity>> saveService({required SaveServiceParams params});
  Future<Either<Failure, void>> setServiceActive({required String id, required bool active});

  /// Clinic price (null = needs a price); writes a price_changes row in the same transaction.
  Future<Either<Failure, void>> setClinicPrice({required String itemId, required Money? price});
  Future<Either<Failure, void>> setBranchPrice({required String itemId, required String branchId, required Money? price});
  Future<Either<Failure, void>> setDoctorPrice({required String itemId, required String doctorId, required Money? price});
  /// All or nothing on this PC. Returns the bulk id.
  Future<Either<Failure, String>> applyBulkChange({required BulkChangePlan plan});

  Future<Either<Failure, AppliedPrice>> priceFor({required String itemId, String? branchId, String? doctorId});
}
```

| Use case | Owns |
| --- | --- |
| `LoadPresetUsecase` | Reads the bundled asset (`PresetSource`) |
| `PlanPresetUsecase` | `PresetMerge.newServices` — what would be added, for the confirm screen |
| `ApplyPresetUsecase` | Permission check, then repo |
| `WatchDepartmentsUsecase`, `WatchServicesUsecase` (normalises query), `WatchNeedingPriceCountUsecase`, `WatchItemPricesUsecase`, `WatchPriceHistoryUsecase` | Pass-through |
| `SaveDepartmentUsecase`, `SetDepartmentActiveUsecase` (refuses when doctors or services depend on it: `DependencyFailure(counts)`) | Validation |
| `SaveServiceUsecase` (validation; same-name warning returned as `NameExistsWarning` unless `confirmedDuplicate`) | Validation |
| `SetServiceActiveUsecase` | |
| `ParsePriceUsecase` | `MoneyInput.parse` with the clinic currency |
| `SetClinicPriceUsecase`, `SetBranchPriceUsecase`, `SetDoctorPriceUsecase` | Ceiling, non-negative |
| `PlanBulkChangeUsecase` | Builds `BulkChangePlan` (rows with old, new, skipped reason) — the preview |
| `ApplyBulkChangeUsecase` | Applies a plan |
| `ResolvePriceUsecase` | `PriceResolver` |

## doctors (feature folder `lib/features/doctors`)

```dart
abstract class DoctorsRepo {
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({String query = '', bool includeInactive = false});
  Stream<Either<Failure, DoctorEntity>> watchDoctor({required String id});
  Stream<Either<Failure, List<ServiceEntity>>> watchOfferedServices({required String doctorId});
  Stream<Either<Failure, List<ScheduleEntity>>> watchSchedules({required String doctorId});
  Stream<Either<Failure, List<PeriodEntity>>> watchPeriods({required String scheduleId});
  /// Periods of every active doctor working in [branchId] in force on each date of the range.
  Stream<Either<Failure, List<DoctorWeekRow>>> watchBranchWeek({required String branchId, required DateTime weekStart});

  Future<Either<Failure, DoctorEntity>> saveDoctor({required SaveDoctorParams params});
  Future<Either<Failure, void>> setDoctorActive({required String id, required bool active});
  Future<Either<Failure, void>> setServiceRule({required String doctorId, required String itemId, required OfferRule? rule});
  Future<Either<Failure, ScheduleEntity>> saveDatedSchedule({required SaveDatedScheduleParams params});
  Future<Either<Failure, PeriodEntity>> savePeriod({required SavePeriodParams params}); // reason when in use
  Future<Either<Failure, void>> endPeriod({required String periodId, required String? reason});
  Future<Either<Failure, CopyResult>> copyPeriod({required String periodId, required List<int> weekdays});
}
```

| Use case | Owns |
| --- | --- |
| `SaveDoctorUsecase` | Validation; duplicate-name warning; creates the regular schedule (deterministic id) on first save |
| `SetDoctorActiveUsecase`, `SetServiceRuleUsecase`, `SaveDatedScheduleUsecase` (range overlap) | |
| `SavePeriodUsecase` | `PeriodRules.validate`, overlap against the schedule, branch belongs to doctor, reason required when in use (`ReasonRequiredFailure`) |
| `EndPeriodUsecase` | Reason when in use |
| `CopyPeriodUsecase` | Per weekday: add or skip with reason |
| `WatchTodayUsecase` | `ScheduleResolver.dayView` |
| `WatchBranchWeekUsecase`, `WatchDoctorsUsecase`, `WatchDoctorUsecase`, `WatchOfferedServicesUsecase` (`OfferedServices.resolve`), `WatchSchedulesUsecase`, `WatchPeriodsUsecase` | |

## core additions

| Item | Purpose |
| --- | --- |
| `core/utils/money.dart` | `CurrencyCode`, `Money`, `RoundingStep`, `MoneyInput` |
| `core/utils/region_defaults.dart` | `weekStart(country)` |
| `core/utils/deterministic_id.dart` | UUID v5 per clinic |
| `core/widgets/app_money.dart` | `AppMoney` (display), `AppMoneyField` (entry) |
| `core/widgets/app_time_field.dart` | `HH:MM` entry with 5-minute steps, typed or picked |
| `core/widgets/app_week_grid.dart` | Days × rows grid used by This week and a doctor's week |
| `core/widgets/app_select.dart` | Searchable select (`AppCombobox`) for specialty, branch and doctor pickers |
| `core/widgets/app_checkbox.dart` | Checkbox with the five states |
| `core/auth` | `Permission.catalogManage`, `Permission.doctorsManage` |
| `core/sync` connector | Routes the seven mergeable tables to `UploadRemote.mergeRow`, `price_changes` to `insertIgnoringDuplicates` |

## Failures

| Failure | When |
| --- | --- |
| `ValidationFailure(field, key)` | Any rule in data-model.md |
| `NameExistsWarning(existingId)` | Same service or doctor name; the UI asks to continue |
| `DependencyFailure(doctors, services)` | Turning off a specialty in use |
| `ReasonRequiredFailure` | Changing or ending a period in use without a reason |
| `PermissionFailure` | Member lacks `catalog.manage` / `doctors.manage` (UI normally hides the action) |
