# Feature Specification: Data Center (Nothing Is Deleted Automatically; Review, Delete, Hide or Archive to Cloudflare R2)

**Feature Branch**: `021-data-center` (work on the current branch; nothing committed by this spec)

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "Owner decisions (Karim, 2026-11-25): 'Never delete anything automatically.' Every
retention rule in the system must stop deleting by itself. Instead the system detects what is due for deletion and
shows it in the admin dashboard (the Synapse team's console `admin/index.html`); the owner reviews and CONFIRMS.
Nothing is removed without that confirmation. For each due item or group the admin chooses one of three actions: (1)
hard delete; (2) soft delete (hidden from the app, kept in the database); (3) compress and archive to Cloudflare R2,
verify the upload, then delete from Supabase (restorable later from R2). The new Gemini call log (`ai_calls`) is kept
at least 1 year, then follows the same confirm flow. Everything must be auditable (who confirmed what, when, how many
rows, which archive object). Admin console: a 'Data center' page with totals per table, due groups with
counts/size/oldest/newest, a preview of sample rows, the three actions with a confirmation dialog (typed confirmation
for hard delete), progress, history/audit, R2 settings, and a nightly summary on the console home ('X groups need your
decision'). An optional per-rule 'auto-approve' defaults OFF (owner said always confirm). Collect all owner decisions
and actions into one Egyptian-Arabic list at the end; don't stop for each."

## Sources

- **The owner's decision of 2026-11-25** (above) is binding. It overrides every "life rule" / "Retention" line written
  in specs 016–019 and `docs/SUPABASE.md` (Slices 016–019): those rules keep their **ages** (they say *when* rows become
  due) but lose their **delete** (only a confirmed action removes anything).
- **The live code** (inventory in [research.md](research.md) §B): **21 automatic removals**, all inside the nightly
  job `growth_nightly`, **all live on dev** (checked on dev 2026-11-25: the live function holds 19 `delete from` and the
  019 marker): row deletes in 18 tables (016–019; two of them summarised into monthly counts first), pg_cron's own run
  history, and 2 column clears. None in Edge Functions; none in the app beyond device-local copies.
- **The Gemini call log** (`ai_calls`, migration `20270110100000_ai_log`, applied on dev 2026-11-25): already written
  for this spec: `retention_until = created_at + 1 year`, `deleted_at`, `archived_at`, `archive_ref`, "nothing deletes
  rows automatically; a later admin 'data center' (separate spec) lists rows past retention for a manual hard delete,
  soft delete (deleted_at) or archive to Cloudflare R2". Its reviewers' grades (`ai_call_reviews`) point at it.
- **The admin console** (`admin/index.html`, `specs/admin-console/plan.md`): platform admins only; pages Overview,
  Clinics, Admin activity, Switches, Engine and spend, AI log, Ads events, Synapse team; actions through
  `platform-admin`; every action in `platform_audit`. The platform **owner** flag (`platform_admins.is_owner`) exists
  since 016.
- **Constitution 1.4.0:** II (offline-first; the admin console is an allowed online exception), IV (the database is
  the authority; secrets only on the server; `docs/SUPABASE.md` updated with every backend change), V (nothing is lost;
  sensitive actions need a reason and an audit row), X (few tests for the growth engine; deletion is risky and is
  tested), XI (scope discipline; near-zero running cost).

## Baseline: what the system does today

| Today | Gap this spec closes |
|---|---|
| Every night `growth_nightly` deletes rows past their age in 18 tables (raw WhatsApp bodies 7 days, the engine's queue 7 days, rule fires 90 days, flow sends and ended runs 12 months, step statistics and spend 24 months, ad spend 25 months, …) and clears two columns; pg_cron history is trimmed to 7 days. Nobody is asked and nothing is kept. | The owner's rule: nothing goes without his confirmation, and he chooses how it goes. |
| 019's night patch (`20270105100610_growth_nightly`) added four more deletes; it is live on dev although the runbook still says "not applied". | Its four rules become "due" rules like the others; the runbook is corrected. |
| The AI log keeps every call and says "a later data center" will handle rows past one year. | That data center. |
| The console shows no storage figures: nobody knows how big each table is or what grows. | Totals per table and what is due, every morning. |
| No off-site copy of old data exists; a deleted row is gone. | Archive to Cloudflare R2 with a verified copy and a way back. |

## Clarifications needed

None remain open in the text. By the owner's instruction (build on, collect decisions at the end), choices that
change scope or safety were set to the safer recommended answer and are listed in the owner's list at the end: who may
confirm (the platform owner only, item 6), what "soft delete" means for tables without a "hidden" mark (rows moved to a
server-only store inside the database, item 3), how far restore goes (whole batches back into their table, item 8),
and whether the purely technical logs may be cleaned without asking (no: auto-approve exists per rule but is off
everywhere, items 1–2).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Nothing is removed by itself any more; the owner sees what is due (Priority: P1)

From the day this story ships, the nightly job removes nothing. Instead, every night the system checks each data rule
("raw WhatsApp bodies older than 7 days", "AI calls older than one year", …) and records, per clinic and per month,
the groups of rows that are now **due**: how many rows, roughly how much space, the oldest and the newest row, since
when they are due. Karim opens the console's new **Data center** page and sees, for every table, its total rows and
size and how much of it is due, and the list of due groups waiting for his decision. The console's Overview shows one
line every morning: **"12 groups (48,300 rows, about 95 MB) need your decision"** with a link to the page.

**Why this priority**: it is the owner's rule itself. Until it ships, rows are still being deleted every night without
him. It is also safe on its own: it only stops deleting and shows.

**Independent Test**: on dev, seed old rows into every table with a rule (research §B), run the nightly job, and see
that no row was removed (counts before and after equal) and that the Data center lists one due group per clinic,
table and month with the right counts, oldest and newest; run the job again and see no duplicate group.

**Acceptance Scenarios**:

1. **Given** 10,000 raw WhatsApp bodies older than 7 days, **When** the night passes, **Then** all 10,000 are still in
   the database and the Data center shows them as due, grouped by clinic and month.
2. **Given** the nightly job ran yesterday and today, **When** the page opens, **Then** each due group appears once,
   with today's count (rows that became due since yesterday are added to their month's group).
3. **Given** rows that are not yet due, **When** the page opens, **Then** they appear only in the table's total, never
   in a due group.
4. **Given** a table with no rule (money, visits, patients, the audit logs), **When** the page opens, **Then** it shows
   its total with "kept forever (no rule)" and never a due group.
5. **Given** the console's Overview, **When** due groups are waiting, **Then** it shows "N groups need your decision"
   with rows and size; **When** none are waiting, **Then** the line says "Nothing is waiting for you".
6. **Given** a due group, **When** Karim opens it, **Then** he sees up to 20 sample rows (the oldest first), with long
   text cut and secrets never shown, and the rule that made them due.
7. **Given** the nightly job fails half way, **When** the next night runs, **Then** the groups are complete again and
   one failure line is in Admin activity.

---

### User Story 2 - The owner confirms a hard delete or a soft delete, and every step is recorded (Priority: P1)

On a due group (or several selected together) Karim chooses **Delete for good** or **Hide (soft delete)**. A dialog
says what will happen in plain words, how many rows, from which clinic and month, and whether the rows are on clinic
PCs (they will disappear from them too). **Delete for good** needs a reason and the number of rows typed exactly;
**Hide** needs a click. After he confirms, the work runs in small steps in the background; the page shows progress
(rows done of rows confirmed) and he may leave the page. When it ends, the group moves to **History**: who confirmed,
when, the action, the rows confirmed and the rows actually removed, how long it took, and the reason. A hidden group
can be **brought back** from History at any time.

**Why this priority**: without it the database only grows; the free plan's database limit is 500 MB and raw WhatsApp
bodies alone can add tens of megabytes a month per busy clinic (research §B).

**Independent Test**: on dev, confirm a hard delete of one seeded group and a soft delete of another; see the rows
gone from the table, the soft-deleted rows kept in the database and absent from every app screen and device, the
history lines with the right actor and counts, and the soft-deleted group restored with every row equal to the
original.

**Acceptance Scenarios**:

1. **Given** a due group of 4,812 rows, **When** Karim chooses "Delete for good" and types 4812 with a reason, **Then**
   the 4,812 rows are removed in steps, and History shows "Delete for good · 4,812 of 4,812 · Karim · reason".
2. **Given** he types a different number, **When** he presses Confirm, **Then** the button stays disabled and says
   "Type 4812 to confirm".
3. **Given** a confirmed group gained 30 newly due rows before the work started, **When** the work runs, **Then** it
   removes only the rows that were due when he confirmed, and the 30 form a new due group.
4. **Given** the rows matching the confirmed group are more than he confirmed (data changed), **When** the work sees
   it, **Then** it stops before removing anything more and the group says "Count changed — confirm again".
5. **Given** a group whose rows are on clinic PCs (for example step statistics), **When** the dialog opens, **Then** it
   says "These rows are also on the clinic's PCs; they will disappear from their reports".
6. **Given** a soft delete, **When** it ends, **Then** the rows no longer appear in the app or on any device, are still
   in the database, and History offers **Bring back**.
7. **Given** **Bring back** on a hidden group, **When** it ends, **Then** every row is back exactly as it was, History
   records who and when, and the rows are not proposed again for 90 days.
8. **Given** the work is interrupted (a deploy, a timeout), **When** the next minute comes, **Then** it continues
   where it stopped; no row is removed twice and none is skipped.
9. **Given** a rule whose rows must be summarised first (tag history, conversation ratings), **When** its group is
   deleted, archived or hidden, **Then** the monthly counts are written in the same step as the rows leave, exactly as
   today.
10. **Given** a user who is a platform admin but not the platform owner, **When** they open the Data center, **Then**
    they see everything but every action button says "Only the platform owner can confirm".

---

### User Story 3 - The owner archives old data to Cloudflare R2, verified, before it leaves Supabase (Priority: P1)

In **Data center › Settings** Karim enters the Cloudflare R2 details once (account id, access key id, secret, bucket)
and presses **Test**: the system writes, reads back and removes nothing but a small test file, and says "Connected".
On a due group he chooses **Archive to R2**. The rows are written in compressed files to the bucket, each file is read
back and checked (same fingerprint, same number of rows), and only then are those rows removed from Supabase. History
shows the archive's place in the bucket, the number of files, the size before and after compression and the
fingerprint. If anything does not match, nothing is removed and the group says what went wrong.

**Why this priority**: it is the owner's preferred way to free space without losing anything; most groups (raw
bodies, sends, AI calls) are expected to go this way.

**Independent Test**: with a test bucket, archive one seeded group of 12,000 rows; see 3 files plus a manifest in the
bucket under the expected path, each file's fingerprint and row count equal to History, the rows gone from the
table; break the secret and see a new archive fail with "R2 refused the key" and no row removed.

**Acceptance Scenarios**:

1. **Given** R2 settings saved and tested, **When** Karim archives a group, **Then** History shows "Archived · 12,000
   rows · 3 files · 9.4 MB → 1.1 MB · v1/dev/<clinic>/wa_raw_events/2026-10/<batch>/".
2. **Given** an upload whose read-back fingerprint differs, **When** the check runs, **Then** no row of that file is
   removed, the group is marked "Archive check failed", and a retry starts from that file.
3. **Given** R2 is not configured, **When** the dialog opens, **Then** "Archive to R2" is disabled with "Set up R2
   first (Settings)".
4. **Given** the secret is wrong or the bucket is missing, **When** Test is pressed, **Then** it says which ("key
   refused", "bucket not found") and nothing else changes.
5. **Given** a confirmed archive is half done when the function stops, **When** it runs again, **Then** it continues
   from the first file not yet removed; a file already uploaded is checked again, not written twice.
6. **Given** a group was archived, **When** anyone looks at the bucket, **Then** each archive has a manifest naming
   the table, clinic, month, columns, rows, files and fingerprints, readable without Synapse.
7. **Given** the R2 secret, **When** it is saved, **Then** it is never shown again, never logged, and only its last
   four characters and the date it was saved are visible.

---

### User Story 4 - The owner looks inside an archive and brings it back (Priority: P2)

In History, an archived group offers **Look inside** (the first 50 rows of the archive, read-only, from R2) and **Bring
back**. Bringing back downloads the files, checks each fingerprint, and puts the rows back into their table; rows that
already exist are left as they are and counted. The restored rows are not proposed again for 90 days. The archive
stays in R2.

**Why this priority**: an archive nobody can read or restore is a deletion with extra steps. Restore is rare, so it
comes after the actions.

**Independent Test**: archive a seeded group, then **Look inside** (50 rows equal to the originals) and **Bring back**
(every row back, equal to the original; a second Bring back adds nothing and says "all rows were already there").

**Acceptance Scenarios**:

1. **Given** an archived group of 12,000 rows, **When** Bring back ends, **Then** the table has the 12,000 rows again,
   History shows "Brought back · 12,000 · 0 already there · Karim", and the archive files are unchanged.
2. **Given** an archive file whose fingerprint no longer matches, **When** Bring back runs, **Then** it stops before
   that file, keeps the rows already restored, and says which file is damaged.
3. **Given** the clinic of an archive was deleted from Synapse, **When** Bring back is pressed, **Then** it is refused
   with "This clinic no longer exists"; Look inside still works.
4. **Given** the table gained or lost a column since the archive, **When** rows are brought back, **Then** missing
   columns take their defaults and extra ones are ignored, and the restore says so.

---

### User Story 5 - The AI call log is kept at least a year, then follows the same flow (Priority: P2)

Every Gemini call stays at least one year. After that its calls appear as due groups (per month, platform-wide, since a
call may serve several clinics). **Archive to R2** keeps a short line per call in Supabase (when, model, outcome,
tokens, clinics, where the full call is archived) so the AI log's agreement figures and the reviewers' grades keep
working; the full text (source, request, answer) goes to R2. **Hide** marks the calls hidden (the AI log already skips
hidden calls). **Delete for good** removes the calls with their reviewers' grades.

**Why this priority**: the owner named it; the first calls become due only in November 2027, so it can follow the
first three stories.

**Independent Test**: seed calls 13 months old with reviews; archive a month and see the short lines remain with
"archived" and the agreement figures unchanged; hard-delete another month and see calls and reviews gone; try to
confirm calls younger than one year and see it refused.

**Acceptance Scenarios**:

1. **Given** calls created 11 months ago, **When** the nightly check runs, **Then** they are not due.
2. **Given** a rule edit that would make calls due before one year, **When** it is saved, **Then** it is refused
   ("AI calls are kept at least one year").
3. **Given** an archived month, **When** the AI log opens a call of it, **Then** it shows the short line and "Full call
   archived in R2 · Look inside".
4. **Given** a hard delete of a month whose calls have reviewers' grades, **When** it runs, **Then** the grades of
   those calls are removed first and counted in History.

---

### User Story 6 - The owner tunes the rules: ages, defaults, postpone, and the auto-approve switch (Priority: P3)

In **Data center › Rules** Karim sees every rule: table, what makes a row due ("older than 12 months"), the default
action, whether rows are on clinic PCs, the rows due now and whether auto-approve is on. He can change the age (never
below a floor set by Synapse), the default action, turn a rule off (nothing becomes due), **postpone** a due group
("Not now" for 30, 90 or 365 days) and turn **auto-approve** on for a rule: then, every night, its due groups are
handled with the rule's default action without asking, and each one is still recorded in History as "auto-approved".
Auto-approve is **off for every rule** and turning it on needs a typed confirmation.

**Why this priority**: the defaults copy today's ages, so the page works without any tuning; this is comfort.

**Independent Test**: change the raw-bodies age to 30 days and see due counts change the next night; postpone a group
and see it disappear until its date; turn auto-approve on for pg_cron's history and see its next group archived or
deleted at night with an "auto-approved" History line; turn it off again.

**Acceptance Scenarios**:

1. **Given** a rule set to 3 days below its floor of 7, **When** saved, **Then** it is refused with the floor.
2. **Given** auto-approve on for a rule with default "Archive to R2" while R2 is not set up, **When** the night runs,
   **Then** nothing is done for that rule and the Overview says "Auto-approve waiting for R2".
3. **Given** a postponed group, **When** its date passes, **Then** it is due again with its new count.
4. **Given** any rule change, **When** saved, **Then** Admin activity shows who, when, the old and new values.

---

### Edge Cases

- **A row becomes due while a group of the same month is being worked on**: the confirmed batch carries a fixed upper
  bound (the moment of confirmation); the new rows wait for the next night's group.
- **Rows pointed at by other rows** (a send by a call task, a run by its sends, an AI call by its grades): the work
  handles the dependants first in a fixed order per rule (unlink, then remove), exactly as the nightly job does today;
  a run that still has sends is not due (today's rule).
- **Two people press Confirm on the same group**: the second is refused ("already confirmed by …").
- **The same group in two batches**: impossible; a group belongs to one open batch at a time.
- **A clinic is deleted** (manual, typed, in the console) while it has due groups or open batches: its groups and
  batches close as "clinic deleted"; its archives stay in R2 and can still be looked inside.
- **A month spans the clocks of several clinics**: months are by the row's own time in UTC; the page says so.
- **R2 is slow or down**: a file upload is retried 3 times with growing waits, then the batch pauses as "R2 not
  answering"; nothing is removed for files not verified.
- **The archive is larger than one function run can handle**: the work is split into files of at most 5,000 rows or
  8 MB uncompressed, each verified and removed on its own; a batch may take many runs.
- **A soft-deleted row must come back while new rows with the same key exist**: the existing row wins; the restored
  count says how many were already there.
- **The nightly job finds a group too large to count quickly**: counts are by index; the page shows "about" for size
  (from table statistics), never for rows.
- **Device copies**: PCs drop synced rows that leave their window (30 days of messages, 90 days of runs, 13 months of
  spend); this is a copy leaving a device, not data leaving Synapse, and it stays automatic.
- **Work that removes rows as part of a normal action** (a tag ends, an approval covers a flag, duplicate ad outcomes
  merged when two people are merged, a clinic deleted by the owner with typed confirmation) is not a retention rule and
  stays as it is (owner list item 13).
- **The switch**: a platform switch "data center" pauses all confirmed work (not the nightly check) for an emergency;
  resuming continues every batch where it stopped.

## Requirements *(mandatory)*

### Functional Requirements

**No automatic removal**

- **FR-001**: No scheduled job, trigger or function MUST remove rows or clear stored values because of their age. The
  21 automatic removals of the inventory (research §B) MUST be replaced by data rules that only mark rows as due.
- **FR-002**: Device-local copies that leave a device because they left its sync window, temporary files and
  device-only settings MUST stay as they are (they are copies, not data).
- **FR-003**: Removals that are part of a normal business action (inventory §C) MUST stay as they are; they are not
  data rules.
- **FR-004**: Every future table with a life rule MUST register it as a data rule; a delete in a scheduled job MUST be
  refused in review (runbook convention).

**Rules and due groups**

- **FR-005**: Each data rule MUST name its table, what makes a row due (an age on one time column, plus the fixed
  conditions of today's rule such as "ended" or "closed"), its floor (the shortest age allowed), its default action,
  the actions allowed, whether its rows are on devices, its fixed preparation steps (summaries, unlinking dependants),
  whether it is on, and whether it is auto-approved.
- **FR-006**: The initial rules MUST copy today's ages exactly (research §B), with `ai_calls` at one year.
- **FR-007**: Every night the system MUST compute, per rule, clinic (or "platform" for tables without a clinic) and
  calendar month (UTC) of the time column, a due group: rows due, estimated bytes, oldest and newest time, first seen
  as due, last checked. A group MUST be unique per rule, clinic and month and updated in place.
- **FR-008**: Rows that are postponed, brought back in the last 90 days, or inside an open batch MUST NOT be counted
  in a due group.
- **FR-009**: The nightly check MUST never remove anything and MUST finish in under 5 minutes for 10 clinics with 12
  months of data.

**Actions**

- **FR-010**: For one group or several selected groups, the platform owner MUST be able to confirm one action: delete
  for good, hide (soft delete) or archive to R2. Other platform admins MUST see everything and confirm nothing.
- **FR-011**: Delete for good MUST require a reason (3–300 characters) and the exact number of rows typed. Hide and
  archive MUST require a confirmation click; a reason is optional.
- **FR-012**: A confirmed batch MUST record who, when, the action, the groups, the rows counted at confirmation and a
  fixed upper bound of time; the work MUST never remove a row outside these groups and that bound, and MUST stop with
  "count changed" when the matching rows exceed the confirmed count.
- **FR-013**: The work MUST run in steps (at most 5,000 rows per step), continue after any interruption without
  removing a row twice or skipping one, and allow only one worker per batch at a time.
- **FR-014**: Hide MUST remove the rows from every app screen, every report and every device, and keep them in the
  database exactly; for a table that has a "hidden" mark (`ai_calls`) it MUST set that mark; for the others it MUST
  move the rows into a server-only store inside the database.
- **FR-015**: Archive MUST write the rows as compressed files to R2 with a manifest, read each file back and check its
  fingerprint and row count, and only then remove exactly those rows; a file that fails its check MUST remove nothing.
- **FR-016**: Preparation steps MUST run in the same step as the removal (monthly summaries written, dependants
  unlinked or removed first, in a fixed order per rule).
- **FR-017**: A platform switch MUST pause all batch work; the console MUST show "Paused".

**Restore and look inside**

- **FR-018**: A hidden group MUST be brought back by the platform owner into its table, row for row.
- **FR-019**: An archived group MUST offer a read-only view of its first 50 rows and a bring-back into its table after
  checking each file's fingerprint; existing rows MUST be kept and counted; a deleted clinic's archive MUST NOT be
  brought back.
- **FR-020**: Rows brought back MUST NOT be due again for 90 days.

**R2 settings**

- **FR-021**: The platform owner MUST be able to save the R2 account id, access key id, secret and bucket, and test
  them; the secret MUST be write-only (never shown, logged or returned), with its last four characters and save date
  visible.
- **FR-022**: Archives MUST be laid out by environment, clinic, table, month and batch, each with a manifest, so they
  can be read without Synapse.
- **FR-023**: Synapse MUST never delete anything in R2 by itself (no expiry rules, no delete action in this spec).

**AI call log**

- **FR-024**: `ai_calls` MUST be kept at least one year from creation; no rule change MUST make calls due sooner.
- **FR-025**: Archiving AI calls MUST keep a short line per call (time, purpose, model, outcome, tokens, clinics,
  archive place) so the AI log's lists, reviews and agreement figures keep working; hard delete MUST remove the calls'
  reviewers' grades first.

**Rules settings**

- **FR-026**: The platform owner MUST be able to change a rule's age (not below its floor), default action, on/off, and
  postpone a due group for 30, 90 or 365 days.
- **FR-027**: Each rule MUST have an auto-approve switch, off by default for every rule; turning it on MUST need a
  typed confirmation; an auto-approved batch MUST be recorded like any other with "auto-approved" as its confirmer and
  MUST NOT run a hard delete unless the rule's default is hard delete.

**Console**

- **FR-028**: The console MUST have a **Data center** page with tabs: Overview (totals per table: rows, size, due rows,
  due size, rule), Due (groups with selection, samples and the three actions), Running (progress), History (every batch
  with its record, Look inside, Bring back), Rules, Settings (R2).
- **FR-029**: The console's Overview MUST show the nightly summary: groups waiting, rows, size, and running or failed
  batches, linking to the page.
- **FR-030**: Samples MUST show at most 20 rows, oldest first, with each text value cut to 200 characters; secret
  columns (none today) MUST never be shown.

**Audit**

- **FR-031**: Every confirmation, every batch's end (done, failed, paused, cancelled), every bring-back, every rule
  change, every R2 settings change and test, every auto-approval and every nightly failure MUST write one line to the
  platform's admin activity log with who, when, what, rows and the archive place.
- **FR-032**: Batch records and their files list MUST be kept forever (they are the audit) and MUST themselves never
  be a data rule.

### Key Entities

- **Data rule**: one per table (and per kind for tables with two removal conditions): what makes a row due, floor,
  default and allowed actions, on devices or not, preparation steps, on/off, auto-approve.
- **Due group**: per rule, clinic (or platform) and month: rows, bytes, oldest, newest, first due, last checked,
  postponed until.
- **Batch**: one confirmed action over one or more groups: action, confirmer, reason, typed count, rows confirmed,
  upper time bound, state (waiting, running, verifying, done, failed, paused, needs confirmation again, cancelled),
  progress, rows removed, timings, error.
- **Archive file**: one compressed file of a batch: place in the bucket, rows, bytes before and after, fingerprint,
  first and last key, verified when, rows removed when.
- **Hidden row store**: rows moved by a soft delete, with their batch, table and the full row.
- **Hold**: rows not to be proposed again until a date (after a bring-back or a postpone).
- **R2 settings**: account, bucket, key id and the secret's place in the server's secret store; last test.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After this spec ships, a month of nightly runs removes **zero** rows: row counts of every table with a
  rule only grow until the owner confirms an action.
- **SC-002**: Every due group the night finds is visible in the console the next morning; the Overview line's numbers
  equal the sum of the groups.
- **SC-003**: For 100 confirmed batches in tests (hard, hide, archive, with interruptions at random steps), the rows
  removed equal the rows confirmed exactly, and no row outside the confirmed groups is touched.
- **SC-004**: Every archived file in tests is read back with an identical fingerprint and row count before its rows
  are removed; a damaged file removes nothing.
- **SC-005**: A hidden or archived group of 10,000 rows is brought back with every row equal to the original.
- **SC-006**: Karim reviews and confirms a month of due groups in under 10 minutes from the console.
- **SC-007**: Every action can be traced from the Admin activity log to who, when, what, how many rows and which
  archive file, for 100% of batches.
- **SC-008**: Archive storage stays within R2's free 10 GB for the pilot year (10 clinics).

## Assumptions

- **Ages stay as they are.** The rules' ages are today's (research §B); only removal changes. The owner may change them
  in the Rules tab.
- **Grouping by clinic and calendar month (UTC)** is the unit of decision: small enough to review, large enough not to
  flood the page (about 15–25 groups a month for 10 clinics).
- **Soft delete for tables without a "hidden" mark** moves rows to a server-only store inside the database (research
  R5): it hides them everywhere without touching every screen and report that reads those tables; it frees no space.
- **Archive format**: gzip-compressed JSON lines, one file per 5,000 rows, with a JSON manifest (research R9).
- **Restore scope**: whole batches back into their own table; no partial restore, no restore into another clinic or
  another project, no restore of a deleted clinic.
- **Who confirms**: the platform owner only (today Karim); other admins see.
- **Device copies** (the sync windows) stay automatic: they are copies, the server keeps the rows.
- **The clinic deletion** in the console (typed name, reason) stays a manual action of its own; archiving a clinic
  before deleting it goes to the backlog.
- **No Windows app screen changes.** The owner works in the admin console (an allowed online exception); the app only
  stops seeing rows the owner chose to remove or hide.
- **Tests are few** (constitution X): one database test file (no automatic removal, due groups, the three actions,
  interruption and resume, restore, ai_calls floor, rights) and one test of the R2 signing and file round trip.
- **Free plans**: R2's free tier (10 GB, 1 million writes, 10 million reads a month) covers the pilot (research R12).

## Dependencies

- `growth_nightly` as it is live on dev (016–019, including 019's M7b `20270105100610_growth_nightly`, found applied
  on dev on 2026-11-25 although `docs/SUPABASE.md` says "not applied").
- The AI call log M1 (`20270110100000_ai_log`, applied on dev); its audit part is independent.
- The admin console and `platform-admin` (016–019), `platform_audit`, the platform owner flag, Vault, `_engine_call`.
- A Cloudflare account with an R2 bucket and an API token (owner action, section B); stories 1, 2 and 6 need none.

## Out of Scope

- Deleting or changing anything in R2 from Synapse (archives are kept until the owner removes them in Cloudflare).
- Archiving a whole clinic before its deletion; exporting a clinic's data for the clinic.
- Retention of money, visits, patients, appointments, `events`, `audit_log` and `platform_audit` (kept forever; no rule).
- A query engine over archives (beyond Look inside); Parquet files.
- Legal data-subject requests (erasing one patient everywhere): a separate decision for the owner (backlog).
- Storage files (clinic logos) and Supabase backups.
- Any change in the Windows app.

## Owner decisions and actions (for Karim)

### أ. قرارات محتاجين تأكيدك (المقترح بين القوسين)

1. **مفيش أي مسح أوتوماتيك خالص، حتى للسجلات التقنية:** النصوص الخام اللي جاية من واتساب (٧ أيام)، طابور المحرك (٧ أيام)، وسجل تشغيل المهام المجدولة بتاع pg_cron (٧ أيام). كلها هتبقى «مستحقة» وتستنى تأكيدك زي الباقي. خد بالك: النصوص الخام لواتساب ممكن تبقى عشرات الميجا في الشهر لعيادة شغالة، والداتابيز المجانية ٥٠٠ ميجا بس. **(موافق — وهنعرضلك الحجم كل يوم)**
2. **زرار «موافقة تلقائية» لكل قاعدة موجود بس مقفول لكل القواعد.** لو فتحته لقاعدة، كل ليلة الحاجات المستحقة فيها تتعمل بالإجراء الافتراضي من غير ما نسألك، وتتسجل في السجل «موافقة تلقائية». فتحه محتاج تكتب تأكيد. **(مقترح: يفضل مقفول؛ لو حبيت تفتحه، يبقى لسجل pg_cron بس)**
3. **«المسح الناعم» = الصفوف بتختفي من البرنامج ومن الأجهزة ومن التقارير، بس بتفضل جوه قاعدة البيانات** في مخزن مخفي (أو علامة `deleted_at` في سجل الـ AI). يعني مش بيوفر مساحة، ويرجع بزرار. **(موافق)**
4. **الأرشيف على R2:** ملفات JSON lines مضغوطة gzip، ملف لكل ٥٠٠٠ صف، ومعاها manifest بيقول الجدول والعيادة والشهر والأعمدة والأعداد والبصمات. المسار: `v1/<البيئة>/<العيادة>/<الجدول>/<الشهر>/<رقم الدفعة>/`. **(موافق؛ Parquet مش دلوقتي)**
5. **التحقق قبل المسح:** بصمة SHA-256 للملف، وR2 نفسه بيرفض الملف لو البصمة غلط، وبعدين بننزّل الملف تاني ونعدّ الصفوف ونقارن. لو أي حاجة مش مطابقة، ولا صف بيتمسح. **(موافق)**
6. **مين يأكد:** صاحب المنصة بس (إنت). باقي فريق Synapse يشوفوا كل حاجة ومايقدروش يأكدوا. **(موافق)**
7. **المسح النهائي محتاج سبب + تكتب عدد الصفوف بالظبط.** الإخفاء والأرشفة كفاية فيهم ضغطة تأكيد. **(موافق)**
8. **الاسترجاع:** الدفعة كلها ترجع لجدولها الأصلي، والصف الموجود أصلًا بيتساب. وفيه «بص جوه» يعرض أول ٥٠ صف من الأرشيف للقراءة بس. مفيش استرجاع لعيادة اتمسحت. الصفوف اللي رجعت ماتتعرضش عليك تاني ٩٠ يوم. **(موافق)**
9. **التقسيم:** كل مجموعة = عيادة واحدة × جدول واحد × شهر واحد (بتوقيت UTC). سجل الـ AI وسجل cron «على مستوى المنصة» مش عيادة. **(موافق)**
10. **المدد زي ما هي النهارده** (الخام ٧ أيام، rule fires ٩٠ يوم، الإرسال والـ runs المنتهية ١٢ شهر، الإحصائيات والصرف ٢٤ شهر، صرف الإعلانات ٢٥ شهر، …) بس بقت «مستحق» مش «اتمسح». تقدر تغيّرها من صفحة القواعد (مش أقل من حد أدنى). **(موافق)**
11. **سجل الـ AI (ai_calls) سنة على الأقل**، وبعدها الأرشفة بتسيب سطر قصير (التاريخ، الموديل، النتيجة، التوكنز، العيادات، مكان الأرشيف) عشان مراجعات التقييم ونسبة الاتفاق تفضل شغالة؛ المسح النهائي بيمسح المراجعات معاها. **(موافق)**
12. **اللي بيروح من على أجهزة العيادة لما يخرج من الفترة بتاعتها** (رسايل أقدم من ٣٠ يوم، runs أقدم من ٩٠ يوم، صرف أقدم من ١٣ شهر) يفضل أوتوماتيك، لأنه نسخة على الجهاز والأصل على السيرفر. **(موافق)**
13. **المسح اللي جزء من شغل عادي مش «احتفاظ» ويفضل زي ما هو:** تاج مؤقت خلص (بيتسجل في التاريخ)، علامة مراجعة خصم اتغطت بموافقة، نتيجتين مكررتين لإعلان لما شخصين يتدمجوا، إعادة بناء جدول المستمعين، فصل واتساب (بيمسح المفاتيح)، ومسح عيادة كاملة من الأدمن (بكتابة الاسم وسبب). **(موافق؟ — لو عايز علامة المراجعة تتقفل بدل ما تتمسح، نحطها في الـ backlog)**
14. **R2 مش هيمسح حاجة لوحده:** مفيش lifecycle rules بتمسح، ومفيش زرار مسح من R2 في الكونسول. Bucket lock (قفل يمنع المسح حتى لو المفتاح اتسرق): **(مقترح: لأ دلوقتي؛ نفكر فيه قبل العيادات الحقيقية)**
15. **نوع التخزين Standard** (أول ١٠ جيجا ببلاش، وبعدها ١.٥ سنت للجيجا في الشهر)، مش Infrequent Access (ليه حد أدنى ٣٠ يوم ورسوم استرجاع). **(موافق)**
16. **migration 019 بتاع الليل (M7b) طلع متطبق على dev** رغم إن الـ runbook كاتب «ماتطبقش»؛ يعني المسح الليلي فيه ٤ قواعد زيادة شغالة دلوقتي. القواعد الأربعة دي تدخل الطابور زي الباقي، ونصلّح الـ runbook. **(للعلم + موافق)**
17. **زرار طوارئ «وقف مركز البيانات»** في صفحة Switches يوقّف أي شغل متأكد (مش الفحص الليلي). **(موافق)**

### ب. مطلوب منك (مش كود)

1. **تعمل حساب Cloudflare (لو مش موجود) وbucket في R2** اسمه مثلًا `synapse-archive-dev` (وبعدين `synapse-archive-prod` قبل العيادات الحقيقية)، Location: Automatic أو Europe، من غير lifecycle rules ومن غير public access.
2. **تعمل R2 API token** من R2 › Manage API Tokens: نوع **Account token**، صلاحية **Object Read & Write**، محصور على الـ bucket ده بس. انسخ **Access Key ID** و**Secret Access Key** (السر بيظهر مرة واحدة) و**Account ID**، وادخلهم في الكونسول › Data center › Settings واضغط Test. ماتبعتهمش في شات ولا إيميل.
3. **مراجعة أول مرة:** بعد ما الصفحة تشتغل، تبص على المجموعات المستحقة أول يوم (هتكون كتير لأن المسح وقف) وتقرر لكل جدول الإجراء الافتراضي.
4. **تأكيد البند ١٣ و١٤** لأنهم بيخرجوا عن «مفيش مسح أوتوماتيك» أو بيقفلوا باب المسح من R2.
