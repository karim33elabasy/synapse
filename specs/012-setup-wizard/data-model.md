# Data model: Setup Wizard

Only what this slice adds or changes. Everything else (catalog items, item prices, doctors, schedules, booking policy
settings, payment methods, cash accounts, members, roles) is reused as it is. Decisions are in
[research.md](research.md) R1–R12.

## 1. Clinic setup progress (`organizations.settings.setup`)

A JSON object inside the existing synced `organizations.settings`, written only through `set_clinic_rules()`. The
server validates the keys and types.

| Key | Type | Meaning |
|---|---|---|
| `kind` | text, one of `solo`, `polyclinic`, `dental`, `sessions`, `with_cashier`, `charity`, `other` | The answer to "What kind of clinic is this?" (R3). It sets pre-selected answers only. |
| `accepted` | text[] of page names | Pages whose recommended default was accepted with Next (`booking_style`, `money`, `identity` country block) |
| `finished_at` | timestamptz text or null | The guide is finished. It opens in review mode. |
| `finished_by` | member uuid or null | Who pressed "Start for real" or "Finish without practice" |

**Validation (server and Dart):**
- `kind` must be in the list.
- `accepted` holds known page names only, with no duplicates.
- `finished_at` cannot be cleared once set (the server ignores a null over a value).

**Kept on the PC (`device_settings`, unchanged mechanism):**
- `setup_page`: the page this person was on.
- `setup_dismissed`: "Skip for now" on this PC. It is cleared when `finished_at` arrives.

### Derived page state (`SetupStatus`, Dart only)

| Page | Done when |
|---|---|
| identity | `organizations.name` set, `brand.phone` set, and country and time saved (`settings.clock`) or accepted |
| branches | at least one active branch, and every active branch has a code. A single-branch clinic is done at once. |
| specialties | at least one active department with at least one active service |
| prices | active services > 0, and none with a null clinic price |
| doctors | at least one active doctor, and every active doctor has a period in at least one branch |
| booking_style | `booking_style` accepted, or a `policy` row exists at department or doctor level for every department that has doctors |
| money | `settings.money` saved, or `money` accepted, and every active non-cash method has a destination |
| staff | optional: at least one non-owner member who can work the desk (`appointments.manage` or `queue.manage`) |
| finish | `finished_at` set |

The pages stay `required` except staff (optional, warns) and finish (the end).

## 2. Branches (changed)

`public.branches` gains:

| Column | Type | Rule |
|---|---|---|
| `address` | text null | Up to 200 characters |
| `phone` | text null | E.164-ish, 8–15 digits, same check as the clinic phone |
| `code_locked_at` | timestamptz null | Set by trigger on the first numbered row in the branch, never cleared |

**State and rules (server, `manage_branch`):**
- `add`:
  - the name is 2–60 characters and the code is 2–4 Latin capitals, unique in the clinic;
  - the active branches must stay within `subscriptions.max_branches` (latest subscription; null = no limit);
  - writes the audit row `branch_added`.
- `edit`:
  - the name, address and phone can always change;
  - the code can change only while `code_locked_at` is null;
  - writes the audit row `branch_changed` with old and new.
- `set_active(false)`:
  - refused when it is the last active branch;
  - doctors, bookings and devices stay as they are;
  - writes the audit row `branch_turned_off`.
- `set_active(true)`: rechecks the licence count.

**Sync:** add `address`, `phone` and `code_locked_at` to the `branches` select in `powersync/sync-config.yaml`, and
`last_seen_at` to `devices`.

## 3. Licence branch limit (changed)

`public.subscriptions.max_branches int null check (max_branches is null or max_branches >= 1)`. Set by the platform
admin in the admin console (one new field on the subscription form). Null means no limit.

## 4. Specialty presets (asset, version 2)

`assets/presets/clinic_catalog.json`:

- `version: 2`.
- Each specialty gains `diagnoses: [{key, names: {ar, en}}]`, 20–40 per specialty.
- New specialty `cardiology` (services and diagnoses).
- Special entry `other` with no services: the owner types the department name.

**Merge rules (`PresetMerge`, Dart):**
- An item is identified by `preset_key`. Ticking again never duplicates it.
- A diagnosis is written as `catalog_items(kind='diagnosis', department_id = the specialty's department, preset_key)`.
- Unticking a specialty:
  - items with no booking, visit item or invoice line are turned off (`is_active = 0`);
  - used items are kept and turned off, with the plain reason shown;
  - the department is turned off only if it has no active doctor.

## 5. Payment destinations (changed)

| Table | Column | Type | Rule |
|---|---|---|---|
| `payment_methods` | `dest_account_id` | uuid null, FK `(dest_account_id, org_id) → cash_accounts` | Must be null when `kind = 'cash'` (the drawer of the collecting PC). Required for the money page to be done when `kind <> 'cash'`. |
| `payments` | `account_id` | uuid null, FK `→ cash_accounts` | **Snapshot** written by the device at collection: the method's `dest_account_id`, or null for cash. Insert-only, like the rest of the row. |

**View:** `account_money` (org, account, day, total) sums `payments.amount_minor` by `account_id`, excluding cash.
Cash stays in the cash day by `cash_day_id` (unchanged).

`merge_row` accepts `dest_account_id` on payment methods (`settings.clinic`). The payment insert path accepts
`account_id` only when it equals the method's current destination, or the destination it had within the last 24
hours. Otherwise it keeps the row and writes a `review_flags` row (Principle III: never refuse a money row).

## 6. Role presets (data)

Two presets are added to the preset list used by `create_clinic`. Existing clinics get them by migration (insert if
missing by `key`):

| Key | Name (ar / en) | Permissions |
|---|---|---|
| `room_assistant` | مساعد/ة غرفة الكشف / Room assistant | `patients.view`, `patients.create`, `queue.manage`, `visits.record` |
| `cashier` | خزنة / Cashier | `patients.view`, `billing.collect`, `cash.manage` |

Limits: `cashier` gets the same `max_discount_pct` as receptionist (10 %). `room_assistant` has no money limits because
it has no money permission. Both are `is_system = false`, so the owner can edit them.

## 7. Staff readiness (read model)

`staff_readiness()` returns `{member_id, ready boolean, first_device_at timestamptz null}` for every active member of
the caller's clinic.

- **Ready:** `must_change_password = false` and at least one `member_devices` row.
- **Permission:** `staff.manage`.
- **Cache:** the result is kept in `device_settings` (`staff_readiness_cache` with its time) for offline display.

## 8. Practice sandbox (device only)

No synced data. On the PC:

| Item | Where | Meaning |
|---|---|---|
| `practice.db` | Next to the real database file | An encrypted copy, made at "Practice" and deleted at "Stop" or "Start for real" |
| `practice_mode` | Process memory (the `AppScope` flag), never persisted | True while the app runs on the copy |
| `practice_started_at` | `device_settings` of the **real** database | Lets a crash during practice delete a leftover `practice.db` at the next start |

**States:**
1. Real → (Practice) → Copying → Practice.
2. Practice → (Stop practice) → Real.
3. Practice → (Start for real) → Real, with `settings.setup.finished_at` written on the real database.
4. App killed during practice → the next start opens Real and deletes the file.

In practice mode:
- sync is never connected;
- the alerts, the voice and the printer read the flag (the watermark);
- the setup guide shows the step hints instead of its pages.
