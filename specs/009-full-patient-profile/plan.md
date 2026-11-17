# Implementation Plan: Full patient profile

**Branch**: `009-full-patient-profile` | **Date**: 2026-11-17 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/009-full-patient-profile/spec.md`

## Summary

Today a patient is a name, a phone and a few notes. This slice turns the record into the full profile that a
receptionist in Cairo, Riyadh, Dubai, Kuwait or Amman needs. It covers:

- **US1:** families on one phone, and a guardian for each child;
- **US2:** medical alerts at every step of reception;
- **US3:** a safe merge of duplicate records;
- **US4:** one timeline across branches;
- **US5:** national ID, payer, flags and consent per channel.

Each country's conventions are **data**: one table of country profiles, chosen and tuned in Settings.

The **key choices** (the full reasons are in [research.md](research.md)):

- **R1 · Country conventions are data, picked in Settings.**
  - `contracts/country-profiles.json` holds EG, SA, AE, KW, JO and a generic XX. Each profile gives the ID label,
    pattern, checksum, dial code, trunk prefix, mobile pattern, currency, Hijri default and payer kinds.
  - The Dart file is generated from the JSON, and `--check` fails CI on any drift. SQL reads the same values
    through `_country_profile()`.
  - The country comes from the existing `settings.country`. The clinic tunes `settings.patients` on top of it:
    adult age, ID label, ID check (strict / loose / off), Hijri, payer kinds, pregnancy recheck and "heard from".
- **R2 · Egyptian national ID: decode, don't over-validate.**
  - The ID gives birth date, gender and governorate, and fills empty fields.
  - The 14th digit is not checked, because its algorithm is not published.
- **R3 · National ID is stored once and normalised.**
  - Arabic-Indic digits, spaces and dashes are folded away before saving.
  - A duplicate ID only warns, because family members sometimes give the same card.
- **R4 · Phones across countries.**
  - Numbers are stored in E.164.
  - Search also matches the local trunk forms (`010…`, `050…`), and SQL and Dart share 12 test rows.
  - An expat's foreign number is kept as typed, with its own country code.
- **R5 · Family.** The existing `family_id` stays, and each member gets a `family_role` from a fixed list of 11.
  Totals per currency come from slice 005 balances.
- **R6 · Guardian.** Either a link to another patient or a free name, phone and relation. A missing guardian is a
  yellow chip and never blocks.
- **R7 · Alert details are gated; the marker is not.**
  - `contact_alerts` syncs only to members with `patients.alerts.view`, through a separate PowerSync stream.
  - `contacts.alert_kinds` is kept by a trigger and syncs to everyone, so every desk sees that an alert exists.
  - Audit rows carry no alert text.
- **R8 · Payers and flags are clinic catalogues.**
  - Payers are names and kinds only: insurance, company, syndicate or government. Claims come in slice 016.
  - Flags are seeded with VIP, Often late and Prefers Arabic. A flag on a patient has a deterministic id, so two PCs
    that add the same flag make one row.
- **R9 · Consent follows the address.**
  - `channel_consents` is keyed by channel and address, so a refusal on a shared phone covers the whole family.
  - `consent_changes` keeps the history and is insert-only.
- **R10 · Merge.**
  - A merge is an insert-only `contact_merges` row, applied once on the server by `merge_contacts`.
  - Its id is `uuid_v5('merge'‖least‖greatest)` and the older `(created_at, id)` survives, so two offline PCs
    agree.
  - The merged record keeps a pointer (`merged_into_id`), and every read resolves the root in at most 8 hops.
  - Money and visit rows are **never rewritten**: they are read through the root set.
- **R11 · Timeline.** A local read model over the existing tables, newest first, keyset-paged in pages of 40, with
  filters by group and branch.
- **R12 · Audit.** Every profile change writes `audit_log` through the existing checks, which are widened in
  migration 8.
- **R13 · Hijri dates.** An optional second Umm al-Qura line from the `hijri` package, on by default for SA.
  Storage stays Gregorian.
- **R14 · Receptionist UX.** Registration stays name and phone only, everything else is optional, and the profile
  has three zones.
  - **Shortcuts:** F2 edits; Ctrl+Shift+A adds an alert; Alt+1…5 open the tabs.
  - **No modal on the main path.** Merge is the only flow that asks for a typed confirmation.
- **R15 · Migrations, sync and tests.**
  - There are 12 migrations, and two of them are exact-replace patches.
  - Seven tables join the publication.
  - pgTAP and Dart share the case files `national-id-cases.json` and `merge-cases.json`.

## Technical Context

**Language/Version**:
- Dart 3.12+ and Flutter 3.44+ (Windows desktop).
- SQL on Postgres 17 (Supabase).

**Primary Dependencies**:
- flutter_bloc, get_it, dartz (`Either<Failure, T>`), go_router and easy_localization.
- powersync with SQLCipher.
- `phone_numbers_parser` and `uuid`, which the app already uses.
- **New:** `hijri` (Umm al-Qura conversion, pure Dart, MIT).
- Supabase: RLS, pgTAP and `uuid-ossp` (`uuid_generate_v5`, in schema `extensions`).

**Storage**:
- Server:
  - `contacts` gains 11 columns.
  - New tables: `contact_alerts`, `payers`, `patient_flags`, `contact_flags`, `channel_consents`,
    `consent_changes` and `contact_merges`.
  - `settings.patients` is added under the existing clinic settings.
- PC: the same tables through sync. The timeline is a query, not a table.

**Testing**:
- Dart unit tests:
  - `NationalIdCheck` over the shared case file;
  - `EgyptianId`;
  - `PhoneUtil.localForms` (12 shared rows);
  - `DeterministicId.global` and `MergeRule` over `merge-cases.json`;
  - every rule in domain-contract §2.
- Bloc tests for the profile, merge and settings cubits.
- Widget tests: the alert strip (gated and not), the family panel, the merge steps and the settings page, in
  Arabic and English.
- pgTAP: `supabase/tests/patient_profile.test.sql`, about 60 checks (server-contract §11).

**Target Platform**: Windows 10/11 desktop PCs in clinics. The server is Supabase (dev project
`cusbnavrvygblecvqlcj`).

**Project Type**: An offline-first desktop app with a Supabase backend.

**Performance Goals**:
- Registering a family member takes under 20 s (SC-001).
- A merge takes under 1 minute (SC-003).
- A 500-entry timeline opens in under 1 s (SC-006), using keyset paging and the existing indexes on
  `(contact_id, created_at)`.
- The root set query costs at most 8 indexed hops.

**Constraints**:
- Fully offline, including merges.
- No money row is ever changed.
- Arabic (Egypt, Saudi and generic wording) and English, with Western digits.
- Read-only licence states (slice 008) apply to every new write.
- Personal data laws: Egypt Law 151/2020, Saudi PDPL and UAE PDPL.

**Scale/Scope**:
- Up to 2,000 clinics, up to 200,000 patients each, and 1–5 branches.
- About 12 new or changed screens and parts, and 12 migrations.
- Five country profiles plus the generic one.

## Constitution Check

*GATE: passed before Phase 0 and re-checked after Phase 1 (below).*

| # | Principle | How this plan meets it | Status |
|---|-----------|------------------------|--------|
| I | Runnable vertical slices | Each story ships end to end (rule → server → sync → screen). US1 alone (family and guardian) is a working MVP. | ✅ |
| II | Offline-first | Every action, including a merge, works offline. A merge applies locally at once and on the server once, with the same result whichever PC syncs first (R10, SC-005). | ✅ |
| III | Money is append-only | A merge never rewrites invoices or payments. Balances are read through the root set, so the totals add up exactly (SC-003). | ✅ |
| IV | The database is the authority | `merge_contact`, `merge_row` and `merge_contacts` re-check permissions, the org, the licence, the ID shape, pregnancy for female patients only, and open tickets. The alert stream is filtered by permission on the server. | ✅ |
| V | Nothing is lost | A merged record stays, with a pointer. Alerts, flags and refusals from both records are kept. Consent history is insert-only. Refused uploads go to "Needs attention" with a reason. | ✅ |
| VI | Reception UX contract | Registration is still name and phone only. The guardian and ID checks warn and never block, unless the clinic picks strict. No modal sits on the main path. Every action has a keyboard shortcut. | ✅ |
| VII | Arabic and English | Strings in en, ar and ar_SA. The ID label follows the country. Hijri is an extra line. Digits stay Western. | ✅ |
| VIII | Clean architecture | `features/patients` keeps domain ← data ← presentation. Country profiles live in `lib/core/region`. The domain layer has no Flutter and no PowerSync. | ✅ |
| IX | Generic core, vertical presets | Country profiles, payers, flags and consent are generic. Only the alert kinds are clinical, and they live in `features/patients`. | ✅ |
| X | Tests | Two shared case files drive both the Dart and the pgTAP tests. There are rule, bloc and widget tests for every story. | ✅ |
| XI | Scope discipline | No insurance claims (slice 016), no undo of a merge, no ID card scanning, and no sending of messages (consent is recorded only). | ✅ |
| XII | Phase 2 guard rails | Country profiles are keyed, so adding a country is a new JSON entry. Payers are ready for slice 016 claims. Merges keep the full record for a later audit view. | ✅ |
| XIII | Premium, consistent design | Uses `AppAlertStrip`, `AppPageHeader`, `AppDialog`, chips and the design tokens. The merge preview and the settings page follow `docs/DESIGN_SYSTEM.md`. | ✅ |

There are no violations, so Complexity Tracking stays empty.

### Re-check after design

- The data model adds 7 tables, each with RLS, an org scope and the licence guard.
- No money table changes.
- `contact_alerts` is the only table with a permission-filtered stream.
- **Gate result:** ✅. Nothing changed from the table above.

## Decisions taken for the owner

The spec left these open. They follow the defaults in research.md. Each can be changed before `/speckit-tasks`.

1. **The older record survives a merge.** This is fixed, not a choice made in the dialog, so two offline PCs always
   agree. Staff pick, field by field, which values to keep.
2. **There is no undo of a merge.** The preview, the counts and the typed MERGE / «دمج» are the safety. The merged
   record stays readable through its old number.
3. **Adult age is 18 by default**, and a clinic can set 15–21 (Egyptian and Saudi practice differ).
4. **The pregnancy recheck comes after 10 months** by default, and a clinic can set 6–12.
5. **Payers are names only** until slice 016, which adds claims and pricing.
6. **The country is a clinic setting, not a per-branch one.** A clinic with branches in two countries is out of
   scope.
7. **Strict ID checking is the default where the country has a real rule** (EG, SA, AE, KW). It is loose (warn only)
   for JO and the generic XX profile, whose IDs have no public check.

## Scenarios for clinics in Egypt and the Arab countries

| # | Scenario | What happens | Covered by |
|---|----------|--------------|------------|
| S1 | **Egyptian national ID** typed by the receptionist. | Birth date, gender and governorate fill in. A born-abroad ID (governorate 88) is accepted. A bad date or governorate warns or blocks, per the clinic's mode. | national-id cases `EG*`, Q10 |
| S2 | **Arabic-Indic digits** (٢٩٠…) from an Arabic keyboard, or spaces as printed on the card. | Normalised before checking and saving. | cases 4, 5, 15, 20 |
| S3 | **Saudi clinic**: citizen ID (1…) or Iqama (2…). | One field, labelled «الهوية / الإقامة», with a Luhn check. Hijri is on by default. | cases `SA*`, Q11 |
| S4 | **UAE, Kuwait and Jordan IDs.** | Emirates ID (784…, Luhn), Kuwaiti Civil ID (mod 11) and Jordanian national number. Each is labelled the local way. | cases `AE*`, `KW*`, `JO*` |
| S5 | **An expat patient** (an Egyptian in Riyadh, a Syrian in Cairo). | The ID can stay empty, or use the generic shape in off mode. A foreign phone keeps its own country code. | R4, `phone_forms_test` |
| S6 | **A family sharing one phone** (mother, children, grandmother). | The phone match offers "Same family". Each member keeps a role. One WhatsApp refusal covers all of them. | Q1, Q12 |
| S7 | **Divorced parents.** The guardian is not on the shared phone. | A free-typed guardian with a name, phone and relation, and no link needed. | Q2 |
| S8 | **Syndicate or company coverage** (Doctors', Engineers' and Lawyers' syndicates in Egypt, and companies in the Gulf). | A payer of kind syndicate or company with a member number. It shows in the header and on the slip. | Q12 |
| S9 | **Duplicates from two branches**, merged offline on two PCs in opposite directions. | The same merge id and the same survivor. The server applies it once and the second call returns `already`. | merge cases, pgTAP 8, Q8 |
| S10 | **A merge while the patient is in today's queue.** | Blocked with "Finish or remove today's queue ticket first". It clears once the ticket ends. | Q8 |
| S11 | **A multi-branch timeline.** | Entries from every branch, each with its branch name. The header shows the branch where the patient was first seen. | Q9 |
| S12 | **Privacy** (Law 151/2020, PDPL). A nurse or assistant without the permission. | Sees "Allergy" but not the details. The details never reach that PC. The audit log stores no alert text. | Q4, Q6, pgTAP 5 |
| S13 | **Pregnancy** recorded once and forgotten. | Asked again after the recheck period. Can only be added for a female patient, and the server enforces it. | Q5 |
| S14 | **Wording by country** (Ramadan season, Saudi vs Egyptian Arabic). | `ar_SA` strings where the words differ (for example «الإقامة», «جوال» for «موبايل»). The digits and layout are the same. | ui-contract §11 |
| S15 | **Read-only licence** (slice 008). | The profile stays fully readable and exportable, and every change is refused. | Q14 |

## Project Structure

### Documentation (this feature)

```text
specs/009-full-patient-profile/
├── spec.md
├── plan.md                    # this file
├── research.md                # R1–R15
├── data-model.md              # §1–13
├── quickstart.md              # Q1–Q14
├── supabase-steps.md
├── contracts/
│   ├── country-profiles.json  # source of truth for the country rules
│   ├── national-id-cases.json # shared by Dart and pgTAP
│   ├── merge-cases.json       # uuid_v5 pairs, survivor and blocker cases
│   ├── server-contract.md
│   ├── domain-contract.md
│   └── ui-contract.md
└── checklists/requirements.md
```

### Source Code (repository root)

```text
supabase/
├── migrations/
│   ├── 20261120100000_patient_helpers.sql          # _uuid_v5, _country_profile, _contact_root
│   ├── 20261120100100_contacts_profile_columns.sql # 11 columns, checks, indexes
│   ├── 20261120100200_payers_flags.sql             # payers, patient_flags, contact_flags, seed
│   ├── 20261120100300_contact_alerts.sql           # table, RLS, alert_kinds trigger
│   ├── 20261120100400_channel_consents.sql         # channel_consents, consent_changes
│   ├── 20261120100500_contact_merges.sql           # insert-only request table
│   ├── 20261120100600_patient_permissions.sql      # patients.alerts.view, patients.merge
│   ├── 20261120100700_patient_audit_checks.sql     # widen audit checks
│   ├── 20261120100800_merge_contact_profile.sql    # exact-replace patch
│   ├── 20261120100900_merge_row_profile.sql        # exact-replace: merge_row + set_clinic_rules
│   ├── 20261120101000_merge_contacts.sql           # merge RPC
│   └── 20261120101100_patient_profile_sync.sql     # publication + contact_search_text
└── tests/patient_profile.test.sql

powersync/sync-config.yaml                           # wider contacts, 6 clinic queries, alerts stream

tool/gen_country_profiles.dart                       # JSON → country_profiles.g.dart (--check)

lib/core/region/
├── country_profile.dart        # CountryProfile, NationalIdRule
├── country_profiles.g.dart     # generated
├── national_id_check.dart      # NationalIdCheck, NationalIdResult, EgyptianId
└── patient_rules.dart          # settings.patients, joined into ClinicRules
lib/core/utils/phone_util.dart                       # clinicRegion from profile, localForms
lib/core/utils/deterministic_id.dart                 # + global(key)
lib/core/utils/app_date_formatter.dart               # + withHijri
lib/core/db/tables.dart                              # 7 tables, 11 columns
lib/core/sync/data/upload_classifier.dart            # routes, mergeContacts
lib/core/sync/data/upload_remote.dart                # rpc('merge_contacts')

lib/features/patients/
├── domain/
│   ├── entities/               # PatientEntity+, FamilyMember, PatientAlert, Payer, PatientFlag,
│   │                           #   ChannelConsent, MergeRequest, TimelineEntry
│   ├── rules/                  # AgeRule, GuardianRule, FamilyRule, AlertRule, ConsentRule, MergeRule …
│   └── usecases/               # domain-contract §4
├── data/
│   ├── datasources/            # contact_roots_sql.dart, timeline_sql.dart, …
│   └── repo/
└── presentation/
    ├── patient_profile_screen.dart   # three zones
    ├── manager/                      # profile, merge, timeline cubits
    └── widgets/                      # alert strip, family panel, guardian chip, payer/flags,
                                      #   consent, national ID field, timeline, merge steps
lib/features/settings/presentation/
├── patient_rules_page.dart          # Country & patient rules
├── payers_page.dart
└── flags_page.dart
lib/core/strings/patient_strings.dart                # en, ar, ar_SA

test/core/region/national_id_cases_test.dart
test/core/utils/phone_forms_test.dart
test/core/utils/deterministic_id_test.dart
test/features/patients/...                           # rules, merge cases, cubits, widgets
```

**Structure decision.** The country rules are generic platform behaviour, so they live in `lib/core/region` next
to `ClinicRules` (Principle IX). Everything about patients stays in `lib/features/patients`. Settings pages sit in
`features/settings`.

## Build order

1. **Country rules** (all stories):
   - `country-profiles.json`, the generator and `--check`;
   - `NationalIdCheck` and `EgyptianId` against the case file;
   - `PatientRules`;
   - `PhoneUtil.localForms`.
2. **Server foundation:**
   - migrations 1–8;
   - pgTAP groups 1–7 and 11;
   - `DeterministicId.global` checked against `_uuid_v5`.
3. **Server patches:**
   - migrations 9–11;
   - pgTAP groups 4, 8 and 9.
4. **Sync:**
   - migration 12;
   - `sync-config.yaml`;
   - `tables.dart`;
   - the upload routes and error mapping;
   - a check that the alert stream is filtered.
5. **US1** family and guardian. **This is the MVP checkpoint.**
6. **US2** alerts: the strip at the six places and the printed slip.
7. **US3** merge: the rules, the root set reads, the 3-step dialog and the local apply.
8. **US4** timeline.
9. **US5:** details, national ID, payer, flags and consent, plus the Settings pages.
10. **Polish:**
    - Arabic at 1280 px;
    - the `ar_SA` strings;
    - a "Slice 009" section in `docs/SUPABASE.md`;
    - the quickstart on the dev project;
    - the full test suite, once.

## Complexity Tracking

No constitution violations.
