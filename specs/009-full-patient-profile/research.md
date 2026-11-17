# Research: Full Patient Profile (slice 009)

Each entry is Decision / Rationale / Alternatives. R-numbers are referenced from `plan.md`, `data-model.md` and the
contracts. No `NEEDS CLARIFICATION` remains.

---

## R1. Country conventions are data, picked in Settings

**Decision.** The clinic's existing `organizations.settings.country` (already `EG` by default, validated `^[A-Z]{2}$`
by `set_clinic_rules`) selects a **country profile**. Profiles live in one shared file,
`contracts/country-profiles.json`, read by both the Dart `CountryProfile` registry and a seeded SQL function
`_country_profile(code)`. A clinic can override a small set of keys under a new `settings.patients` object through
`set_clinic_rules`:

| Key | Type | Default from profile | Range / values |
|---|---|---|---|
| `adult_age` | int | 18 (EG, SA, AE, KW, JO, generic) | 15–21 |
| `national_id_label` | `{ar,en}` | profile label | ≤ 40 chars each |
| `national_id_check` | text | profile rule | `strict` (validate) · `loose` (format hint only) · `off` |
| `hijri` | bool | `true` for SA, else `false` | — |
| `payer_kinds` | text[] | profile list | subset of `insurance, company, syndicate, government` |
| `pregnancy_recheck_months` | int | 10 | 6–12 |
| `heard_from` | text[] | `walk_in, referral, ad, website, other` | subset + order |

Profiles shipped (first wave):

| Code | Name | National ID | Rule (`strict`) | Dial | Hijri default | Payer kinds |
|---|---|---|---|---|---|---|
| `EG` | Egypt | الرقم القومي, 14 digits | century 2/3, valid YYMMDD, governorate code in list, gender = 13th digit (odd = male). No check digit (no public algorithm, see R2). | +20 | off | insurance, company, syndicate, government |
| `SA` | Saudi Arabia | رقم الهوية / الإقامة, 10 digits | first digit 1 (citizen) or 2 (resident), Luhn | +966 | on | insurance, company, government |
| `AE` | UAE | رقم الهوية الإماراتية, 15 digits `784-YYYY-NNNNNNN-C` | prefix 784, Luhn | +971 | off | insurance, company, government |
| `KW` | Kuwait | الرقم المدني, 12 digits | century 2/3 + YYMMDD + 4 serial + check (weights 2,1,6,3,7,9,10,5,8,4,2 mod 11) | +965 | off | insurance, company, government |
| `JO` | Jordan | الرقم الوطني, 10 digits | digits only, length 10 (no public check) | +962 | off | insurance, company, government |
| `XX` | Other / generic Arab | رقم الهوية, free text | 4–20 letters or digits | none | off | insurance, company |

Any other ISO code the clinic picks falls back to `XX` plus that code's dial prefix (from `phone_numbers_parser`
metadata). New countries are a JSON row plus cases, never a code branch (Principle XI).

**Rationale.** The user asked that clinics in Egypt and other Arab countries "specify it in the settings". The owner
already picks the country at sign-up; deriving defaults from it means zero setup for 95% of clinics, and the few keys
that genuinely vary per clinic (adult age by local consent rule, Hijri, payer kinds) are overridable. One JSON shared
by Dart and SQL means the two validators cannot drift; both run `contracts/national-id-cases.json`.

**Alternatives.** (a) A `country_profiles` table editable by the platform admin — rejected for now: rules ship with
code anyway (validators), and a table invites per-clinic drift; kept in backlog. (b) Hard-coded `if (country == 'EG')`
branches — violates Principle XI. (c) A free-form "ID regex" setting — receptionists cannot write regexes.

---

## R2. Egyptian national ID: decode, don't over-validate

**Decision.** For `EG` the 14-digit number is decoded:
`C YY MM DD GG SSS G X` → century (`2` = 1900s, `3` = 2000s), birth date, governorate code
(`01–04, 11–19, 21–35, 88`), serial, gender digit (13th; odd = male), last digit. The last digit is **not**
validated, because no official check algorithm is published and community formulas reject real cards.
When a valid EG ID is typed and the birth date or gender is empty, they are **filled** (and shown as "filled from
ID", editable). If they are already filled and disagree, the form shows an amber hint, never a block.

SA/AE use Luhn; KW uses its weighted mod-11; these are well documented. All validators are pure functions with the
same cases in Dart and SQL.

**Rationale.** A false "invalid ID" on a real card at the reception desk is worse than accepting a typo; the
duplicate-ID warning (FR-024) catches most typos anyway. Auto-filling birth date and gender saves the receptionist
two fields for most Egyptian adults.

**Alternatives.** Validate the 14th digit with a community formula — rejected (false negatives). No decoding at
all — loses a free speed gain.

---

## R3. National ID is stored once, normalised, and only warns on duplicates

**Decision.** `contacts.national_id text` stores the normalised value (Western digits, no spaces or dashes,
upper-case letters). A partial index `(org_id, national_id) where national_id is not null and merged_into_id is null
and deleted_at is null` serves the duplicate lookup. It is **not unique** (FR-024: warn, never block; two offline PCs
can register the same person). The server only checks shape (`national_id ~ '^[0-9A-Z]{4,20}$'`) — the country rule
is advisory and runs in the app and in `_national_id_valid` for reports, because a clinic may change country and old
rows must stay valid.

**Rationale.** Uniqueness would break offline registration and merge-later; the merge flow is the cure.

**Alternatives.** Unique constraint — rejected (offline conflicts end in upload errors at the desk).

---

## R4. Phone numbers across countries

**Decision.** Keep `phone_e164` (slice 001). The registration field pre-fills the clinic profile's dial code and
accepts local format (`010…` in EG, `05…` in SA, `05…` in AE, `9…`/`6…`/`5…` in KW), Arabic-Indic digits, spaces and
dashes; `phone_numbers_parser` turns it into E.164. A number with another country's `+` code is accepted as-is
(expat patients). `contact_search_text` is replaced so the national trunk form is indexed for **every** profile
country, not just `+20`: `+9665…` also indexes `05…`, `+9715…` → `05…`, `+965…` → local 8 digits, `+962 7…` → `07…`.

**Rationale.** Receptionists search the way patients dictate their number.

**Alternatives.** Store local format — rejected (breaks consent-by-phone and WhatsApp later).

---

## R5. Family: keep `family_id`, add a role per member

**Decision.** Keep the slice-001 `contacts.family_id uuid` (no families table). Add `contacts.family_role text`
from the fixed list `mother, father, son, daughter, husband, wife, brother, sister, grandparent, grandchild, other`.
The role describes the member **within the family** (FR-004), so it reads the same on every profile ("Mona — mother").
Joining a family = set `family_id` (to the other member's id, or a new uuid if neither has one) and `family_role`.
Leaving = clear both, with a reason written to `events` (`family_left`). Labels come from l10n keys with
`ar_EG`/`ar_SA` wording overrides (e.g. EG "زوجة" vs SA "زوجة"; grandparent "جد/جدة" vs "الجد/الجدة").

Family totals (FR-006) are computed live from each member's balance (slice 005 balance query), summed in SQLite.

**Rationale.** No new table, no new sync stream, field-level merge already covers both columns. Gender-neutral
roles (`parent`, `child`) were rejected because Arabic labels are gendered and receptionists expect "أم/أب".

**Alternatives.** A `families` table with a head — rejected (extra entity, "head" is ambiguous after divorce/death).
Pairwise relations (A is mother of B) — rejected: N² rows, inconsistent labels, not needed for the desk.

---

## R6. Guardian

**Decision.** Columns on `contacts`: `guardian_contact_id uuid` (a patient, normally a family member),
`guardian_name`, `guardian_phone_e164`, `guardian_relation` (same role list). Either the link or the free name is
used. "Child" = age (from birth date, estimate allowed) below the clinic's `adult_age` (R1). Missing guardian → a
yellow prompt chip on the profile, booking sheet and slip; never blocks (FR-005). When the child becomes an adult the
fields stay but the prompt disappears.

**Alternatives.** Separate guardians table — rejected (one guardian is enough for the desk; slice 018's consent forms
can add more).

---

## R7. Medical alerts: details are gated, the marker is not

**Decision.**
- Table `contact_alerts` (kind, text, `recorded_at`, `recheck_on`, soft delete), synced through a **separate stream**
  `alerts`. Its parameter query joins `members` and `roles` and checks
  `r.permissions ->> 'patients.alerts.view' = 'true'`. This is the same pattern as the slice 007 `audit` stream, so
  no helper table is needed. RLS on `contact_alerts` uses `has_permission(org_id, 'patients.alerts.view')`.
- When a role loses the permission, PowerSync drops the rows from that member's PCs at the next checkpoint.
- Everyone in the clinic sees the **marker**: `contacts.alert_kinds text[]` is maintained by a server trigger on
  `contact_alerts` (kinds of live alerts, sorted, distinct), synced with the contact. Locally, a member with the
  permission derives the marker from local alerts too, so an offline-added alert shows at once.
- Writing alerts requires `patients.alerts.view` **and** `patients.edit` (you cannot edit what you cannot see).
- Pregnancy alerts: `recheck_on = recorded_at + pregnancy_recheck_months`; when the profile opens past that date a
  sheet asks "Still pregnant?" → Keep (moves `recheck_on`) / Remove. Pregnancy is offered only for `gender = female`.

**Rationale.** The database is the authority for who can read details (Principle II); the marker must reach the
receptionist even if a clinic removes their detail permission (patient safety).

**Alternatives.** Sync to all and hide in UI — rejected: details would sit in every PC's SQLite. Encrypt alert text —
over-engineering for slice 009. A trigger-maintained `alert_readers` table, rejected because the
`audit` stream already shows that a stream parameter query can read role JSON.

---

## R8. Payers and flags are clinic catalogues

**Decision.**
- `payers(org_id, kind, name, name_i18n, is_active)`. `contacts.payer_id`, `contacts.payer_member_no`. Receptionists
  with `patients.edit` can add a payer by name from the profile (inline "+ Add «Misr Insurance»"). Rename and turn
  off need `settings.clinic`. Slice 016 extends it with coverage. The kinds offered come from the country profile
  (EG adds نقابة/syndicate and حكومي/government).
- `patient_flags(org_id, name, name_i18n, color_index, is_active, sort)` seeded with "VIP" and "Often late" per clinic.
  Assignments in `contact_flags(contact_id, flag_id, deleted_at)` with a deterministic id `uuid_v5(contact_id||flag_id)`
  so two PCs adding the same flag converge, and adding different flags both survive (an array column would lose one).

**Alternatives.** `contacts.flags text[]` — rejected (field-level last-wins drops concurrent adds).

---

## R9. Consent follows the address, with history

**Decision.**
- `channel_consents(org_id, channel, address, value, source, decided_at, decided_by)` with deterministic id
  `uuid_v5(org_id||channel||address)`; `address` is the E.164 phone or lower-cased email. Channels: `whatsapp, sms,
  call, email`; values `unknown, agreed, refused`; source `desk, phone_call, paper_form, patient_request`.
- Each change also inserts a row in append-only `consent_changes` (old, new, source, by, device, at).
- The profile shows consent for the patient's primary phone (and phone2, email when present); a refusal therefore
  shows on every patient sharing that number after sync (SC-007).
- Concurrent changes: made-last-wins on the row; merge rule "refused wins" applies only inside a patient merge
  (FR-044) because both values come from different addresses only when phones differ — when they share an address
  there is a single row already.

**Alternatives.** Consent on the contact row — rejected (Master Plan: consent follows the phone).

---

## R10. Merge: an insert-only request, applied once on the server, resolved by pointer everywhere

**Decision.**
- The app writes one row to `contact_merges` (offline-capable) with a deterministic id
  `uuid_v5('merge'||least(a,b)||greatest(a,b))`, the chosen values (`choices jsonb`: column → value), the reason
  and the device time. The local store applies the same effect at once (pointer + survivor values) so the desk sees
  the result offline.
- Upload goes through RPC `merge_contacts(p_id, p_a, p_b, p_choices, p_reason, p_device_ts)` (connector maps the
  table to the RPC, like slice 006/008 RPC tables). The function:
  1. resolves both ids to their current roots (follow `merged_into_id`);
  2. picks the survivor = older by `(created_at, id)` — **ignores** the client's order (FR-042);
  3. checks: same org; caller is a member with `patients.merge`; licence can write (`_licence_assert_write`);
     not the same root; no queue ticket with `status in ('waiting','called','in_room')` on either (visits
     have no status; a patient in the room is an `in_room` ticket) (FR-046) — failure raises a coded error that lands in "Needs attention" (FR-047);
  4. `on conflict (id) do nothing` → a second PC merging the same pair (either direction) is a no-op (SC-005);
  5. applies `choices` to the survivor through `merge_contact` with `p_device_ts` (so later edits still win by time);
  6. sets `merged.merged_into_id = survivor`, `merged.lifecycle = 'merged'`;
  7. moves non-money satellites to the survivor: `contact_alerts`, `contact_flags` (dedupe), guardian links pointing
     at the merged id, family (survivor keeps its family; if it has none it takes the merged one's);
  8. consent: for each channel where the two addresses differ, both rows remain (they are per address); the survivor's
     addresses are whatever `choices` picked; if the merged phone is dropped from the survivor it is kept as
     `phone2` when free, so its refusal still applies (FR-044);
  9. writes `audit_log` (`entity = 'contacts'`, `action = 'patient_merged'`, reason, counts) and an `events` row
     `patient_merged` on the survivor.
- **Money and history rows are never updated** (Principle V, FR-043). Every read that lists a patient's rows uses
  `contact_id IN (root + all ids whose root is root)`. Locally a recursive CTE view `contact_roots(id, root_id)`
  provides it; on the server `_contact_root(id)`.
- Records written later against the merged id (offline PC) land under the survivor automatically via the same view
  (FR-045). Search keeps the merged row (its code is searchable) and opening it navigates to the root with a
  "Merged into P-00123 on …" banner.
- Chains cannot cycle: the survivor is always strictly older.

**Rationale.** One insert-only fact + pointer resolution is the only design where opposite-direction offline merges
converge without rewriting money (SC-004/SC-005). The deterministic id makes the second request a no-op.

**Alternatives.** Re-point every `contact_id` server-side — rejected (edits money rows, breaks insert-only, races
with offline uploads). Client chooses survivor — rejected (opposite directions diverge).

---

## R11. Timeline is a local read model, keyset-paged

**Decision.** A single SQLite query (`patient_timeline_sql.dart`) `UNION ALL`s: appointments, visits (+ doctor,
services), `visit_items` where `kind = 'diagnosis'`, invoices, payments (incl. refunds), invoice voids, deposits,
`events` (profile, family, alert, consent, merge changes), each normalised to
`(at, id, group, type, branch_id, actor_id, title_args json)`, filtered by the root's id set, ordered
`at desc, id desc`, page size 40, keyset `(at, id) < (?, ?)`. Filters: group (`visits, money, appointments,
changes`) and branch. Indexes on `(contact_id, <time>)` exist for most tables; missing ones are added to the local
schema (and server). Nothing is stored (FR-030).

The old "History" and "Diagnoses" sections are folded in (spec assumption).

**Rationale.** SC-006 (< 1 s for 500 entries) is met by first page ≤ 40 rows on indexed columns; measured by a
benchmark test with 500 seeded rows.

**Alternatives.** A server-built `timeline` table — rejected (offline, duplication).

---

## R12. Audit of profile changes

**Decision.** `audit_log.entity` gains `contacts, contact_alerts, payers, patient_flags, channel_consents,
contact_merges`; `action` gains `patient_family_changed, patient_guardian_changed, alert_added, alert_changed,
alert_removed, payer_changed, payer_catalogue_changed, flag_changed, flag_catalogue_changed, consent_changed,
patient_merged, patient_rules_changed`. Rows are written by the server in `merge_contact` (comparing old/new for the
audited columns), in triggers on the new tables, and in `merge_contacts`. Actor comes from the session
(Principle III), device from the row. Alert **text** is not copied into the audit log (only kind and id) to keep
health detail out of the manager-wide audit stream.

---

## R13. Hijri dates

**Decision.** When `settings.patients.hijri = true`, dates of birth and timeline dates show a secondary Hijri date
(Umm al-Qura) under the Gregorian one. Storage stays Gregorian. Implementation uses the `hijri` Dart package
(pure Dart, Umm al-Qura tables 1356–1500 AH) behind `AppDateFormatter` (one formatter rule). Input stays Gregorian
with an optional Hijri picker toggle in the date field.

**Alternatives.** Hijri-first storage — rejected (all other slices are Gregorian).

---

## R14. Receptionist UX principles applied to this slice

**Decision.**
1. **Registration unchanged** (FR-054): name + phone, Enter saves. Everything else is "Add more" chips on the profile.
2. **Profile = one screen, three zones** (desktop ≥ 1200 px): header (identity, alert strip, flags, first branch,
   quick actions), left column (Details cards with inline edit), right column (Family panel, Payer, Consent), bottom
   (Timeline). Narrow widths stack in the same order.
3. **Quick actions** always visible: Book (Ctrl+B), Check in (Ctrl+I), Collect (Ctrl+P), Edit (F2), Merge (overflow).
4. **Alerts never by colour alone**: red strip with ⚠ icon, kind word and count ("Allergy: Penicillin · Diabetes").
5. **Inline add from the place of need**: add payer by typing its name; add family member from the Family panel by
   phone search; add alert from the strip "+".
6. **Merge in three steps**: pick other record → side-by-side preview with radio per differing field (older chosen)
   → reason + type "MERGE"/«دمج» to confirm, with the "cannot be undone" warning.
7. **RTL first**: all layouts use directional insets; numbers, IDs and phones are `TextDirection.ltr` islands.
8. 48 dp targets, AA contrast, focus order = reading order, every action reachable by keyboard.

---

## R15. Migrations, sync and tests

**Decision.** Migrations `20261120100000`–`20261120101100` (see `supabase-steps.md`), applied through the MCP to
`cusbnavrvygblecvqlcj`. New tables join the `powersync` publication and `sync-config.yaml` (owner deploys). pgTAP
file `supabase/tests/patient_profile.test.sql` (RLS isolation, alerts gating, merge rules, idempotency, licence).
Shared JSON cases (`national-id-cases.json`, `merge-cases.json`) run in Dart and SQL.
