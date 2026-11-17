# Domain contract: Full patient profile (slice 009)

Code lives in `lib/features/patients/` (domain, data, presentation) and `lib/core/region/` (country profiles),
following the layering of slices 001–008. The domain layer imports no Flutter and no PowerSync. Every rule is pure
and takes its time and rows as arguments; `today` comes from `ClinicTime`.

## 1. Country profiles and patient rules (`lib/core/region/`)

| Type | Contract |
|---|---|
| `CountryProfile` | Generated const from `contracts/country-profiles.json` by `tool/gen_country_profiles.dart` into `country_profiles.g.dart`. Fields: `code, dial, trunkPrefix, mobilePattern, nationalId (NationalIdRule), hijriDefault, payerKindsDefault, adultAgeDefault, currency`. `CountryProfile.of(code)` returns the profile or `XX` with that code's dial prefix (from `phone_numbers_parser`). `--check` fails CI when the generated file differs from the JSON. |
| `NationalIdRule` | `label {ar,en}, length?, pattern, checksum (none, luhn, kw_mod11), derives (none, eg)`. |
| `NationalIdCheck.check(raw, rule, mode)` | Normalises (Western digits, strip spaces/dashes, upper case) and returns `NationalIdResult` (sealed: `empty`, `ok(normalised, derived?)`, `badShape`, `badChecksum`, `badDate`, `badPlace`). `mode` = strict / loose / off decides only whether the form blocks (strict) or warns (loose). Must match **every** case in `national-id-cases.json` via `test/core/region/national_id_cases_test.dart`. |
| `EgyptianId.decode(digits)` | `{birthDate, gender, governorate}` or null. Century `2` → 1900s, `3` → 2000s; governorate in `01–04, 11–19, 21–35, 88`; 13th digit odd = male. The 14th digit is not checked (research R2). |
| `PatientRules` | From `settings.patients` merged over the profile defaults: `adultAge, nationalIdLabel, nationalIdCheck, hijri, payerKinds, pregnancyRecheckMonths, heardFrom`. Added to `ClinicRules` as `patients`. `PatientRules.validate(map)` mirrors `set_clinic_rules` (same ranges, same unknown-key refusal). |
| `PhoneUtil` (changed) | `clinicRegion` comes from the profile. `localForms(e164)` returns the trunk forms used by search (same output as SQL `contact_search_text`; 12 shared rows in `test/core/utils/phone_forms_test.dart`). |
| `DeterministicId.global(key)` (new) | `Uuid().v5(DeterministicId.namespace, key)` with namespace `7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009`; must equal SQL `_uuid_v5(key)` for the pairs in `merge-cases.json`. The existing `of(orgId, key)` stays for flags and consents. |
| `AppDateFormatter.withHijri(date, locale)` | Gregorian line plus an Umm al-Qura line (package `hijri`) when `PatientRules.hijri`. Western digits in both. |

## 2. Rules (pure, unit-tested)

| Rule | Contract |
|---|---|
| `AgeRule.isChild(birthDate, estimatedAge, adultAge, today)` | true when age < `adultAge`. Unknown age → false (no prompt). |
| `GuardianRule.missing(patient, rules, today)` | `isChild` and no `guardianContactId` and no `guardianName`. Drives the yellow chip; never blocks. |
| `FamilyRule.join(a, b)` | Returns the `familyId` both take: `a.familyId ?? b.familyId ?? a.id`. Two different existing families → `FamilyConflict` (staff choose which family; the other member leaves theirs). |
| `FamilyTotals.of(balances)` | `{owed, credit}` summed per currency from each member's slice-005 balance. |
| `AlertRule.canAdd(kind, gender)` | Pregnancy only for female. |
| `AlertRule.needsRecheck(alert, today)` | Pregnancy and `recheckOn <= today`. |
| `AlertStrip.of(alerts | alertKinds, canSeeDetails)` | With details: ordered allergy → medication → chronic → pregnancy → other, text joined with " · ", count of the rest. Without: kind words only ("Allergy · Chronic condition"). Never empty when `alertKinds` is not empty. |
| `ConsentRule.addresses(patient)` | Primary phone, `phone2`, email, in that order, distinct. |
| `ConsentRule.effective(rows, channel)` | Refused on any address of that channel → refused; else agreed if any; else unknown. |
| `DuplicateIdRule.matches(nationalId, rows)` | Other live, not-merged contacts with the same normalised ID. Warn only. |
| `MergeRule.survivor(a, b)` | Older by `(createdAt, id)`. Must match `merge-cases.json`. |
| `MergeRule.blockers(a, b, openTickets)` | `sameRecord`, `alreadyMerged`, `openTicket(code)`; empty = may merge. |
| `MergeRule.fields(a, b)` | Fields that differ, each with the survivor's value pre-selected; equal fields are hidden. |
| `MergeRule.apply(survivor, merged, choices)` | The local effect (same as server §7 steps 6–9) so the desk sees the result offline. Dropped phone → `phone2` if empty else a note. |
| `ContactRoot.ids(rootId)` | The id set (root plus every contact whose chain ends at root, ≤ 8 hops) via the local recursive CTE `contact_roots_sql.dart`. All per-patient reads (balance, timeline, visits, appointments, invoices) use it. |

## 3. Entities

| Entity | Fields |
|---|---|
| `PatientEntity` (changed) | + `nationalId, email, familyRole, guardianContactId, guardianName, guardianPhone, guardianRelation, payerId, payerMemberNo, alertKinds, mergedIntoId`; `isMerged` |
| `FamilyRole` | enum, 11 values (data-model §1) |
| `FamilyMember` | `patient summary, role, balance` |
| `PatientAlert` | `id, contactId, kind (AlertKind), text, recordedAt, recheckOn` |
| `AlertKind` | enum `allergy, chronic, medication, pregnancy, other` |
| `Payer` | `id, kind (PayerKind), name, nameI18n, isActive` |
| `PatientFlag` / `ContactFlag` | `id, name, nameI18n, colorIndex, isActive, sort` / `id, contactId, flagId` |
| `ChannelConsent` | `channel, address, value, source, decidedAt, decidedBy` |
| `ConsentChange` | append-only history row |
| `MergeRequest` | `id, a, b, choices, reason, deviceTs` |
| `TimelineEntry` | `at, id, group, type, branchId, actorId, args` |
| `TimelinePage` | `entries, nextCursor (at, id)?` |

## 4. Use cases

| Use case | Does | Failures |
|---|---|---|
| `WatchPatientProfile(id)` | Streams the root patient, family, alerts (if permitted), payer, flags, consents, first branch, merge banner. Opening a merged id returns the root plus `mergedFrom`. | `NotFound` |
| `UpdatePatientDetails` (extends `UpdatePatient`) | Writes the new columns through `merge_contact`. Runs `NationalIdCheck` per mode; EG fills birth date and gender when empty. | `Validation(field)`, `ReadOnly` |
| `FindByNationalId` | Duplicate warning list. | none |
| `JoinFamily(patient, other, role)` / `LeaveFamily(patient, reason)` | `FamilyRule.join`; leaving writes `events.family_left`. | `FamilyConflict`, `ReadOnly` |
| `SetGuardian(patient, linkOrName)` | Link (not self, same org) or free name + phone + relation. | `Validation`, `ReadOnly` |
| `AddAlert` / `EditAlert` / `RemoveAlert` / `KeepPregnancy` | Needs `patients.alerts.view` + `patients.edit`. | `Denied`, `Validation`, `ReadOnly` |
| `SetPayer(patient, payerId, memberNo)` / `AddPayer(name, kind)` | Add inline with `patients.edit`; rename/off with `settings.clinic`. | `Denied`, `ReadOnly` |
| `ToggleFlag(patient, flag)` | Deterministic id `of(org, contact|flag)`; off = soft delete. | `ReadOnly` |
| `SetConsent(address, channel, value, source)` | Upserts `channel_consents` (deterministic id) and inserts `consent_changes`. | `ReadOnly` |
| `PreviewMerge(a, b)` | `MergeRule.survivor`, `fields`, `blockers`, counts of visits/invoices/payments/appointments per side. | `Blocked(reason)` |
| `MergePatients(request)` | Needs `patients.merge`. Writes the `contact_merges` row and applies `MergeRule.apply` locally in one transaction. | `Denied`, `Blocked`, `ReadOnly` |
| `WatchTimeline(id, filter, cursor)` | Keyset pages of 40 (data-model §9). | none |
| `SavePatientRules(patch)` | `set_clinic_rules({patients: …})`, `settings.clinic`. | `Validation`, `Denied`, `ReadOnly` |
| `SavePayer` / `SaveFlag` | Catalogue screens. | `Denied`, `ReadOnly` |

`ReadOnly` comes from `LicenceWriteScope` (slice 008); the presentation layer hides write buttons with
`LicenceWriteScope.canWrite(context)`. `LicenceWriteGuard` covers every new table (none are exempt).

## 5. Sync and upload

- `lib/core/db/tables.dart`: data-model §12.
- `upload_classifier.dart`: `payers, patient_flags, contact_flags, contact_alerts, channel_consents` → `mergeRow`;
  `consent_changes` → `insertIgnoringDuplicates`; `contact_merges` → `mergeContacts` (new route in
  `upload_remote.dart` calling `rpc('merge_contacts')`); `contacts` stays `mergeContact`.
- Error mapping in `synapse_connector.dart`: P0009–P0012 are permanent refusals → "Needs attention" with the texts
  in server-contract §10; `merge_ticket_open` offers "Try again" (it clears once the ticket ends).
