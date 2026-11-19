# Research: Guided Steps Engine (013)

The owner's ask for the plan was "plan well to serve any polyclinic in Egypt". This file first sets out the situations a
polyclinic in Egypt meets during a day. Every decision below is then checked against them.

## 1. What the code has today (gap map)

| Area | Where | State | What 013 does |
|---|---|---|---|
| Colleague panel | `lib/features/desk/guided/` (850 lines) | Four fixed flows (arrived, left, start, end) in `guided_flows.dart`. Ticks are kept on the PC only (`local_today_datasource.dart`, "never synced"). | Becomes the engine. The flows move to data, and ticks sync (R5). |
| Do now list | `lib/features/desk/domain/do_now.dart` (321 lines), `do_now_list.dart` | 17 item kinds and 15 actions, worked out from `DeskSnapshot`, and ranked by kind. | Its items become single-line "attention" steps, with the same id, the same action and the same rank (R3). |
| Absence | `lib/features/absence/` (slice 011) | Decision and call screens. Do now shows `absence_decide` and `absence_calls` as two lines. | One "doctor absent" card with progress, using the same screens as its actions. |
| Practice | `lib/features/setup/presentation/practice/practice_hints.dart` | Six fixed steps, counted from `PracticeCounts`. | A `practice` flow in the definition (R9). |
| Hints | `AppTextField.help`, `AppPageHeader.help`, `AppInfoTip` | About 180 uses, mostly in settings and catalog. The daily screens have few. | Help mode shows `help` text inline. A coverage check counts hints on the daily screens (R7). |
| Save says what is missing | Forms disable Save | Few say why. | `AppButton.disabledReason` and a UI rule that requires it on the daily screens (R8). |
| Member preferences | `members.locale` + `set_my_language` (`20261128100000`) | The pattern exists. | `members.help_mode` and `help_days` follow the same pattern (R6). |
| Clinic rules | `set_clinic_rules` with keys (patched by anchors in M5) | The pattern exists. | A new `guide` key (R10). |
| Sync status | `SyncStatusEntity.lastContactAt` | Exists. | Feeds "offline for n hours". |
| Licence | `licence_rule.dart` `daysLeft` | Exists. | Feeds "licence ends in n days". |

## 2. A polyclinic day in Egypt: the situations the flows must handle

| # | Situation | What the flows must do |
|---|---|---|
| P1 | **Two shifts.** A morning receptionist works 9–3 and an evening one works 3–11 on the same PC, often with the same drawer. | Handing over is a step in its own right. A member who did not open the cash day signs in on a PC whose day is open → "Count the drawer with {name} before you take over" (optional; the owner can turn it off). The End of day card shows for the member who will close. |
| P2 | **The fee is paid at a cashier window ("الخزنة")**, not at reception. Sometimes there is one cashier for several floors or specialties. | Money steps follow the **permission**, not the PC. Members who have `billing.collect` see "Collect 300 from X". Members who don't see "Send X to the cashier (300)". A clinic marks no "cashier" flag of its own: who holds the permission decides (R4). |
| P3 | **Doctors work differently in the same clinic.** A consultant takes the fee at the visit; a GP takes it on arrival. One doctor records his own visit; the assistant records for another. | Conditions read the **resolved setting per doctor**, through the same resolver as Do now (`settingsOf(doctorId)`, `workModeOf`), not one clinic-wide value. |
| P4 | **The assistant inside the room ("المساعدة")** calls the patient and writes the services from the doctor's slip. | The "patient left" card's "Enter what the doctor wrote" step goes to whoever records visits under the work mode: the assistant, the doctor or reception. Room screens keep their own layout. |
| P5 | **Rush hour.** 40 to 80 patients in one evening per specialty, with several doctors. | A cap of 30 items with "+n more". Long waits are grouped per doctor. The list is worked out from live queries in one pure function, with no query per step (R2). |
| P6 | **The free follow-up visit ("الاستشارة")** within N days, which differs by specialty. | "Book the follow-up (free until {date})" only when that doctor's follow-up rule gives one. The step is hidden for charity clinics and for clinics with no follow-up. |
| P7 | **Patients who leave without paying the rest**, or come back tomorrow to pay. | The step stays on the card until the end of the day. It then moves to End of day as "n visits not collected", and to the next Start of day as "n balances to follow up". |
| P8 | **Doctor late or absent with no notice** (common). | The doctor absent card, using slice 011. When a doctor's period started 20 minutes ago (the owner can change the minutes), there is no ticket called and the doctor is not in, an attention step says "Dr X has not arrived: call him" (`doctor_late`). |
| P9 | **The internet drops for hours**, and power cuts ("تخفيف الأحمال"). | Everything is worked out locally. Ticks are synced rows that wait in the upload queue. After a power cut the list rebuilds from data with nothing lost (R5). |
| P10 | **New staff turn over often**, sometimes a new receptionist every month. | Help is on by default for a new member and follows them to any PC. It turns off after 10 sign-in days (R6). |
| P11 | **Several branches with one owner.** | Branch scoping is the same as Do now's. Members see only their branches; the owner sees all, with a branch chip on each card. |
| P12 | **Walk-ins with no booking**, and urgent cases jumping the queue. | Patient arrived works without a booking. An urgent patient's card ranks first (`urgent`). |

These twelve are the test cases of the walks in `quickstart.md` (Q1–Q12).

## 3. Decisions

### R1. Flows as a definition file plus a fixed list of conditions and actions

- **Decision.** The flows live in `assets/guide/flows.json`, which has a version number. A flow lists its trigger, its
  title key and its steps. Each step names a **condition key** and an **action key** from fixed lists in code
  (`GuideConditions`, `GuideActions`), together with its permission, whether it is required, its hint key, its urgency
  and the clinic setting that turns it off.
- **Rationale.** The spec says "a new flow or step by changing the definition and its texts only". Conditions such as
  "the visit is collected" must be fast, typed queries over the snapshot, and those must be code. With about 30
  condition keys and the 15 action keys of Do now, any flow built from them needs no Dart change. A new kind of fact
  needs one new condition, which is rare. This is how the practice flow is moved (SC-006).
- **Alternatives considered.**
  - An expression language in JSON (rejected: hard to test, slow, risky).
  - Flows written in Dart, one class per flow (rejected: this is today's state and fails FR-003).
  - Flows stored on the server per clinic (rejected for now: owner-written flows are in the backlog, and shipping with
    the app keeps every PC's version consistent with its code).

### R2. One pure engine over the existing live snapshot

- **Decision.** `GuideEngine.build(defs, facts, settings, access, marks, now) → List<GuideCard>` is a pure function.
  `facts` is today's `DeskSnapshot` plus the slice 006 today data, the absence summaries, the cash day state, the sync
  status, the licence state and the practice counts. They are joined into one stream in a `GuideFactsSource`. The
  engine runs on each change and is debounced to 150 ms.
- **Rationale.** It reuses the queries that already serve Do now and the colleague, with no new per-step queries. It
  can be unit-tested with plain facts, and a busy evening (P5) costs one evaluation.
- **Alternatives considered.** A stream per flow, merged (rejected: flicker and duplicated work).

### R3. "Next steps" replaces Do now and the colleague panel; Do now's items keep their ids

- **Decision.** Every `DoNowKind` becomes the condition of a one-step "attention" flow with the same id
  (`'$kind:$subject'`), the same `DoNowAction` (now a `GuideAction`) and the same rank. `do_now.dart`'s logic moves
  into conditions unchanged. A **parity test** walks every `DoNowKind` and checks that "Next steps" shows it with the
  same action (SC-004). After that the old widgets are deleted.
- **Rationale.** Nothing is lost (FR-008), and the desk loses one panel.

### R4. Who sees a step: the permission, the branch and the duty

- **Decision.** Each step has `needs` (a permission key) and an optional `alt` (the step to show the member who lacks
  it, such as "send to the cashier" or "ask {role}"). "Ask {role}" is shown only when no active member on duty in the
  branch who holds that permission is signed in on another PC today (`member_sessions` and today's sign-ins, from
  sync). Otherwise the step is simply not shown to this member.
- **Rationale.** This covers P2 and P4 with no new clinic flag, and matches FR-010–FR-012.

### R5. Ticks: synced rows, only for steps that cannot be read from data

- **Decision.** A new synced table `guide_marks`:
  - columns: id, org_id, branch_id, flow, step, subject_kind, subject_id, state (`done`/`skipped`), reason, created_by,
    created_at, device_id;
  - the id is uuid v5 of (org, flow, step, subject), so two PCs ticking the same step write one row;
  - it is written through `merge_row` by any active member who can see the branch;
  - it is insert-and-update only: a soft delete undoes a tick.

  Steps whose condition comes from data (paid, recorded, day open) never write a mark. The PC-local tick store of
  slice 006 is migrated once: marks for today become rows, and the rest are dropped.
- **Rationale.** The spec's clarification is that both receptionists see the same card (P1, P9). Money steps cannot
  be skipped, and the server checks that too (a mark with state `skipped` on a required step is refused as
  `invalid_value` and goes to "Needs attention").

### R6. The Help switch: per member, synced, with automatic off

- **Decision.**
  - `members.help_mode` is text: null (the default, meaning "auto"), `on` or `off`.
  - `members.help_days` is smallint, and `members.help_last_day` is a date.
  - RPC `set_my_help(p_mode)` sets the mode for all of the account's member rows, like `set_my_language`.
  - RPC `note_help_day()` adds one to `help_days` when `help_last_day` is not the clinic's today. The app calls it once
    per sign-in day, queued when offline.
  - The app works out "Help is on" as: mode `on`; or mode null and `help_days < 10`.
  - When `help_days` reaches 10 with mode null, the app shows the one-time note.
- **Rationale.** This is P10. The setting follows the account to any PC, like the language. Counting days on the
  server makes "10 days" true across PCs.
- **Alternatives considered.** Keeping the setting on each PC (rejected: the spec says it follows the member).

### R7. Hints: Help mode shows the existing `help` text inline, and a check counts coverage

- **Decision.**
  - `HelpMode` is a `ValueNotifier<bool>` registered in `getIt`. When it is on:
    - `AppTextField` and `AppPageHeader` show their `help` text as an always-visible line;
    - `AppButton` gains `help` and shows it as a tooltip and in Help mode as a caption;
    - `GuideStepTile` shows the step's hint line.
  - `tool/check_ui_rules.dart` gets a new rule: on the daily screens (a list of paths in the rule), every
    `AppTextField`, `AppButton` with a label and `AppPageHeader` must have `help:`. Gaps are filled in this slice
    (FR-019, SC-005).
- **Rationale.** The fields already have a `help` slot. Turning it on everywhere costs one listener per widget. The
  check makes 100% coverage provable.

### R8. "Save says what is missing"

- **Decision.** `AppButton` gets `disabledReason`, which shows as a caption under a disabled button and as its tooltip.
  The daily-screen forms give the first missing field's plain name ("Add the phone number to save"). The UI rule also
  checks that every disabled primary button on those screens passes a reason.

### R9. Practice moves to the engine

- **Decision.** The `practice` flow is triggered by `PracticeSandbox.active`. Its six steps use the conditions
  `practice_registered`, `practice_booked`, `practice_checked_in`, `practice_called`, `practice_visit`, and
  `practice_paid`. They compare `PracticeCounts` against the counts at the start. `PracticeHints` is deleted, and the
  card's last state offers "Start for real".

### R10. Owner settings: the `guide` key in clinic rules

- **Decision.** `organizations.settings.guide` holds:

  | Key | Meaning |
  |---|---|
  | `off_flows` | flows turned off |
  | `off_steps` | steps turned off, written as `flow.step` |
  | `long_wait_min` | minutes before a long wait is flagged; default 30, from 5 to 240 |
  | `close_warn_min` | minutes before closing for the End of day card; default 30, from 0 to 180 |
  | `offline_warn_h` | hours offline before the PC warns; default 2, from 1 to 48 |
  | `doctor_late_min` | minutes before a doctor counts as late; default 20, from 5 to 120 |

  Writes go through `set_clinic_rules` (patched by anchors, as in M5). The server refuses required steps in
  `off_steps` and values out of range with `invalid_input`. The settings page is online-only like other clinic rules.
  The existing `long wait` setting of slice 010, if any, is read as the default.

### R11. Closing time for the End of day card

- **Decision.** The closing time is the end of the last doctor period today in the branch (the colleague already reads
  `lastEnd`), or `guide.close_at` (HH:mm) when the owner sets it. The card shows from closing time minus
  `close_warn_min`, and on demand from the cash day screen.

### R12. Performance

- **Decision.** The engine stays under 20 ms for 200 items on a pilot PC (measured in a benchmark test with a seeded
  snapshot). The list shows at most 30 tiles. There are no per-tile queries. The definition file is parsed once at
  start and cached.

### R13. Languages

- **Decision.** Step texts and hints go through `tool/add_strings.py` into a new `GuideStrings` (`guide.*`). Then
  `make_male_arabic.py` is run with `--adopt` and `--check`. Amounts use `MoneyFormat`. Names and numbers are `{}`
  arguments, so the five variants share the same values.

## As built (implementation notes)

- **R3 refined.** The desk cubit already merges Do now, duties and money tasks into one ranked list
  (`DeskState.doNow`). The engine takes that list as its attention input instead of re-deriving it,
  so parity with "Do now" holds by construction, and each attention line is shown with the desk's own
  `DoNowRow` (the same text, button and "Problem…" for tasks). The parity test checks every `DoNowKind`.
- **Fee timing is clinic-wide** (`MoneySettings.feeDueOnArrival`); work mode and follow-up are read per
  doctor through the desk's resolvers.
- **Others on duty** is "another active member of this branch whose role grants the permission" (sign-in
  sessions are per PC and are not synced).
- **Practice** shows its card in "Next steps"; the old docked card on every screen was removed.
- **Close-day check** offers "Open the queue" or "Close anyway"; bulk "move to tomorrow" is in the backlog.
- **Error key.** Guide settings errors use the clinic rules' existing `invalid_value` (not `invalid_input`).
