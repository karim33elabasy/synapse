# Implementation Plan: Setup Wizard

**Branch**: `claude/magical-bohr-1puzrr` (spec dir `012-setup-wizard`) | **Date**: 2026-11-19 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/012-setup-wizard/spec.md`, plus the planning brief: "make sure it suits all
polyclinics in Egypt, so it should be customizable, and check the patient and staff flow very well according to
different clinics' situations".

## Summary

Slice 012 is **not a green field**. The beta rounds built a setup guide with eight pages, an auto-open and a bar above
every screen, plus specialty presets, bulk price changes, branch prices and the four-level booking policies.
[research.md](research.md) §0 maps every requirement to the code: 7 done, 15 partial, 9 missing.

This plan **keeps what works and fills the gaps**:

- **Progress belongs to the clinic** (R1), so the guide resumes on any PC, and it ends with a real "finished" state
  and a review mode (R13).
- **Nine pages** in the Master Plan order (R2). There are three new pages: Clinic identity, Branches and PCs, and How
  doctors take patients. The old "How does your clinic work?" page is split into the pages where its questions belong.
- **Owner-managed branches** with a licence count, a code lock and the PC list (R6).
- **Diagnoses in the specialty presets**, a cardiology preset, and "Other" (R5).
- **"Set all to…" and price exceptions** in one sheet (R8).
- **Per-department and per-doctor booking style** as picture cards, written to the existing policy tree (R7).
- **Where each payment method's money goes**, with a snapshot on every payment (R9).
- **Staff readiness** and a print slip (R10).
- **A practice run in a sandbox copy** of the local database, so practice can never touch real data, real numbers or
  other PCs, and "Start for real" works offline (R12).

**Customizable for every Egyptian clinic** (the brief) is handled by one new idea, the **clinic situation** (R3, R4):

- Page 1 ends with "What kind of clinic is this?". The choices are one doctor, polyclinic, dental centre, sessions
  (physio and laser), big centre with a cashier, charity clinic, or something else.
- The answer picks the **recommended** answer on every later page, using a recipe table in code:
  - when the patient pays;
  - who collects;
  - each department's booking style;
  - who records the visit;
  - the follow-up rule;
  - the arrival slip;
  - which staff roles to add.
- It never overwrites a saved value, and every value stays changeable on its page and in Settings.
- Two role presets are added so the staff flows of these situations work without hand-building roles: **room
  assistant** (no money) and **cashier** (money only) (R11).

Research §1 lists:

- the six situations and the ten flow axes;
- the patient-flow walk for each situation (quickstart Q10–Q15);
- the staff-flow checks for the assistant, the cashier, the branch manager and the doctor.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (stable); SQL (Postgres 17 on Supabase).

**Primary Dependencies**: flutter_bloc, get_it, dartz, equatable, go_router, easy_localization, powersync (SQLCipher),
supabase_flutter, file_picker (existing, for the logo), the existing receipt printer for the staff slip and the
practice watermark. **No new package.**

**Storage**: PowerSync local SQLite on each device; Supabase Postgres as the authority (RLS, `merge_row`,
`set_clinic_rules`, `set_booking_policy`, new `manage_branch`).

**Testing**: flutter_test, bloc_test and mocktail. One shared JSON case file (`contracts/recipe-cases.json`) for the
recipes. pgTAP for `manage_branch`, `staff_readiness` and the payment account flag. Per the standing instruction
("enough tests"), there are no new goldens and widget tests are kept to the minimum.

**Target Platform**: Windows desktop first. macOS, Android tablet and iOS are built from the same code.

**Project Type**: an offline-first desktop and tablet app with a Postgres backend.

**Performance Goals**:
- Each page opens from local data in under 200 ms.
- Ticking a specialty with 30 services and 40 diagnoses writes in under 1 s.
- Starting practice (database copy) takes under 5 s for a 50 MB database on a pilot PC.

**Constraints**:
- Offline for every page that writes clinic data. Online only for: logo upload, branch changes, staff accounts, and
  the readiness check (R15).
- One copy of every setting (FR-030).
- Practice data never reaches the real database (R12).

**Scale/Scope**:
- Up to 10 branches, 60 doctors, 15 departments and 600 services per clinic.
- 3 new guide pages, 4 changed pages, the practice mode, 1 asset update, 5 migrations and 1 admin console field.

## Constitution Check

*GATE: passes before Phase 0. Re-checked after Phase 1 design (below the table).*

| Principle | Result | How |
|---|---|---|
| I. Runnable vertical slices | PASS | Nine stories, each ending in a page the owner opens in the running app. Tasks will be grouped by story (identity, branches, specialties, …). |
| II. Offline-first | PASS | Pages read live local queries and write locally (`merge_row`, `set_clinic_rules`, `set_booking_policy`). The online-only steps are named and keep their input (R15). The offline test is quickstart Q16. |
| III. Money is append-only | PASS | `payments.account_id` is a snapshot written at insert, never updated. A mismatch is kept and flagged, never refused (R9). Practice money is never written to the real database (R12). |
| IV. Database is the authority | PASS | Branch rules (licence, code lock, last active) are in `manage_branch` and a trigger. `set_clinic_rules` validates `setup`. The new role presets are data. `docs/SUPABASE.md` is updated with each migration. |
| V. Nothing is lost | PASS | Branch changes and price changes write `audit_log` (price changes already do). Practice is thrown away by design, and nothing real is deleted. "Start for real" records who and when. |
| VI. Reception UX contract | PASS | One question per page, a recommended answer pre-selected, and Next says what is missing. The practice run trains the release acceptance test (SC-007). Plain words from the glossary, with the role descriptions in one line each. |
| VII. Arabic and English | PASS | All strings go through `tool/add_strings.py` (ar-EG, ar-EG-male, ar-SA, ar, en), and the situation-dependent wording ("your assistant", "your receptionists") is a separate key per situation. |
| VIII. Clean architecture | PASS with care | It stays in `features/setup`. The recipes and status are pure domain. Other features are used through their use cases. `setup_screen.dart` (865 lines) and `setup_work_page.dart` (423) are split, one file per page (see Complexity Tracking). |
| IX. Generic core | PASS | Situations are data, not branches in code. Specialty knowledge stays in the preset asset. No specialty-specific screen. |
| X. Tests | PASS | Shared `recipe-cases.json`. Domain tests for status, merge, bulk and branch rules. pgTAP for the new server functions. Offline test Q16. |
| XI. Scope discipline | PASS | Out of scope stays out: self-signup, data import (7.14), ICD, packages and treatment plans (017), the guided steps engine (013), message templates. Ideas go to `docs/backlog.md`. |
| XII. Phase 2 guard rails | PASS | No automatic messages. The WhatsApp number is only stored. |
| XIII. Premium design | PASS | `App*` widgets and tokens only. The picture cards are local SVG assets drawn in the design-system style. |

**Post-design re-check (after Phase 1)**: still PASS. Three notes:

- Complexity Tracking records the practice sandbox's new `AppScope` relaunch.
- The split of the two over-long files is recorded there too.
- The spec text about "server clean-up needs the internet" is updated, because practice no longer reaches the server
  (R12). This is an improvement, not a deviation.

## Project Structure

### Documentation (this feature)

```text
specs/012-setup-wizard/
├── spec.md              # the spec (2026-11-19)
├── plan.md              # this file
├── research.md          # Phase 0: gap map (§0), Egyptian clinic situations and flows (§1), decisions R1–R16
├── data-model.md        # Phase 1: setup progress, branches, presets v2, payment destinations, role presets, sandbox
├── quickstart.md        # Phase 1: runnable validation Q1–Q16 (Q10–Q15 = clinic situations)
├── supabase-steps.md    # migrations M1–M5, sync-config, owner's steps
├── contracts/
│   ├── server-contract.md   # set_clinic_rules.setup, manage_branch, staff_readiness, merge_row additions
│   ├── domain-contract.md   # SetupPage/Status/Access, ClinicKind/Recipe, PresetMerge, BulkChangePlan, BranchRules
│   ├── ui-contract.md       # the nine pages, practice mode, review mode, the bar
│   └── recipe-cases.json    # situation recipes and their test cases
├── checklists/requirements.md
└── tasks.md             # Phase 2 (/speckit-tasks, not created here)
```

### Source Code (repository root)

```text
lib/features/setup/
├── domain/
│   ├── setup_status.dart          (changed: nine pages, clinic progress, finished/review)
│   ├── clinic_kind.dart           (new)
│   ├── rules/clinic_recipes.dart  (new, reads the same values as recipe-cases.json)
│   ├── rules/branch_rules.dart    (new)
│   └── setup_usecases.dart        (+ SaveClinicIdentity, SetClinicKind, AcceptSetupDefault, FinishSetup,
│                                   ManageBranch, WatchBranchesWithDevices, WatchStaffReadiness,
│                                   StartPractice, StopPractice)
├── data/
│   ├── setup_datasource.dart      (changed: reads settings.setup, branches, devices, destinations, desk members)
│   ├── branch_remote.dart         (new: manage_branch RPC)
│   └── readiness_remote.dart      (new: staff_readiness RPC + cache)
└── presentation/
    ├── setup_screen.dart          (slimmed to the frame, stepper and routing)
    ├── pages/identity_page.dart, branches_page.dart, specialties_page.dart, prices_page.dart,
    │   doctors_page.dart, booking_style_page.dart, money_page.dart, staff_page.dart, ready_page.dart  (one file each)
    ├── practice/practice_bar.dart, practice_hints.dart  (new)
    ├── setup_banner.dart          (links to ?page=)
    └── setup_auto_open.dart       (respects finished_at; migrated-clinic prompt)
lib/core/app/app_scope.dart        (new: relaunch on the real or practice database)
lib/core/db/practice_sandbox.dart  (new: copy with sqlcipher_export, open disconnected, delete, crash cleanup)
lib/features/catalog/              presets v2 (diagnoses, cardiology, other), PresetMerge untick, setAll,
                                   SetDoctorPriceUsecase, exceptions sheet
lib/features/settings/             method destination in Money; role descriptions; print slip; search entries
lib/features/billing/, cash/       payments.account_id snapshot at collection; account totals view
lib/features/sign_in/              practice-data notice text aligned with the sandbox wording
assets/presets/clinic_catalog.json (v2) · assets/images/booking_styles/*.svg · assets/images/clinic_kinds/*.svg
supabase/migrations/20261130*      (see supabase-steps.md)
powersync/sync-config.yaml         branches, devices, payment_methods, payments columns
admin console                      "Branches allowed" field
test/features/setup/, test/features/catalog/, supabase/tests/012_*.sql
```

**Structure Decision**: extend `features/setup` and give each page its own file. Reuse the catalog, doctors, booking
policy, money and staff features through their use cases (FR-030). The practice sandbox is a core service, because it
swaps the database under every feature.

## Phasing for implementation (one story at a time, app running after each)

| Order | Story | Main gaps closed (FR) | Server steps |
|---|---|---|---|
| 1 | US1 One guided session (frame, nine pages wired, clinic progress, review mode, bar to page) | 001–007, 031 | M5 `set_clinic_rules.setup` |
| 2 | US2 Clinic identity + situation question | 008, 009, R3/R4 | — |
| 3 | US3 Branches and PCs | 010–012 | M1 branches owner + licence + code lock |
| 4 | US4 Specialties with diagnoses | 013, 014 | — (asset v2) |
| 5 | US5 Prices: set all, exceptions | 015, 016 | — |
| 6 | US6 Booking style per department and doctor (+ work mode, follow-up moved here) | 017–019 | — |
| 7 | US7 Payments and destinations | 020 | M2 payment destinations |
| 8 | US8 Staff readiness, role presets, slip | 021, 022 | M3 role presets, M4 staff_readiness |
| 9 | US9 Practice sandbox and Start for real | 023–027 | — |
| 10 | Clinic situation walks Q10–Q15 and the offline test Q16 | 028–030, SC-001…007 | — |

US2 comes right after US1 because the situation answer drives the recommended values on every later page. Building it
early means each later page is built with its recipe value from the start.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| A new `AppScope` that rebuilds the service locator to run on a practice copy of the database | It is the only way practice can use the real screens without any practice row reaching real totals, numbering, the server or other PCs (FR-025/026, SC-004). | An `is_practice` flag on 12 synced tables would touch every money query, and would need deleting insert-only money rows (Principle III). A hidden practice branch still mixes numbering and totals. |
| `setup_screen.dart` (865 lines) and `setup_work_page.dart` (423 lines) are over the 300-line limit today | Built in the beta rounds. | This slice splits them into one file per page as part of US1. It is not a new exception. |
| Branches stay server-written (RPC), not `merge_row` | Branch code uniqueness, the licence count and the code lock must be checked at once. Two offline PCs could otherwise pick the same code. | Branch changes are rare and done by the owner, and "Needs the internet" with the input kept is acceptable (FR-029 lists it). |
