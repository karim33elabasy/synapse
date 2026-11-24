# UI Contract: 017

Binding rules for every screen here are those of 016's UI contract (`docs/DESIGN_SYSTEM.md`): only `App*` components
and tokens; light and dark; Arabic (Egyptian, Egyptian male, Gulf) and English, RTL and LTR; checked at 1366, 1024 and
800 wide; the five data states; keyboard only; a local action answers within 100 ms; nothing dental-only; every
setting and every step field has an `AppDescription` and an `AppInfoTip` (the help rule).

**Before any screen is coded, an HTML mock-up of the flow editor (with the coach panel), the flow screen and the
AI rating card is shown to the owner for approval** (`specs/017-rules-flows-ai/mockup/automation.html`), like 016's
Inbox mock-up.

## Rail

| Tab | Who sees it | Badge | Opens |
|---|---|---|---|
| **Automation** (الأتمتة), after Inbox | `automation.view` | flows with a problem (template rejected, activation refused, failures today) | `/automation` |

## /automation

`AppTabs`: **Flows** · **Rules** · **Messages** · **Presets** (Synapse team only) · **Next steps** (the station-4
report). The tab is in the URL (`/automation/flows`, …).

### Flows list (`AppTable`)

Columns: name (Arabic and English), specialty, kind chip (Care, Sales, Service), state chip (Draft, Active, Paused,
Archived) with a problem mark, people inside now, entered in 30 days, booked in 30 days, cost in 30 days (estimate
wording). Row actions: Open, Pause/Resume, Duplicate, Archive. **+ New flow** (blank or from a preset). Empty state:
"No flows yet. Start from a preset" with **Browse presets**.

### Flow editor (`/automation/flows/:id`)

Two panes at 1366 and up: **steps** (flexible) · **coach** (360). Below 1280 the coach opens from a header button as
an `AppSideSheet`.

```text
┌──────────────────────────── flexible ─────────────────────────────┬────── 360 ───────┐
│ ← Crown after root canal   [Care]  Draft v3   [Test on my number] │ Coach            │
│ Goal: Booked  ·  Reply stops it  ·  Re-entry: never   [Settings]  │ ⛔ 1 must fix    │
│ ───────────────────────────────────────────────────────────────── │ ⚠ 2 to consider  │
│ ① Starts when: Service recorded · Root canal          (rule)      │ Cost             │
│ ② ⏱ Wait 3 days · then until 10:00                                │ 0.07 $ / person  │
│ ③ ✉ Message  "Your crown appointment"  Utility · Approved ✔       │ ≈ 4 $ / month    │
│     WhatsApp automatic → by hand → call task · not after 14 days  │ Who would enter  │
│ ④ ⑂ If replied or booked                                          │ 18 in 30 days    │
│     ├ yes → ⑤ End                                                 │ ✔ 14  ? 3  ✖ 1   │
│     └ no  → ⑥ ⏱ Wait 4 days → ⑦ ☎ Call task "Offer the crown"     │                  │
│ [+ Add step]                                                      │                  │
└───────────────────────────────────────────────────────────────────┴──────────────────┘
```

- **Step card (`AppStepCard`)**: number, icon and kind word, one-line summary in plain words, chips for method and
  template status, a problem mark from the coach. Click or Enter opens the step's `AppSideSheet` (480) editor.
  Drag handle and **Move up / Move down** (keyboard) to reorder; **Delete** asks once and names the step.
- **Branches**: if/else and A/B show two lanes indented on the start side with a 2 px `border` line; each lane has its
  own **+ Add step**.
- **Step editors**:
  - Message: method and two fallbacks (`AppSelect`; SMS and E-mail listed with "Not ready yet" and disabled), template
    picker (status chip per template), "Use a conversation message while the window is open" with its own picker,
    "Not after" (minutes/hours/days after the time, or before the subject's time), a live preview bubble with the
    person's values (`AppMessageBubble` from 016) and the fallback texts in a muted style.
  - Wait: duration; until a time of day; until something happens (event picker) with a maximum; relative to the
    subject (e.g. "24 hours before the appointment").
  - If/else: condition builder (`AppConditionBuilder`): rows of field · operator · value, joined by "all of" / "any
    of"; the button choices of the previous message are offered by name.
  - Tag, Stage, Task, Notify, A/B, Go to flow, End: one small form each.
- **Settings** (`AppSideSheet`): names and descriptions, specialty, kind, priority, goal (event + conditions), reply
  stops it, re-entry, daily entry limit.
- **Header actions**: **Test on my number** (online; disabled with reason offline or with no test number), **Activate**
  (runs the coach; refused with the blocking problems listed; offline it is saved and checked on arrival), **Pause**,
  **Emergency stop** (`danger`, asks once, names the flow and how many people are inside).
- **Versions**: "Draft v3 · Active v2 (41 people inside)" in the header; **Move people to v3** opens a mapping dialog.

### Coach panel (`AppCoachPanel`)

- **Problems** list: ⛔ must fix (blocks activation) and ⚠ to consider, each with the step, one sentence, and **Show**
  (scrolls to and highlights the step) or a one-click fix where there is one ("Use the utility template").
- **Cost**: per step (category, price, "free inside the free window"), per person and per month, with the info tip
  "Prices of Meta for <country>, updated <date> by the Synapse team. Estimate".
- **Who would enter**: count now and in 30 days; WhatsApp states (confirmed ✔, unknown ?, none ✖) with words; "with no
  recorded permission" as a warning line, never a block.
- **Explanations**: the selected step's description, example and "when to use it".
- **Suggestions** (after enough data): A/B winner, drop-off step, read-but-not-answered message.

### Test run view

A bottom `AppSideSheet` while a test runs: a timeline of steps with time, what was sent to which test number, and
"would do" lines (tags, tasks, stages) in muted text; **Stop test**.

### Flow screen (`/automation/flows/:id/numbers`)

- Period filter (7, 30, 90 days); key figures (`AppStatTile`): entered, reached the goal, booked, paid after entering
  (with the info tip "payments by these people within 30 days of entering; not proof the flow caused them"), cost,
  saved by the free window.
- **Funnel by step** (`AppStepFunnel`): bar per step with sent, delivered, read, replied; skipped and expired by reason
  on hover/focus and in a table below (the accessible copy).
- **People inside** (`AppTable`, 50 per page): person, step, next time, entered; row action **Stop for this person**.
- A/B block when the flow has a split.

### Rules (`/automation/rules`)

`AppTable`: name, event, conditions summary, actions summary, priority, state, fired in 30 days. Editor in an
`AppSideSheet` (560): names and descriptions, specialty, event picker (grouped: Messages, Leads and patients,
Appointments, Treatment, Money, Time, Tasks, By hand; each with description and example), the event's service or
diagnosis when it is a treatment event, condition builder, actions list (up to five), priority, **How many would this
affect?** (online count; offline "needs the internet"), and on activation of a treatment rule the dialog "Also include
patients from the last [30] days? (12 people)".

### Messages (`/automation/messages`)

- `AppTable`: name, kind (Template, Conversation message), category chip, language, status chip (Draft, Submitted,
  Approved ✔, Rejected ✖ with reason, Paused, Disabled), used by N flows.
- Editor (`AppSideSheet` 560): category with a one-line explanation of each and its price for the clinic's country,
  language, header, body with a variables menu (`{patient_name}` shown as a chip "Patient name"), footer, buttons
  (quick reply, link, call; up to three for conversation messages), fallback text per variable, a phone-sized
  preview in Arabic and English, **Submit to Meta** (online; `automation.manage`). Rejected: the reason and **Edit and
  submit again**.
- An approved template being edited shows "Version 2 under review; version 1 is still being sent".

### Presets (`/automation/presets`, Synapse team)

Cards grouped by specialty hint: name, description, what it contains (2 templates, 1 rule, 1 flow, 3 tags). **Apply
to this clinic** shows what will be created and what already exists (tags reused), then applies. **Save as preset** on
a flow's menu.

### Next steps report (`/automation/next-steps`)

`AppTable` from local data: service or diagnosis, department, recorded (period), with a rule ✔/–, patients with no
next step, **Link to a flow** (opens the rule editor prefilled with the event and the item). Period filter 30/90/180
days. Empty state: "Every service recorded in this period has a next step".

## Inbox (016 screens, additions)

- **Template send** when the window is closed: the composer is replaced by **Send a template** (approved templates of
  the clinic; variables prefilled with the person's values and editable) next to 016's **Send by hand**.
- **Conversation message buttons**: the composer's "+" can insert an approved conversation message with its buttons.
- **Rating card** in the person pane (`AppRatingCard`): grade with `AppTemperatureChip` tones, score, service,
  concerns as small chips, the reason sentence, confidence, source ("AI · today 23:10", "Automatic", "Changed by
  Mona"); **Change** (a small dialog: grade, service, concerns, note); **Rate now** (online; disabled with its reason:
  offline, running, daily limit reached, nothing to rate). Not yet rated: "Not rated yet" in words, never an empty
  score.
- **Header**: the temperature reason line shows both parts ("AI 78: implants, price · replied in 10 min").
- **Flows chip** in the thread header when the person is inside a flow ("In: 72-hour race · step 3"), with **Stop**.

## Profile (existing, additions)

- **Section "Flows"** (`automation.view`): live runs (flow, step, next time, **Stop**), ended runs of 90 days with
  their end reason; **Enter into a flow…** (`automation.manage`). Without `automation.view`: one line "In 2 flows".
- **Timeline**: engine messages carry the flow's name; skipped and expired sends show as muted lines with the reason.

## Desk "Do now" (new kinds)

| Kind | Line | Buttons |
|---|---|---|
| Flow call | "Call Ali about the crown (Crown after root canal)" + note | **Call done…** (outcomes) · **Open profile** |
| Flow manual send | 016's "Send by hand" line, with the flow's name | as 016 |
| Check rating | "Check the rating of Sara's conversation (low confidence)" | **Open** · **Looks right** |
| Spending cap | "Today's message budget is used; paid messages wait for tomorrow" (owner) | **Open settings** |

## Settings (additions)

- **Settings › Messaging rules** (`automation.manage`): quiet hours (two time fields), weekly limit and marketing
  limit, daily spending cap (read-only for the clinic; the Synapse team edits), test numbers (up to five,
  `AppPhoneText`), **Stop all automatic messages** switch (`danger`, with `AppDescription`), Rate now daily limit
  (read-only).
- **Settings › Temperature** (016): adds **Weight of the AI rating** (0–100 slider with numbers) and the hot and warm
  minimums, with the live counts of 016.

## Admin console (`admin/index.html`, additions)

- **Engine** card: due sends, queue, last tick, failures today, spend today per clinic, the global engine and AI
  switches.
- **Prices**: table per country and category with "valid from".
- **AI**: model, budgets, batch, pace, the key (write-only), usage per clinic per day, a note "On the free tier
  Google may use the text; names and numbers are removed first".
- **Presets**: list, archive.

## Keyboard

| Key | Does |
|---|---|
| `Ctrl+Shift+A` | Open Automation |
| `↑` `↓`, `Enter` | Move between step cards, open the editor |
| `Alt+↑` `Alt+↓` | Move the selected step |
| `Ctrl+Enter` | Add a step after the selected one |
| `Ctrl+Shift+T` | Test on my number (016 keeps `Ctrl+T` for tags) |
| `Esc` | Close a sheet |

## New shared components (gallery first)

| Component | Notes |
|---|---|
| `AppStepCard` | step number, icon + kind word, summary, chips, problem mark; selected and focus states |
| `AppConditionBuilder` | rows field · operator · value; all/any; keyboard first |
| `AppCoachPanel` | problems (block/warn), cost, who would enter, explanation |
| `AppStepFunnel` | bars per step with an accessible table copy |
| `AppRatingCard` | grade, score, service, concerns, reason, confidence, source |
| `AppTemplateStatusChip` | Draft, Submitted, Approved, Rejected, Paused, Disabled with word + icon + tone |

Golden pictures: each in light and dark, Arabic and English. No screen goldens beyond the flow editor at 1366.
