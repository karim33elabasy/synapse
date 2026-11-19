# Domain contract: Setup Wizard

Pure Dart in `lib/features/setup/domain/` and `lib/features/catalog/domain/`. These classes have no Flutter, PowerSync or
Supabase imports.

## `SetupPage` (changed)

The pages, in order: `identity, branches, specialties, prices, doctors, bookingStyle, money, staff, finish`.

- `required`: true for every page except `staff` and `finish`.
- `hasDefault`: true for `identity` (country block), `bookingStyle` and `money`.
- **Old saved names:** `basics → identity`, `work → bookingStyle`. A PC upgraded mid-setup resumes on the right page.

## `SetupAccess` (changed)

| Page | Needs |
|---|---|
| identity, branches, money | `settings.clinic` |
| specialties, prices | `catalog.manage` |
| doctors | `doctors.manage` |
| bookingStyle | `booking.settings` or `settings.clinic` |
| staff | `staff.manage` |
| finish | always shown |

## `SetupStatus` (changed)

- **New inputs:**
  - `ClinicKind? kind`;
  - `Set<SetupPage> accepted` (from the clinic, R1);
  - `DateTime? finishedAt`;
  - `int activeBranches`, `int branchesWithoutCode`;
  - `int departmentsNeedingStyle`;
  - `int methodsWithoutDestination`;
  - `int deskMembers` (non-owner members who can book or manage the queue).
- **Removed:** `confirmed` and `dismissed` from the clinic status. `dismissed` stays a PC value read beside it.
- `isPageDone(p)` follows data-model §1.
- `missing(pages)` returns the required pages that are not done, in order.
- `firstMissing(pages)` returns `missing.first`, or `finish`.
- `reviewMode` is `finishedAt != null`.

## `ClinicKind` and `ClinicRecipe` (new)

- **`ClinicKind`:** `solo, polyclinic, dental, sessions, withCashier, charity, other`. The wire names are in
  [recipe-cases.json](recipe-cases.json).
- **`ClinicRecipe.of(ClinicKind?)`** gives an immutable value with:
  - `feeDue`, `collector`, `policy`, `slotMinutes?`, `periodMax?`, `periods`, `workMode`, `followUp`,
    `printSlipOnArrival`;
  - `staffFor({required int branches, required int doctors})` → `List<StaffSuggestion>`.
- **`Recommended<T>.pick(saved: T?, recipe: T)`** gives `(value, isRecommended)`. A saved value always wins.

All cases in `recipe-cases.json` must pass.

## `PresetMerge` (changed)

`plan(preset, existing)` → `PresetPlan`:
- `departmentsToAdd`;
- `servicesToAdd`;
- `diagnosesToAdd` (new);
- `toTurnOff` (new, for unticks);
- `usedKept` (new, the items that are used and are only turned off, with counts for the message).

Re-running with the same selection gives an empty plan (no duplicates).

## `BulkChangePlan` (changed)

- **`setAll(services, price, step)`:**
  - every service in the group gets `price`, rounded by `step`;
  - unpriced services are included;
  - `price` must be > 0.
- **The percentage path:** unchanged.

## `BranchRules` (new, the Dart copy of the server checks)

- `suggestCode(name, takenCodes)`: the first 2–4 Latin letters from a transliteration table for Arabic names, plus a
  digit-free fallback (`BR`, `BRA`, …). Never a code in `takenCodes`.
- `validate(name, code, phone, address)` → `ValidationFailure?`, with the same limits as the server.
- `canChangeCode(lockedAt)`.
- `canTurnOff(activeCount)`.

## Use cases (new)

| Use case | Calls |
|---|---|
| `SaveClinicIdentityUsecase` | Local writes to `organizations` (name), `brand` (phone, address, name_en) and `set_clinic_rules` (WhatsApp, clock) |
| `SetClinicKindUsecase` | `set_clinic_rules` with `setup.kind` |
| `AcceptSetupDefaultUsecase` | `set_clinic_rules` with `setup.accepted` |
| `FinishSetupUsecase` | `set_clinic_rules` with `setup.finished` |
| `ManageBranchUsecase` | The `manage_branch` RPC (online) |
| `WatchBranchesWithDevicesUsecase` | A local live query over branches and devices |
| `SetDoctorPriceUsecase` | `merge_row` on `item_prices` with `doctor_id` |
| `SetBookingStyleUsecase` | `set_booking_policy` key `policy` at department or doctor level |
| `SetMethodDestinationUsecase` | `merge_row` on `payment_methods.dest_account_id` |
| `WatchStaffReadinessUsecase` | The `staff_readiness` RPC, with the cached fallback |
| `StartPracticeUsecase` / `StopPracticeUsecase` | `PracticeSandbox` (core) |
