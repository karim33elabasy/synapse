# Quickstart: validating slice 009

Prerequisites: slices 001–008 on dev; the twelve slice 009 migrations applied
([server contract](contracts/server-contract.md)); the PowerSync config with the new `clinic` queries and the
`alerts` stream deployed; two PCs of Test Clinic A (Cairo, country EG, two branches) and one PC of Test Clinic B
(Riyadh, country SA, Hijri on); four members: Owner (all permissions), Receptionist (has `patients.alerts.view`,
not `patients.merge`), Doctor, and Assistant (a custom role without `patients.alerts.view`), each with a PIN set.
The test-data generator (slice 008) has filled both clinics.

Gate before every commit: format, analyze, UI rules, no-stubs, `flutter test` (including
`national_id_cases_test` over [national-id-cases.json](contracts/national-id-cases.json), `phone_forms_test`, and
the merge cases in [merge-cases.json](contracts/merge-cases.json)); `dart run tool/gen_country_profiles.dart
--check`; pgTAP `patient_profile.test.sql` (about 60 checks). Run the full test suite once, at the end.

| # | Steps | Expected |
|---|-------|----------|
| Q1 (US1) | Clinic A, Receptionist. New patient, type `01001234567`, which belongs to Mona. | The form shows "This number belongs to Mona (P-000123)". "Same family" is pre-selected; choose role *Son*. Saved in under 20 s (SC-001). Mona's profile lists the son; the family panel shows the total owed (FR-001–FR-004). |
| Q2 (US1) | Open the son (age 9). | Yellow chip "No guardian". Click it, pick Mona from the family list. The chip turns into "Guardian: Mona · Mother". Repeat with a free-typed guardian name and phone for a divorced father (FR-005, FR-006, SC-008). |
| Q3 (US2) | Add an allergy "Penicillin" and a chronic condition "Diabetes" to Mona. Then walk search → book → check in → queue → slip → collect. | The red strip shows "Penicillin · Diabetes" at all 6 places; the queue ticket and the printed slip show the alert marker (SC-002, FR-010, FR-011). |
| Q4 (US2) | Sign in as Assistant on the same PC; sync. | No alert text anywhere. The same 6 places show "Allergy · Chronic condition" only. `contact_alerts` has 0 rows on this PC (FR-012). |
| Q5 (US2) | Add *Pregnancy* to a male patient; then to Mona with a recheck 10 months on; move the PC clock date past the recheck. | Male: the choice is not offered and the server refuses `P0011`. Mona: the strip shows "Pregnancy — still?" with Keep / Remove (FR-013). |
| Q6 (US2) | Owner removes `patients.alerts.view` from Receptionist; Receptionist's PC syncs. | Alert texts disappear from that PC within one sync; kinds still show. |
| Q7 (US3) | Owner. Make a duplicate "Mona Ali" with one visit, invoice and payment in each. Profile → More → Merge, pick the other record. | The 3-step preview shows the survivor (older record), counts per side, and only the fields that differ. Typing MERGE (or «دمج») confirms. Done in under 1 minute; the balance equals the sum of both (SC-003). The old patient number opens the survivor with a "Merged from" banner (SC-004, FR-040–FR-045). |
| Q8 (US3) | PCs A1 and A2 offline. A1 merges X into Y; A2 merges Y into X. Reconnect both. | One survivor (the older), the same history on both PCs, no "Needs attention" row (SC-005, FR-042). Also: a patient with an open queue ticket shows "Finish or remove today's queue ticket first" and cannot be merged. Receptionist sees no Merge item, and a forced call is refused (FR-046, FR-047). |
| Q9 (US4) | Open the profile of a generated patient with 500+ entries; filter by *Money*; scroll to the end. | Opens in under 1 s (SC-006). Entries from both branches, each with its branch name; filter and paging work; "First seen at Branch 1" shows in the header (FR-030–FR-032). |
| Q10 (US5) | Clinic A. Type the national ID `29001010112357` on a new patient. Then `29013011234567`. Then an ID already used. | First: birth date 1990-01-01 and gender Male fill in. Second: "Check the national ID — the date is not valid" (strict blocks, loose warns). Third: "Also on P-000045" warning, saving is allowed (FR-020, FR-024). |
| Q11 (US5) | Clinic B (Riyadh). Open a patient; type Iqama `2345678904`, then `1087654320`; set the phone `0501234567`. | The label reads "الهوية / الإقامة". The first is accepted, the second shows a check-digit error. Dates show a second Umm al-Qura line. The phone saves as `+966501234567` (FR-020, FR-053). |
| Q12 (US5) | Set payer "Doctors' Syndicate" (kind syndicate) with member no. 12345; tick flags VIP and Prefers Arabic; record a WhatsApp refusal on Mona; sync; open her son. | Payer and flags show in the header. The son (same phone) also shows WhatsApp: Refused (SC-007, FR-021–FR-023). |
| Q13 (Settings) | Owner → Settings → Country & patient rules. Switch Clinic A from EG to JO and back; set adult age 16, ID check *loose*, Hijri on; save. | The ID label, pattern and phone hint change at once. Values out of range cannot be saved; the server refuses them too (`22023`). Other PCs pick up the change within one sync (FR-051, FR-053). |
| Q14 (licence) | Put Clinic A in read-only (slice 008). | The profile, family, alerts and timeline stay readable; every edit, merge and consent button is hidden; a forced write is refused `licence_ended` (FR-052). |

Repeat Q1, Q3, Q7 and Q13 in Arabic at 1280 px width: nothing is clipped, the alert strip and the merge preview read
right-to-left, and every digit stays Western (0–9).
