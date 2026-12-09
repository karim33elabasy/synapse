# 031 · Core UX round: one person, the clinic day, treatment plans

Status: in progress (agent `core`). Migrations `2027056…`.

## Person API (read this first: agents `meta`, `ads`, `builder`, `accounts`)

**There is one person record: `public.contacts`.** A lead and a patient are the same row at different stages.
Do not create another lead / customer / subscriber store. Whatever your source learns about a human, hand it to
`person_touch` and keep only the returned `person_id` (`contacts.id`) on your own rows.

Migration: `supabase/migrations/20270560010000_person_api.sql` (applied on `cusbnavrvygblecvqlcj`).

### 1. The single entry point

```sql
select public.person_touch(p_org => :org_id, p_touch => :json);   -- service_role only (Edge Functions, SQL
                                                                  -- SECURITY DEFINER functions, webhooks)
```

`p_touch` (everything optional except `channel`):

| key | meaning |
| --- | --- |
| `channel` | `whatsapp`, `messenger`, `instagram`, `comment`, `form` (website form), `online_booking`, `lead_form` (Meta lead ad), `call` (phone call typed by reception), `walk_in`, `import`, `other` |
| `phone` | as typed, any format: `010 0123 4567`, `+20 100…`, `0020100…`, Arabic digits, Gulf numbers |
| `region` | `EG`, `SA`, `AE`, `KW`, `QA`, `BH`, `OM` for numbers without a country code (default: `organizations.settings.country`, then `EG`) |
| `platform_user_id` | the person's id on the platform: PSID, IGSID, WhatsApp BSUID or `+phone` |
| `identity_channel` | `whatsapp` / `messenger` / `instagram` when `channel` is `comment` or `lead_form` and you hold a platform id |
| `name`, `email` | as given by the person. From `whatsapp` / `messenger` / `instagram` / `comment` the name is a profile nickname: it names a new lead and the identity, but is never used to decide that someone on a known phone is a different person |
| `source` | `{ ad_id, click_id, campaign, headline, url, type: ad|post|page|direct, utm_source, utm_medium, utm_campaign, utm_content, utm_term }` |
| `consent` | `{ channel: whatsapp|sms|call|email, status: agreed|refused }` |
| `event` | `{ key: <event_type_key>, data: {…} }`: the line written on the person's timeline (default key `person_touched`). Use the keys the timeline already knows where one fits: `message_received`, `form_filled`, `appointment_booked`, `comment_received`, `call_logged` |
| `idempotency_key` | your own id of this touch (message id, leadgen id, submission id, comment id). The same key twice changes nothing and answers the same person |
| `occurred_at` | ISO time (default now; never in the future) |
| `for_other` | `true` when the source **says** the touch is for someone else (reception typing "booking for my son", a website form's "booking for someone else" box, an AI reply that asked). `name` is then the person writing / calling (the holder of the number) and `person_name` the person it is for |
| `person_name` | with `for_other`: the name of the person the booking / request is about |
| `relation` | with `for_other`: that person's relation to the holder: `son`, `daughter`, `husband`, `wife`, `father`, `mother`, `brother`, `sister`, `relative`, `companion`, `other` |

Answer:

```json
{ "person_id": "…", "is_new": true,
  "matched_by": "identity | phone | phone_owner | new | new_on_shared_phone | new_for_other | seen",
  "stage": "new", "lifecycle": "lead", "touch_id": "…", "identity_id": "…",
  "same_phone": ["other people on that phone"],
  "phone_owner_id": "the primary owner of the number", "holder_id": "the person writing, when not the person",
  "relation": "son | … | unknown", "ask_reception": true }
```

What it does, in one transaction (advisory lock per phone / platform id, so two sources arriving together still
make one person):

1. **Finds the person**: by platform identity (`channel_identities`), then by normalised phone (`phone_e164` or
   `phone2`) among people whose **name can be the same** (`person_same_name`, migration 20270560011300: names are
   compared as tokens after normalising hamza / ya / ta marbuta, diacritics, tatweel and spaces, titles such as
   د. / أ. / الحاج / Dr dropped, "عبد X" / "أبو X" / "أم X" read as one token; compatible only when one is a
   token-prefix of the other: "احمد" / "أحمد محمود" yes, "محمد علي" / "محمد حسن" no; a missing name or a placeholder
   fits anyone; Latin and Arabic spellings stay different). A one-word name that fits several people on the number
   lands on the best one with `matched_by = 'phone_ambiguous'` and `ask_reception = true`. A messaging profile name
   is never evidence: a message from a known number opens the number's primary owner. A registered patient is
   preferred to a lead, the oldest first.
2. **Shared numbers** (section 6): same number is **not** same person. On a known number: a compatible name is
   that person; a messaging nickname (or no name) is the number's **primary owner**; `for_other` finds or makes the
   named person on the owner's number with the given relation; any other unexplained name is a new person on the
   number with `phone_relation = 'unknown'` and `ask_reception = true` (the app asks "same person, or who?").
   Nothing with a different name is ever merged silently.
3. **Nobody found**: a new person with `lifecycle = 'lead'`, an open journey (`opportunities.stage = 'lead'`) and a
   `lead_created` event.
4. **Learns**: fills a missing phone / e-mail, replaces a placeholder name, links the platform identity to the
   person.
5. **Attribution**: when `source` is given (or the person is new) an `ad_touches` row is written;
   `contacts.first_touch_id` is set once, `contacts.last_touch_id` moves.
6. **Consent**: upserts `channel_consents` when asked.
7. **Timeline**: writes the event (its id is derived from `idempotency_key`).
8. **Stage**: an inbound touch reopens a person who was "lost by hand"; the stage is refreshed.

It does **not** create conversations, messages, bookings or tasks: those stay with the source that owns them
(call `person_touch` first, then write your own rows with the returned `person_id`).

Existing ingestion functions that still resolve people on their own and should move to `person_touch`:
`_wa_message` / `_wa_link_phone` and `_meta_person` (agent `meta`), `ads_lead_ingest` (agent `ads`),
`site_form_submit` and `site_book` (agent `builder`). They already write to `contacts`, so nothing is lost while they
are being moved; the difference is the shared matching rule (phone + name, phone2, Gulf formats) and attribution.

### 2. Phone normalisation

`public.phone_e164(text, region default 'EG') → text | null` is the only normaliser for server code (IMMUTABLE):
Arabic and Persian digits, spaces, dashes, brackets, `+`, `00`, the trunk `0`, `+20 010…` typed with the extra 0,
Egyptian mobiles and landlines, Saudi / UAE (`05…`, `5…`), Kuwait / Qatar / Bahrain / Oman (8 digits), any other
`+` number of 8 to 15 digits. The app does the same on the PC with `PhoneUtil.parse` (libphonenumber data).

### 3. The lifecycle stage

`contacts.stage` is worked out by `person_stage(contact)` from what really happened; no screen sets it.
`contacts.lifecycle` (`lead` / `active` / `merged` …) keeps its old meaning for existing code.

| stage | Arabic (ar-EG) | rule (first that matches) |
| --- | --- | --- |
| `archived` | مؤرشف | the record was merged away, archived or deleted |
| `lost` | مش مهتم | marked lost by hand (`stage_manual = 'lost'`, with a reason) |
| `in_treatment` | تحت العلاج | an accepted treatment plan with steps left (or an open journey at "plan") and the person has booked or come at least once |
| `patient` | مريض | came at least once (a visit, or a ticket that reached the room) and has an upcoming booking or came in the last 12 months |
| `dormant` | مريض خامل | came at least once, nothing upcoming, last visit older than 12 months (`organizations.settings.crm.dormant_months`) |
| `booked` | حجز | never came, has an upcoming booking (a website request not yet confirmed does not count) |
| `lost` | مش مهتم | never came and said not interested (`temperature = 'not_interested'`) or every journey is lost |
| `contacted` | تم التواصل | never came; staff talked to them (`talked_at`), or they once had a booking (no-show / cancelled), or marked by hand |
| `new` | جديد | none of the above |

- **Attended** ("came") has one definition, used by the stage and by every report: a visit, a queue ticket that
  reached the room, or an appointment marked `arrived` / `in_room` / `done`. Reports call
  `person_attended_at(contact, 'first' | 'last')` (authenticated members of the clinic, or service_role; null =
  never came) instead of counting tickets or visits on their own.
- Triggers on `appointments`, `queue_tickets`, `visits`, `opportunities`, `treatment_plans` and `contacts` call
  `person_stage_refresh`; a nightly job (`person-stage-nightly`, 01:50 UTC) moves people across the dormant line.
- Events in any order converge: the rule reads the facts, not the order they arrived in. A booking, an arrival, a
  visit or an inbound touch clears "lost by hand".
- By hand (online, audited in `audit_log` + a `stage_set` event):
  `person_set_stage(contact, 'lost' | 'contacted' | null, reason, note)`; reasons are the journey ones
  (`price`, `other_clinic`, `far_or_timing`, `fear`, `later`, `no_answer`, `wrong_number`, `not_interested`, `other`).
- `person_assign(contact, member | null)` sets `contacts.owner_member_id` (the staff member who looks after them).
- Segments: filter on `contacts.stage` (indexed per clinic). Rules and flows can use it as a condition field.

### 4. One person per phone + name

- A trigger on `contacts` folds a lead into a patient when the patient is registered (or their phone changes), exactly
  one registered person holds that phone and the names can be the same. It uses the shared `_fold_contact` (ledger
  row in `contact_merges`, audit, `lead_linked` event; all history follows the survivor).
- `person_duplicates(org, limit)` lists pairs that look like one person twice (same phone, compatible names) for the
  "possible duplicates" list; merging stays `merge_contacts` (one click in the app, every row of history kept).
- Always resolve a person through `_contact_root(id)` / `merged_into_id` before writing new rows for an old id.

### 5. The card

`person_card(contact) → jsonb` (authenticated members of the clinic, or service_role): identity, phones, stage,
temperature, owner, first and last touch, last visit, no-shows, next booking, `next_action`
(`confirm_request`, `confirm_booking`, `call_lead`, `book`, `book_next_step`, `recall`, `none`) and the platform
identities. No money in it (money follows the caller's role inside the app).

### 6. Shared numbers: one primary owner, people reached through it (owner refinement)

Migration `20270560011000_phone_owners.sql` (applied). pgTAP `supabase/tests/person_phones.test.sql` (20).

- **A number has exactly one primary owner** (`phone_owners`: `org_id, phone_e164, contact_id`, one live row per
  number, id `_uuid_v5(org || 'phone_owner|' || phone)`). The server keeps it (trigger on `contacts`): the first
  person who holds a number themselves owns it; a merged-away owner hands it to the survivor; an owner who loses the
  number hands it to the oldest other holder. Synced down, read-only on the PC.
- **People reached through a number**: `contacts.phone_relation` says how a person whose main number
  (`phone_e164`) belongs to someone else is related to that owner (`son`, `daughter`, `husband`, `wife`, `father`,
  `mother`, `brother`, `sister`, `relative`, `companion`, `other`), or `unknown` = reception has not answered yet.
  Null = they hold their main number. `phone2` is always the person's own other number (they own it unless someone
  else does already). `contacts.phone_preferred` (`phone` / `phone2`) picks the number to call / message first.
  Both are written by the PC through `merge_contact` (last-wins).
- **Change the owner**: `phone_set_owner(contact, phone, mode default 'family', old_relation default null)`
  (patients.edit, audited). `family`: everyone keeps the number, the old owner becomes `old_relation` of the new
  one. `changed_hands`: the number is taken from everyone else (their timeline gets `phone_released`).
- **Everyone on a number**: `phone_people(org, phone)` → `person_id, name, is_owner, relation, stage, lifecycle`,
  owner first. Search by number in the app lists the same, owner first.
- **Reaching a person**: `person_reach(contact)` → `{ phone, owner_id, owner_name, through_owner, relation }`.
  Agent `meta` (outbound reminders, inbox) MUST: send a reminder about a person reached through someone else to the
  owner's number and name the person ("موعد ابنك/ابنتك …" from `relation`); group people on one number into ONE
  message (never two identical messages to one number); open an inbound message / call from a shared number on the
  **primary owner's** conversation and show "أشخاص على هذا الرقم" (`phone_people`) so staff can pick who it is about;
  a booking made from that chat can be for any person on the number (pass `for_other` + `person_name` + `relation`
  when the person is new).
- **Consent** is per number (`channel_consents` is keyed by address already): the owner's choice governs marketing to
  that number. Money and clinical data stay per person.
- Agents `builder` (site_book / site_form_submit) and `ads` (lead forms with a "for someone else" answer) pass
  `for_other`, `person_name`, `relation` when the form says so; otherwise nothing changes for them.

### 7. The 360° card and timeline (agents `meta`, `accounts`: embed, do not rebuild)

**Card widget**: `lib/features/patients/presentation/widgets/person_card.dart`

```dart
PersonCard(contactId: id)                         // full, on the profile under the header
PersonCard(contactId: id, compact: true,          // inbox side panel, Reception desk
           canEdit: can(Permission.patientsEdit),
           onOpenFile: () => context.go(AppRoutes.patient(id)))   // optional; this is the default
```

Works anywhere inside the shell (it reads `PatientsFactory.createPersonCardCubit` and `BookingFactory` from the
context; without them it shows nothing). It reads **this PC only** (`PersonCardDatasource.cardSql`, one query), so it
works offline; what a PC does not hold is simply absent (money for roles without it, conversations without
`inbox.view`, ad touches without the inbox / ads report).

- **Shows**: name + stage (compact), first-touch and last-touch source (channel + ad/post headline or page),
  with us since, last visit, next booking (time, confirmed or not), no-shows, the staff member who looks after them,
  balance (only when `BookingFactory.canSeeMoney`: billing.collect or reports.view, the readiness rule), WhatsApp
  consent / "asked for no messages", tags (compact), latest note.
- **Next step** (`PersonNextAction.of`, one rule, tested): website request waiting → unconfirmed booking within 2 days
  → open call task ("call back") → lead never booked → plan proposed and not answered → accepted plan with steps
  left and nothing booked → instalment overdue or due within 3 days (money roles, `InstalmentDigest` from specs/032) → owes money (money roles only) → last visit older than 6 months (recall) → nothing. Its
  button: Call (most), Book (plan steps), Open file (money, compact).
- **Quick actions**: Call (copies the number, opens `tel:`, then "what came of the call?" → `call_logged` event with
  outcome + note), WhatsApp (opens the person's conversation in the inbox, else `wa.me`; disabled with the reason
  when they asked for no messages), Book (the normal book sheet), Task (a call task due today / tomorrow / in a week
  → appears in Reception's calls; uploaded through `merge_row` → `_growth_merge_task` with key `person`, migration
  `20270560030000`, needs patients.edit or appointments.manage), Note (`note_added` event). All offline.

**Timeline** (`PatientTimelineSql`, profile "History"): visits, money (only rows synced to this PC = role rule),
appointments, **Contact** (new filter, Alt+5): messages as **one line per conversation and day** from the
`message_received` events every PC holds ("3 messages on WhatsApp · we replied 2 times · from an ad"; the reply count
only where the inbox is on the PC, never the text), website forms (page / campaign), comments, calls logged,
reminder calls with outcome, first contact (`lead_created`, `person_touched`), each ad / post / page touch, notes,
call tasks made and done; **Visits** also carries plan proposed / accepted / declined (+ reason) / step done;
**Changes** keeps stage set by hand, merges, consent, family, a number that changed hands. New sources that want a line
write an `events` row with one of the keys above (`form_filled`, `comment_received`, `call_logged`,
`person_touched`, `note_added`, `stage_set`) through `person_touch` — no timeline code needed.

### 8. Patient files (W-12, agent `core-3`)

X-rays, photos (with before / after pairs), consent forms, lab slips, referral letters.

- **Table** `patient_files` (org, branch, contact, `kind` xray / photo / consent / lab / referral / other, title, `taken_at`,
  `teeth` (FDI, only where teeth make sense), optional `visit_id` and `plan_id`, `phase` before / after + `pair_of`,
  `size_bytes`, `mime` jpeg / png / pdf, `storage_key`). Uploaded by = `created_by`. Written on the PC and sent through
  `merge_row` (needs `patients.edit` or `visits.record`); read by `patients.view` (RLS); the object key must sit under
  `<org>/patients/<contact>/` and never changes; removing is a soft delete (`deleted_at`), audited (`patient_file_added`
  / `patient_file_deleted`, skipped by `_audit_safe` until `20270560040100_patient_audit_actions_destructive.sql` is applied).
- **File storage**: the private bucket `clinic-files` (Supabase Storage today, the same place as bill photos; the 100 MB
  per clinic limit counts them). Bucket now accepts PDF, 5 MB; policies: folder `patients` read = `patients.view`,
  add = `patients.edit` or `visits.record`. Images go through `ImageCompress` with `CompressProfile.clinical` (2400 px,
  JPEG 80, no metadata; a PDF is kept) and the existing `UploadQueue` (offline, retry). On the web the file is kept in
  memory until it goes up.
- **App**: `lib/features/patient_files` — "Files" section on the profile (filter by kind, thumbnails, "Compare before
  and after", storage warning from 80 % and when full), viewer (swipe, zoom, save a copy, share, edit, remove), card
  buttons "Files (n)" and "File" (works in `compact`), timeline line `file_added` in Visits.
- **Not done**: a "Files" tab (the profile is one page, so it is a section); linking a file to a visit from the visit
  sheet (the column and the datasource take `visit_id`); an automatic resize of thumbnails (an image is downloaded to
  show it); freeing storage when a file is removed.

### 9. Permissions per person, patient-files permission, website-request replies (agent `core-4`)

**A. Per-member overrides (owner decision: open or close things for a role AND for a specific person).**
- `members.permission_overrides` `{key: "allow" | "deny"}` (a key left out = as the role). `members.effective_permissions`
  `{key: true}` = role + allows − denies, **deny wins**, a key whose requirement is closed goes too; the owner and
  Synapse-team roles ignore overrides. Kept by triggers (member insert/update, role permission change) from ONE SQL
  rule `public.effective_permissions(role_perms, role_key, overrides)`; the Dart mirror is
  `lib/core/auth/domain/entities/effective_permissions.dart` (same tests both sides).
- **Every reader uses the effective set**: `has_permission` (so every RLS policy, RPC guard and Edge Function),
  `member_has`, `my_orgs_with_any` (money SELECT policies), `_money_hold` / `_money_hold_check` (money holds),
  `approver_ok`, `doctor_owed_lines`, `record_money` / `record_expense` / `record_doctor_money` / `record_vendor_bill`,
  `save_payment_schedule`, `staff_assert_manager`; every PowerSync parameter query (money, audit, alerts, web requests,
  inbox, automation, ads, growth, files) reads `m.effective_permissions`. pgTAP `031_member_overrides` (test 24) fails
  if a function reads `r.permissions` for a member again — **new code: call `has_permission` / `member_has`, never
  join roles for a member's permission**.
- Writing: `set_member_permissions(p_member, p_overrides)` only: needs `roles.edit`; never your own (`own_permissions`);
  never the owner (`owner_protected`); every key the member newly gets must be held by the caller
  (`not_allowed_escalation`); an allow must bring its requirements (`missing_dependency`); `reports.money_ads` stays
  owner-only. Only differences from the role are stored. Audited as `role_changed` on `members` (diff
  `{kind: permission_overrides, before, after}`). Moving a member to another role clears their overrides.
- **Limits stay per role** (discount cap, edit days, branches, payout caps): they are numbers on the role, not
  open/close switches; a person who needs other limits gets their own role (copy role).
- Takes effect: server at once; PCs at their next sync (members row + streams); the app recomputes at sign-in, team
  enter, PIN unlock (from the synced role + overrides, else the set saved at sign-in) and live while unlocked
  (`watchCurrent` → "your role changed" banner).
- UI: Settings › Team › member › **صلاحيات خاصة** (three-state per permission, grouped like the role editor; "مختلف
  عن الدور في n صلاحيات"; "رجّع للدور"); the member row shows the same line; Roles list and the role editor show
  "n لهم صلاحيات خاصة".

**B. `patients.files` (X-rays, photos, consents, lab slips).** Needs `patients.view`. Default ON: owner, branch
manager, doctor, room assistant, receptionist; OFF: accountant, cashier. Live roles updated by that rule; custom roles
get it when they record visits or use the room. **One definition, both sides use it:**
`can_read_patient_files(org)` = patients.view + patients.files; `can_write_patient_files(org)` = patients.files +
(patients.edit or visits.record). Used by: `patient_files` RLS, `merge_row` (file rows), Storage policies (folder
`patients`), the R2 gate `_clinic_file_may` (agent files-r2: `clinic_file_begin/open/remove`), the PowerSync stream
`files` (the list no longer reaches the accountant). App: profile Files section, card "Files" buttons and timeline
"file added" lines follow it (`PatientFilesAccess`).

**C. Website request replies.** After Confirm (book sheet saved, or held place confirmed) or Decline on the Desk line,
a dialog shows the ready WhatsApp message — to the number's primary owner, naming the patient when booked for someone
else; confirmed: day / time / doctor / branch + map link; declined: the reason + the booking page link — with [Send on
WhatsApp] (WhatsApp Web; or the person's inbox conversation with the text copied when the inbox has one) and [Skip];
"don't ask again on this PC" (re-enable in Settings › Clinic rules › Replies to website requests). A refused WhatsApp
consent / do-not-message shows "call instead" + copy number. Texts (ar/en) and the two links are the owner's
(`settings.web_replies` through `set_clinic_rules`); a line whose word has no value is dropped. Opening the message to
send writes `events.whatsapp_reply_sent` (timeline line). Nothing is sent automatically.

### PowerSync (owner step, pending)

`contacts` gains `stage, stage_at, stage_manual, stage_reason, stage_note, stage_set_by, stage_set_at, last_touch_id,
owner_member_id, phone_relation, phone_preferred`, and the new table `phone_owners` is synced. They are added to
`powersync/sync-config.yaml`; until the owner deploys it, PCs keep working and
work the stage out locally with the same rule. Also pending (core-3): `members.assists_doctor_id` (the staff list and
the PIN unlock read it) and the table `patient_files`; without the deploy the assistant link and the files stay on
the PC that wrote them. Also pending (core-4): `members.permission_overrides` column, every permission-gated stream
now reads `members.effective_permissions`, and the new `files` stream (patient_files moved out of `clinic`).

---

## Stories done in this round (app side)

- **Reception, a lead calls back**: the patient list shows each person's stage (New, Contacted, Booked, In treatment,
  Dormant, Not interested; plain "Patient" is not repeated on every row); the filter sheet filters by stage and saved
  views keep it. On the profile: "Mark as contacted", "Not interested…" (reason from the journeys' list + note,
  online, audited), "Back to automatic stage".
- **Shared numbers**: the profile's "Numbers" section shows each number as "own number" or "through <owner>
  (son / wife …)", the preferred number, and everyone on the main number (owner first) with their stage; "Make
  primary owner" (same family / number changed hands) is one online action. A person created by a website form or
  call under another name on a known number shows "Who is this?" on the list and a panel on the profile: same person
  (opens the merge on both records) or someone else (pick the relation).
- **Registering with a number that exists**: same person (open it) / family member with a relation / the number
  changed hands (works offline: the others lose the number, the server moves the ownership).
- **Possible duplicates**: "Possible duplicates (n)" on the patient list → pairs on one number with compatible names
  → "Merge…" opens the merge already comparing the two, or "Not the same: family".
- **Doctor, treatment plan** (dental first): on the profile, "New plan" (name, doctor) → "Add step" (service or words,
  FDI tooth chart with permanent / milk teeth, the visit it belongs to, estimate per tooth) → "Patient accepted" or
  "Patient declined…" with a reason → steps ticked done / "Not needed" → the plan finishes by itself. Accepted plans
  with steps left make the person "In treatment".
- **Owner / receptionist, follow-up board**: above the patient list, one chip per leak with its count: new leads not
  booked (last 14 days), gone quiet (older leads), no-shows not rebooked, examined but plan not answered, plans not
  finished with nothing booked, recall due (6 months). A tap shows the list, where "Enter into a flow" and the other
  bulk actions work on everyone in it.

## Daily story walkthrough (round 2, an Egyptian dental clinic; from code and targeted tests)

- **Owner, first run**: setup guide → clinic kind (dental) → doctors and hours → services and prices → team with
  roles → this PC. Settings search finds every page. Checked: no "coming soon" left in the rail (every destination is
  live), no English left in the Arabic files (only the app name, "Excel" and a sample link), every untranslated key
  falls back to nothing missing (all five files hold every key).
- **Receptionist, morning (Reception desk)**: the desk lists today's doctors; with none working it said "open
  schedules" with nothing to tap → now has the button (W-03). A phone call: F3 → Book → new patient → the person is
  now recorded as coming by phone, so the 360 card and the reports say "Phone call", not "At the clinic" (W-01). A
  walk-in: Queue → walk-in → register stays "At the clinic".
- **Receptionist, a lead calls back**: search the number → the primary owner first (F-10) → profile → the card's
  next step ("Not booked yet: call and book") with Call → "what came of the call?" → saved on the timeline; Book from
  the card; a task "call back Thursday" lands in Reception's calls.
- **Doctor (room-only role)**: the Room page is their only page. They could not record the visit nor open the
  patient's file (and so never saw or proposed a treatment plan) → the room now has **Record visit** and **Open
  file**, and a room-only member may open one patient's file and their own panel (not the patient list) (W-02).
  Alerts showed raw codes ("allergy") in the Arabic room → words (W-04). Recording the visit: teeth on the chart,
  "From the treatment plan" chips, the step ticks itself (F-07).
- **Room assistant**: "Lab cases" on the Room page (late in red, back waiting for try-in), tap opens the patient;
  the lab editor on each plan step (F-08). An assistant not linked to a doctor sees the lab cases and a message that
  says where the owner fixes it (W-05), but see W-06.
- **Accountant / owner money**: the card shows balance and instalments only for money roles (readiness rule).
- **Web build (app.bondxtech.com)**: receipts printed without the clinic logo because the logo cache wrote a file
  (no files on the web) → kept in memory there (W-07); the voice-calling panel (voice files on the PC) is hidden on
  the web instead of failing (W-08).

## Findings

| # | Severity | Where | Finding | State |
|---|---|---|---|---|
| F-01 | High | Patients search | Words in another order / phones with spaces or +20 were not found | Fixed (add4ad6) |
| F-02 | High | Person API | `person_set_stage` / `person_assign` failed: their audit actions were not allowed by `audit_log_action_check` | Fixed: the check now allows the four actions (`20270560011200_..._destructive.sql`, applied); `_audit_safe` stays as a guard |
| F-03 | High | Person API | Same first name = same person merged brothers / cousins on one number | Fixed (token-prefix rule, 20270560011300) |
| F-04 | High | Person API | One number = one person; families share numbers | Fixed (primary owner model, 20270560011000) |
| F-05 | Medium | Stage / reports | "Came" counted tickets only; an appointment marked arrived did not count | Fixed (`person_attended_at`, one definition) |
| F-06 | Medium | Messaging | A WhatsApp profile name was used as evidence of a different person | Fixed (nickname → primary owner) |
| F-07 | Medium | Visits | The tooth chart was not on visit recording, and a recorded visit did not tick the plan's step | Fixed: "Teeth" beside each service's site field opens the FDI chart; "From the treatment plan" chips add a step's service + teeth; saving the visit ticks every accepted-plan step done on the same service and teeth (`PlanVisitTicks`, same transaction, offline) and finishes the plan when nothing is left |
| F-08 | Medium | Plans | Lab dates (sent / due / received / try-in) were stored per step but had no editor | Fixed: "Lab" on each step (lab picked from the clinic's lab vendors or typed, four dates, back-before-sent refused, link to the lab's account and bills in Expenses > Vendors); "Lab cases" on the Room page for who records visits (late in red, back waiting for try-in) |
| F-09 | Low | Inbox (agent meta) | A conversation from a shared number should open on the primary owner with "People on this number"; reminders about a child should go to the owner naming the child, one message per number | Contract in section 6 (`phone_people`, `person_reach`); app/inbox part belongs to meta |
| F-10 | Low | Patient search | Searching a number listed everyone on it, but not owner first | Fixed: owner, then people holding the number, then people reached through it |
| W-01 | Medium | Booking by phone | A patient registered while booking a phone call was stored as "walk in": first-touch and reports lied | Fixed (`RegisterPatientParams.source`, book sheet passes `call` / `whatsapp`) |
| W-02 | High | Room (doctor, assistant presets) | Room-only roles could not record the visit or open the patient's file, so treatment plans and history were unreachable for doctors | Fixed: Record visit + Open file in the room; room-only members may open `/patients/<id>` (with patients.view) and `/me` |
| W-03 | Medium | Reception desk | Empty desk said "open schedules" with no button | Fixed: "Open doctors' hours" |
| W-04 | Medium | Room | Alerts shown as raw codes (English) in the Arabic UI | Fixed (alert words) |
| W-05 | Low | Room | "Not linked to a doctor. Ask the owner." gave no next step | Fixed: says Settings › Team |
| W-06 | High | Team / Room | A member can be linked to one doctor and a doctor to one member (`members_org_doctor_uniq`), so the assistant preset (room-only) can never be linked to the doctor they assist: their Room page is always "not linked" | Fixed (core-3): `members.assists_doctor_id` (several assistants per doctor, null = nobody in particular), set in Settings > Team ("Assists doctor") through `staff_set_assists_doctor` (staff.manage, audit `assistant_set`); `CurrentMember.roomDoctorId` (own doctor, else assisted) opens the Room page and the Queue line of that doctor; `merge_row` room guard accepts the assisted doctor; the pay statement button stays the doctor's only. PIN unlock now carries the doctor link too (it did not before). Migrations `20270560040000`, `…0300`; pgTAP `assists_doctor` 9/9. PowerSync pending |
| W-07 | Medium | Web build | Clinic logo cache wrote a file (throws on web): receipts without logo | Fixed (in-memory on web) |
| W-08 | Low | Web build | Voice calling panel installs a voice file (throws on web) | Fixed (hidden on web) |
| W-09 | Medium | Web build (agents meta, accounts) | `InboxMediaStore.open` writes a temp file, `ExpensePhotoView` / `BillPhotoField` use `Image.file(File(path))`: both throw on the web | Fixed (core-3): shared `FileOpener` (bytes: Blob link on the web, temp file on devices), `KeptImage` (from bytes), `UploadQueue` keeps files in memory on the web; inbox media, bill photo field and expense photo view switched to them |
| W-10 | Low | Desk golden tests | `desk_page_golden_test` fails before and after this round on SDK 3.50 (CI pins 3.47.9) | Open (core-3): the desk golden differs by 7-9% on SDK 3.50 (tolerance 1%); not regenerated here because CI pins 3.47.9. Re-generate on CI's SDK |
| W-11 | Low | Visit sheet | The "Teeth" button shows for every clinic kind (a dermatology clinic sees it too) | Fixed (core-3): `DentalScope` (clinic kind dental or a service of a `dentistry` specialty) decides the "Teeth" button on the visit sheet; patient files show the tooth chart only where teeth make sense |
| W-12 | Medium | Person card | Files on a person (X-rays, consent forms) have no store: the card and timeline cannot show them | Fixed (core-3): `patient_files` (migration `20270560040200`), see "Patient files" below. PowerSync pending |

## Decisions for the owner to confirm

- The stage is worked out from real events (server column, same fallback on the PC); only "Not interested" and
  "Contacted" are set by hand, and any new inbound message, booking or visit overrides "Not interested".
- Shared numbers: a messaging profile name never decides who someone is; an unexplained other name from a form / call
  is a new person on the number waiting for reception ("Who is this?").
- Changing a number's owner (family or changed hands) from the profile is online only; choosing "changed hands"
  while registering works offline.
- `phone2` is always the person's own number; the relation applies to the main number.
- Treatment plans use the `visits.record` permission; prices on plans are estimates per tooth (money is billed on
  the visit as before).
- The person card's next step is one fixed order (request → confirm → call back → lead → plan answer → next plan
  step → instalment → balance → recall); recall after 6 months. A call task from the card goes to Reception's calls.
- A plan step with teeth is ticked by a visit only when the visit names all its teeth (no partial ticks); a step
  without teeth is ticked by any line of its service.
- Room-only members (doctor, assistant presets) may open a single patient's file but not the patient list.
- Follow-up board thresholds: leads "gone quiet" after 14 days, recall after 6 months, dormant after 12 months
  (`organizations.settings.crm.dormant_months`).
- (core-4) Per-person permissions: deny wins; a closed requirement closes what needs it; limits stay per role; a role
  change clears the person's overrides; only a member with `roles.edit` edits them, never their own, never the owner.
- (core-4) `patients.files` is off for the accountant and cashier presets; custom roles got it only if they record
  visits or use the room. Writing files needs it too (plus edit or visits.record).
- (core-4) Website-request reply: offered every time by default (per-PC "don't ask again"); the patient-facing text is
  editable in the dialog before sending; logged when opened to send (we cannot know it was really sent).
