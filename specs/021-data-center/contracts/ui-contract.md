# UI Contract: 021

The only screens are in the **admin console** (`admin/index.html`), English, used by the Synapse team (constitution
II allowed online exception; the console is not an `App*` Flutter screen, so XIII's component rules do not apply).
They follow the console's existing look: `section[data-page]`, `.card`, `table`, `.hint`, `.btn` / `.btn.primary` /
`.btn.danger`, the dialog of "Delete clinic" (typed confirmation), `node --check` clean, no new library (supabase-js
as pinned), the strict Content-Security-Policy of `tool/build_admin_site.py` unchanged (calls only to the project's
own Supabase URL; **the browser never talks to R2**). Every figure has a `.hint` saying what it counts. Numbers with
thousands separators; sizes in KB / MB / GB; times in the admin's local time with the UTC month named for groups.

**Rights.** Any platform admin sees every tab. Buttons that change anything (Confirm, Cancel, Retry, Bring back,
Postpone, rule edits, R2 Save / Test) are shown **disabled** for non-owners with the hint "Only the platform owner can
confirm" (the database refuses them anyway).

**Words.** "Delete for good" (hard), "Hide" (soft delete; hint: "Hidden from the app and the clinics' PCs, kept in
the database, can be brought back; frees no space"), "Archive to R2" (hint: "Copied to your R2 bucket, checked, then
removed from Supabase; can be brought back"). Never "purge", "clean" or "expire".

## Overview page (change)

A new first card **Data center**:

```text
┌ Data center ─────────────────────────────────────────────── [Open] ┐
│ 12 groups need your decision · 48,300 rows · about 95 MB           │
│ Running: 1 (archive, 62%) · Failed: 0 · Database 312 MB of 500 MB  │
│ Checked tonight 01:17. Nothing is removed without your confirmation.│
└────────────────────────────────────────────────────────────────────┘
```

Empty: "Nothing is waiting for you." A failed nightly check: "Tonight's check failed — see Admin activity" (red).

## Data center page (`data-view="datacenter"`, nav after "AI log")

Tabs (buttons, the selected one kept in `location.hash`): **Overview · Due · Running · History · Rules · Settings**.

### Overview tab

Table, one row per table (rule tables and the always-kept tables):

| Table | Rule | Rows | Size | Due rows | Due size | On PCs |
|---|---|---|---|---|---|---|
| wa_raw_events | older than 7 days | 412,000 | 806 MB | 389,000 | about 760 MB | no |
| flow_step_stats | older than 24 months | 31,000 | 6 MB | 0 | — | yes, all |
| payments | kept forever (no rule) | 18,200 | 9 MB | — | — | yes |

Hint: "Rows are exact for tables with a rule; size includes indexes. 'Due' = past the rule's age and waiting for your
decision." Footer: database total and the plan's limit.

### Due tab

Filters: rule, clinic, month. Table with a checkbox per group (selection limited to one rule at a time; a second rule
disables the others' boxes with "One rule at a time"):

| ☐ | Rule | Clinic | Month (UTC) | Rows | Size | Oldest | Newest | Due since | Default |
|---|---|---|---|---|---|---|---|---|---|

Row click → side panel: rule note, **20 sample rows** (oldest first, monospace, values cut, "Showing 20 of 4,812"),
"On the clinic's PCs: …". Actions bar for the selection: **[Archive to R2] [Hide] [Delete for good] [Not now ▾ 30 / 90
/ 365 days]**; an action the rule does not allow is not shown; Archive disabled with "Set up R2 first (Settings)" until
the last test passed.

**Confirmation dialogs** (focus on the first field, Escape cancels, Enter does not confirm):

```text
Archive to R2
  3 groups · wa_raw_events · Clinic A · Aug–Oct 2026 · 12,000 rows · about 24 MB
  Copied to synapse-archive-dev/v1/dev/<clinic>/wa_raw_events/<month>/<batch>/,
  each file checked, then removed from Supabase. Can be brought back.
  Reason (optional) [__________]
                                               [Cancel] [Archive 12,000 rows]

Delete for good
  1 group · flow_sends · Clinic B · Nov 2025 · 4,812 rows
  These rows will be removed permanently. There is no copy.
  ⚠ (when on_devices = unwindowed) These rows are also on the clinic's PCs; they will disappear from their reports.
  Reason (required, 3–300) [__________]
  Type 4812 to confirm [______]
                                     [Cancel] [Delete 4,812 rows for good] (disabled until both are valid,
                                                                              with the reason as its hint)
```

Hide: same as Archive without the bucket line, with "frees no space".

### Running tab

One card per open batch: action, rule, clinics and months, progress bar `rows_done / rows_confirmed` (and files for
archives), started, last step, state chip (`waiting`, `running`, `verifying`, `paused`, `reconfirm`, `failed`).
Buttons: **Cancel** (only `waiting` with nothing moved), **Retry** (`failed`), **Confirm again** (`reconfirm`: shows the
new count; for hard, retype it). Auto-refresh every 10 s while the tab is open. "Paused" banner when the `data_center`
switch is off, with a link to Switches.

### History tab

Newest first, 50 at a time ("Older"): when, action (with "auto-approved" chip), rule, clinics and months, rows
confirmed → done (restores: restored · already there · refused), by, reason, duration, archive prefix (copy button),
files (expand: name, rows, MB raw → gz, sha256 short with copy, verified at). Row actions: **Look inside** (archives:
a panel with 50 rows), **Bring back** (hidden or archived; dialog "Bring back 12,000 rows into wa_raw_events? Rows
already there are kept. They will not be proposed again for 90 days."), for hidden batches also **Delete for good** /
**Archive to R2** of the hidden rows.

### Rules tab

| Rule | Table | Due when | Floor | Default action | On PCs | Due now | Auto-approve | On |
|---|---|---|---|---|---|---|---|---|

Edit (owner): age (number + unit; refused below the floor with the floor shown), default action (allowed ones),
on/off, note. **Auto-approve** toggle opens a dialog: "Every night, due groups of this rule will be handled with
'<default>' without asking you. Each one is still recorded." Type `AUTO <rule_key>` to confirm. `ai_calls` shows
"kept at least 1 year" and its floor cannot go lower.

### Settings tab (R2)

Form: Account ID, Bucket, Jurisdiction (default / EU), Access key ID, Secret access key (password field, empty after
save; shows "Saved 25 Nov by Karim · ends in …a3f9"). **[Save]** (owner) **[Test]**: result line "Connected — wrote and
read back v1/dev/_test/… (12 ms)" or the error in plain words ("R2 refused the key", "Bucket not found", "Not
reachable"). Hint with the setup steps (owner action B1–B2) and "Synapse never deletes anything in R2."

## Switches page (change)

A row **Data center work** (`data_center`): "Off pauses every confirmed delete, hide, archive and bring-back. The
nightly check keeps running; it removes nothing."

## AI log page (change)

A call whose `archived_at` is set shows "Full call archived in R2 · Look inside" instead of the source / request /
answer columns; the list's row shows an "archived" chip. Hidden calls are not listed (as today).
