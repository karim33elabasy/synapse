# Feature Specification: Growth Reports ("How Much Synapse Earned You", Dashboard, Funnel, Flows, Alerts, Suggestions and Weekly Reports)

**Feature Branch**: `019-reports` (work on `claude/magical-bohr-1puzrr`)

**Created**: 2026-11-25

**Status**: Draft

**Input**: User description: "Station 7 of the growth engine plan (docs/growth-engine-plan.md §12 and §17 row 7):
Reports. Inside the app (not WhatsApp), most important: 'How much Synapse earned you' (this month and since the
start). First version (Sherif): 1) a dashboard: leads, bookings, arrivals, revenue · spend and ROAS · pending money
(plans not done) · recall not booked · unanswered messages; 2) from the ad to the cash register (already built in spec
018 — reuse/link, don't rebuild); 3) the funnel and reasons for loss; 4) performance of the flows/playbooks and
'Synapse brought you back X'; 5) five alerts: an ad with no result · late messages · rising no-shows · tracking
problems · WhatsApp number quality rating; 6) about 10 suggestions with clear rules, each with an action button when
possible; 7) 'Weekly reports' page for the clinic owner inside Reports: the week's summary and the top 3 suggestions.
Later (out of scope now): platform comparison, revenue by service, conversations, team performance, retention,
no-shows and appointments. Offline-first app (Flutter + PowerSync); compute on device where possible; server in
Supabase. Same conventions as specs 016–018. Spend/ROAS visible only to the clinic owner and the Synapse team
(permission reports.money_ads from spec 018). Owner works in Egyptian Arabic; collect all owner decisions and actions
into one list at the end, don't stop for each."

## Sources

- **`docs/growth-engine-plan.md`** (Arabic, agreed with the owner on 23 Nov 2026). Every decision marked [كريم] or
  [شريف] there is binding here. This spec covers **station 7** of its §17 ("Reports: the dashboard, 'Synapse earned
  you', the funnel and loss reasons, flow and message performance, the alerts, the suggestions, the weekly reports;
  Sherif can show the numbers to a doctor and sell with them") and §12 in full.
- **Binding rules from the plan:**
  - §12 [كريم]: reports live **inside the app**; the most important figure is **"how much Synapse earned you"**, for
    **this month and since the start**. Weekly reports are a **"Weekly reports" place inside the Reports page** for the
    clinic owner, with the week's summary and the **top 3 suggestions**; **not on WhatsApp** (plan §18 closed question
    3).
  - §12 [شريف]: the seven parts of the first version listed in the input, and the "later" list.
  - §1 [كريم]: the selling basis is "the system that brings you money"; two tracks: **new patients** (ad → first visit
    and payment) and **existing patients** (next treatment, 6-month return, upselling).
  - §9-ب [كريم]: engagement levels and the temperature; per message and template: delivered, read, replied, booked,
    "not interested / stop"; a message after which many people stop is shown to Sherif with a warning.
  - §8.3 and §8.5 [شريف]: credit to the **first ad**; money in the **first 90 days and in total**; unknown sources shown
    as "unknown"; tracking rate shown; ads joined by id.
  - §8.6 [شريف]: the number's quality rating and daily limit appear in the dashboard, with an alert when it starts to
    drop.
  - §15 [كريم]: the system must be dependable; a silent break means wrong numbers in front of a doctor.
  - §16: no stored value that can be computed; every growing table has a life rule from day one; devices download only
    what they need.
- **Spec 016** (built): leads, first ad touch and later touches, conversations with "waiting for a reply since",
  the clinic's reply limit (`reply_limit_minutes`, default 30), journeys (opportunities) with stages lead, booked,
  attended, plan, completed, returned, lost and a free-text lost reason, temperature, "do not message", reception's
  "Do now" tasks with outcomes, the WhatsApp connection row with its quality and messaging limit fields.
- **Spec 017** (built): flows of kind care or sales, rules, runs, per-step daily statistics (entered, sent,
  delivered, read, replied, failed, skipped, expired, booked, money "after the flow", cost, free count), **"money after
  the flow" = payments by people who entered, within 120 days of entering, labelled "after the flow", never "caused
  by"** (017 decision 9), message spend per clinic (017 decision 2: owner sees it only in Settings › Messages; the
  owner later removed money spent from the Automation screens), the "Next step" tab (services with no next step),
  presets (72-hour race, appointment reminder, 6-month recall, crown after root canal, post-procedure instructions,
  no-show follow-up), AI concerns (price and instalments, cleanliness, pain and fear, place and times, the doctor's
  experience, length of treatment).
- **Spec 018** (applied on dev 2026-11-25: M1–M12, `meta-ads` deployed; sync streams pending): Reports › Money ›
  **From ad to cash** (`/reports/ad-to-cash`), per campaign / ad set / ad, spend, leads, bookings, arrivals, paying
  patients, money in 90 days and total, costs, ROAS on 90 days, tracking rate, buckets (not in a connected account,
  boosted post, direct, unknown), "returning via ad"; permission **`reports.money_ads`** that only the owner and the
  Synapse team can hold; the Synapse team's ad alerts in the admin console (ad with no result for 3 days, tracking
  broken, token, pull failures). **This spec links to that report and reuses its numbers; it does not rebuild it.**
- **Spec 015** (built): the Reports tab (`/reports`) with today's summary and the reports Income, Expenses and net,
  Doctors, Services, Cash days, Debts, Patients, Appointments (no-shows included) and Activity, grouped as Money,
  Patients and Control, filters (period, branch, doctor), print, PDF and Excel; permission `reports.view`.
- **Constitution 1.4.0:** II (offline-first: reports read synced data; heavy reports are an allowed online exception),
  III (money exact, append-only; refunds are reversing rows), IV (permissions are data, checked again on the server),
  VI (plain words, the system says the next step), X (few tests for the growth engine; this spec adds the attribution
  of "earned you" and the alert and suggestion rules to the risky set), XI (scope discipline), XII (the default is to
  send; "do not message" and "stop" are always respected), XIII (premium, consistent design).

## Baseline: what the app already has

| Already in the app (015–018) | Gap this spec closes |
|---|---|
| Reports tab with today's summary and ten Phase 1 reports (money, patients, control). | Nothing about leads, messages, flows or ads, and no single place that says what the growth engine brought. |
| From ad to cash (018): per ad spend, people, money and ROAS, for the owner and the Synapse team. | It answers "which ad"; nobody answers "how much did Synapse bring this month and since we started". |
| Flow screen (017): per step numbers and money "after the flow" for one flow at a time. | No comparison across flows, no "brought back" figure, no message-level warnings outside the editor. |
| Journeys with stages and a free-text lost reason (016). | No funnel, and free text cannot be counted into reasons. |
| Inbox "waiting" and reception's "Do now" tasks (016). | The owner cannot see whether messages are answered late over days and weeks. |
| WhatsApp quality and limit read on demand by the Synapse team (016). | Not read regularly; nobody is told when the number's quality drops. |
| The Synapse team's ad alerts in the console (018). | The owner is never told; there are no suggestions and no weekly summary. |

## Clarifications needed

None remain open in the text. By the owner's instruction (2026-11-25: build on, collect decisions at the end), the
three choices that change scope or privacy were set to the safer recommended answer and are listed for confirmation in
the owner's list: who sees "Synapse earned you" and the weekly reports (owner and Synapse team only, FR-004, item 3),
what counts as "earned" (FR-010 to FR-016, items 1 and 2), and whether "earned you" is shown net of spend (FR-014,
item 4).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The owner sees "How much Synapse earned you", this month and since the start (Priority: P1)

The clinic owner opens **Reports**. At the top of a new **Growth** section («النمو») a large card says **"Synapse
earned you"** («Synapse كسّبك») with two figures: **this month** and **since the start** (the clinic's growth start
date), each with the number of people behind it. Under each figure three parts add up to it: **new patients from
ads**, **leads won by follow-up flows**, and **patients brought back** (recall, next treatment, return). A line under
the card says, in plain words, how it is counted ("money paid by people Synapse brought or brought back; each payment
counted once; some of them might have come anyway"). For the owner, the card also shows what was spent through
Synapse in the same period (ad spend and message cost) and the figure after it. Opening the card shows the months
since the start and, for any month or part, the people with their source, their payments and why they count.

**Why this priority**: this is the owner's first and most important ask (plan §12) and the product's selling basis
(plan §1: "the system that brings you money"). Everything else in this spec supports it.

**Independent Test**: on the recorded sample clinic (018's 40 people from 4 ads, plus sample flows: a 72-hour race,
a 6-month recall and a crown-after-root-canal flow with people, runs, bookings, arrivals, payments and a refund), open
the card for the sample month; each figure and each part equals a hand-worked expected sheet exactly; the same
payment is never in two parts; switch the PC offline and see the same figures for the month.

**Acceptance Scenarios**:

1. **Given** a payment of 2,000 by a person whose first ad touch was 20 days before, **When** the card is opened,
   **Then** the 2,000 counts under "new patients from ads" for the month it was paid, and in "since the start".
2. **Given** a person from an ad who also entered the 72-hour race and paid 30 days after their first touch, **When**
   the card is shown, **Then** the payment counts once, under "new patients from ads", and the detail says "also
   followed by a flow".
3. **Given** a person who wrote directly (no ad), entered a new-lead flow, booked after entering and paid 1,000 within
   120 days of entering, **When** the card is shown, **Then** the 1,000 counts under "leads won by follow-up flows".
4. **Given** an existing patient (a visit before entering) who entered the 6-month recall flow, booked after entering
   and paid 800 within 120 days, **When** the card is shown, **Then** the 800 counts under "patients brought back".
5. **Given** a person who already had an appointment booked when they entered the appointment-reminder flow, **When**
   they pay, **Then** nothing counts in "earned you" (reminders and care flows never count), and the flow's own screen
   still shows its money "after the flow" as in 017.
6. **Given** a refund of 500 recorded this month for a payment that counted last month, **When** the card is shown,
   **Then** this month's figure is lowered by 500 in the same part, and last month's figure stays as it was.
7. **Given** a payment recorded in a flow's test mode run or by a test number, **When** the card is shown, **Then** it
   never counts.
8. **Given** a receptionist, a doctor, an accountant or a branch manager, **When** they open Reports, **Then** they do
   not see the card or any "earned you" figure (FR-004).
9. **Given** the owner's PC has been offline for two days, **When** the card is opened, **Then** this month's figure is
   computed from the PC's data, "since the start" shows the figure prepared by the server at its last sync, and the
   card says when that was.

---

### User Story 2 - The owner sees the growth dashboard at a glance (Priority: P1)

Under the card, the **Growth dashboard** shows tiles for the chosen period (this month by default; today, this week,
last week, this month, last month or a custom range), each compared with the previous period of the same length:
**leads**, **bookings**, **arrivals**, **revenue**; for the owner only **ad spend** and **ROAS**; **pending money**
(unpaid balances and treatment not done yet); **recall not booked**; **unanswered messages** (now, and late ones in the
period). Each tile opens the list or report behind it: the ad tiles open From ad to cash (018), revenue opens the
Income report (015), pending money opens its people, unanswered opens the Inbox's waiting list. The dashboard also
shows the open alerts (US5) and the top suggestions (US6).

**Why this priority**: it is Sherif's first item (plan §12.1) and what he will show a doctor; each tile is one click
from the people behind it.

**Independent Test**: on the sample clinic, open the dashboard for the sample month; each tile equals the expected
sheet; each tile's link opens the matching list, whose count equals the tile; as a branch manager with the new growth
permission, the spend and ROAS tiles are absent and the rest are shown.

**Acceptance Scenarios**:

1. **Given** a period, **When** the dashboard opens, **Then** leads, bookings, arrivals and revenue equal the
   definitions of FR-018 and the comparison shows the change against the previous period as a number and a percentage.
2. **Given** a clinic with no connected ad account, **When** the owner opens the dashboard, **Then** the spend and ROAS
   tiles say "ads not connected" with no number, and nothing else changes.
3. **Given** the owner opens the ROAS tile, **When** it opens, **Then** From ad to cash (018) opens on the same period,
   and its figures equal the tiles.
4. **Given** three unpaid invoices and two journeys at stage "plan" with a service as subject, **When** the pending
   money tile is shown, **Then** it shows the unpaid balances and the list price of the planned services as two parts,
   and opens a list of those people.
5. **Given** five conversations waiting now, two of them past the clinic's reply limit, **When** the dashboard opens,
   **Then** the tile shows "5 waiting, 2 late" and opens the Inbox's waiting list.
6. **Given** the PC is offline, **When** the dashboard opens, **Then** every tile computed on the PC shows, and tiles
   that need the server (the number's quality) show their last known value and its time.
7. **Given** a branch filter, **When** a branch is chosen, **Then** every tile except spend and ROAS is filtered, and
   those two say "for the whole clinic".

---

### User Story 3 - The funnel and the reasons for loss (Priority: P2)

The owner opens **Funnel** («القمع»). For the people who first reached the clinic in the period (a cohort, as in 018),
it shows the steps **new lead → talked (replied) → Ready → booked → arrived → paid**, the count and the share kept at
each step, the median time from first message to booking, and a filter by source (all, from ads, direct message, and
for the owner by campaign). Next to it, **why people were lost**: journeys marked lost by reason, people who said "not
interested" or "stop", people the clinic cannot reach, people who went quiet (no booking and no message from them for
30 days), and the concerns the AI found in the conversations of people who did not book.

**Why this priority**: it shows where leads leak and why; it is the base of several suggestions. The card and the
dashboard work without it.

**Independent Test**: on the sample clinic, open the funnel for the sample month; each step equals the expected sheet;
mark one journey lost with reason "price" and see the reasons table change by one; switch the source filter to "from
ads" and see the counts equal 018's report for the same month.

**Acceptance Scenarios**:

1. **Given** 40 new leads in a month, 25 replied, 12 became Ready, 10 booked, 8 arrived and 6 paid, **When** the funnel
   opens, **Then** it shows these counts and the shares 62.5%, 48%, 83%, 80%, 75% from step to step, and 15% overall.
2. **Given** a person who booked without ever replying (they phoned), **When** the funnel counts them, **Then** they are
   counted at "booked" and every later step they reached, and the steps before are marked "skipped" for them (the
   funnel never loses them).
3. **Given** reception marks a journey lost, **When** she does it, **Then** she picks a reason from a short list (price,
   went to another clinic, far or bad timing, fear, later / not now, no answer, wrong number, not interested, other)
   and may add a note; older journeys with only a written reason count under "other (written)".
4. **Given** a person who was lost and later booked, **When** the funnel is opened again, **Then** they count as booked
   and leave the loss table.
5. **Given** the source filter "from ads" and a campaign, **When** a non-owner opens the funnel, **Then** the campaign
   filter is not offered.

---

### User Story 4 - Performance of flows and messages, and "Synapse brought you back" (Priority: P2)

The owner (and members given the growth reports) opens **Flows and messages** («الـ flows والرسايل»). Each flow shows, for
the period: people entered, messages sent, delivered, read, replied, "not interested / stop", booked and arrived after
entering, money "after the flow" (017's 120-day measure), and for the owner the message cost; flows are grouped by
their **report group** (new leads, bring back, next treatment, reminders and care). Above the list a line says
**"Synapse brought you back X patients this month (Y since the start), who paid Z"**. Each message (template or step)
shows delivered, read, replied, booked and stop rates, with a warning when many people stop after it or read it and
do not reply.

**Why this priority**: it tells Sherif which playbooks work and gives the second half of the selling story (existing
patients). It depends on flows already running.

**Independent Test**: on the sample clinic, open the page for the sample month; each flow's figures equal the sum of
its step statistics and the expected sheet; the "brought back" line equals the "patients brought back" part of US1;
a template sent to 50 people of whom 4 said stop shows the warning.

**Acceptance Scenarios**:

1. **Given** flows of all four report groups, **When** the page opens, **Then** each group is shown with its flows,
   and the totals of entered, sent, read, replied and booked per group equal the sum of their flows.
2. **Given** an existing patient who entered the crown-after-root-canal flow, booked after entering and arrived within
   120 days, **When** the "brought back" line is computed, **Then** they count once even if they also entered the
   6-month recall.
3. **Given** a message sent to at least 40 people with a stop or "not interested" rate of 5% or more, **When** the page
   opens, **Then** the message shows a warning "many people stop after this message" with a link to its step.
4. **Given** a message read by 60% or more and replied by fewer than 5% (at least 40 sent), **When** the page opens,
   **Then** it shows "read but not answered: try another text".
5. **Given** a member with `reports.growth` but not `reports.money_ads`, **When** they open the page, **Then** they see
   no message cost and no "brought back" amount, only counts and money "after the flow" as on 017's flow screen.

---

### User Story 5 - Five alerts tell the owner when something goes wrong (Priority: P2)

The system checks five conditions every night, and again on the owner's PC when it can: **an ad with no result**,
**late messages**, **rising no-shows**, **tracking problems** and **the WhatsApp number's quality**. An alert appears
on the Growth dashboard and in the app's alerts list, in plain words, with what to do and a button to the right
place. It closes by itself when the condition ends; the owner can hide it for 7 days.

**Why this priority**: these are the failures that cost money silently (plan §15). The Synapse team already gets the
ad ones in the console (018); here the owner is told too.

**Independent Test**: on the sample clinic, seed each condition (an ad spending 3 days with no lead, 6 of 20
conversations waiting past the reply limit yesterday, no-shows up from 8% to 25% with 6 no-shows, a day with spend and
2 of 10 new WhatsApp leads carrying an ad id, quality changed from green to yellow); run the nightly check; see five
alerts, each once, each with its button; remove each condition and see each alert close the next night.

**Acceptance Scenarios**:

1. **Given** each condition of FR-031 holds, **When** the nightly check runs, **Then** one alert of that kind is raised
   for the clinic, at most one per kind and subject per day.
2. **Given** an open alert, **When** its condition no longer holds at the next check, **Then** it closes by itself and
   stays in the alert history.
3. **Given** the owner hides an alert, **When** the condition still holds, **Then** it does not show again for 7 days.
4. **Given** an ad alert, **When** a member without `reports.money_ads` uses the app, **Then** they never see it.
5. **Given** a clinic with less than 8 weeks of appointments, **When** the no-show check runs, **Then** it compares with
   the history it has only if there are at least 4 weeks, else it stays silent.

---

### User Story 6 - About ten suggestions, each with a clear rule and an action button (Priority: P2)

The dashboard shows **suggestions** («مقترحات»), each a short sentence with the number behind it, the money at stake
when it can be estimated, and a button that does the next step when possible: open a list, make call tasks for
reception, open a flow or a preset, open an ad. Each suggestion follows a written rule (FR-036); the owner can mark it
"done" or "not now" (hidden 14 days). Suggestions are ordered by the money at stake.

**Why this priority**: the plan asks the system to say what to do next (constitution VI; plan §12.6); the weekly
report shows the top three.

**Independent Test**: on the sample clinic, seed each rule's condition one at a time and see exactly that suggestion
appear with the right count and button; press "Make call tasks" on "recall not booked" and see one "Do now" task per
person, never two for the same person; mark it "not now" and see it hidden.

**Acceptance Scenarios**:

1. **Given** the condition of a suggestion holds, **When** the dashboard opens, **Then** the suggestion shows with its
   count, its money at stake (when defined) and its button.
2. **Given** "Make call tasks" is pressed for 12 people, **When** reception opens "Do now", **Then** 12 call tasks
   exist with the reason of the suggestion; pressing again adds none for people who already have an open task.
3. **Given** a suggestion whose button needs a permission the member lacks (applying a preset is for the Synapse team),
   **When** it is shown, **Then** the button says what to ask ("ask the Synapse team to turn it on") instead of acting.
4. **Given** a suggestion marked "done", **When** its condition still holds after 14 days, **Then** it shows again.
5. **Given** no suggestion holds, **When** the dashboard opens, **Then** it says "nothing to suggest now" and why
   (for example "everything was answered on time this week").

---

### User Story 7 - Weekly reports for the clinic owner, inside Reports (Priority: P2)

At the end of each week the server prepares the clinic's **weekly report** and the owner gets an in-app notice "Your
weekly report is ready". **Reports › Weekly reports** («التقارير الأسبوعية») lists the weeks, newest first. Each week
shows: "Synapse earned you" for the week and since the start, leads, bookings, arrivals, revenue, ad spend and ROAS,
unanswered and late messages, no-show rate, each against the week before; the alerts that were open; and the **top 3
suggestions** with their buttons (a suggestion that no longer holds says "no longer needed"). A week once prepared
does not change.

**Why this priority**: the owner's own request (plan §12.7, §18.3); it brings the owner back to the numbers every
week without WhatsApp.

**Independent Test**: on the sample clinic, run the weekly job for a sample week; the report's figures equal the
dashboard for the same week; record a late payment for that week afterwards and see the stored report unchanged with a
line "1 late entry arrived after this report was prepared"; open it offline.

**Acceptance Scenarios**:

1. **Given** the week ends, **When** the weekly job runs, **Then** one report is prepared per clinic and week (never
   two), and the owner gets one notice.
2. **Given** a prepared report, **When** late data arrives for that week, **Then** the report keeps its figures and
   shows how many late entries arrived since, and the dashboard for that week shows the updated figures.
3. **Given** the clinic was switched off or had no activity, **When** the week ends, **Then** a report is still
   prepared, saying "no activity this week" or "the clinic was off", never an empty page.
4. **Given** a member other than the owner and the Synapse team, **When** they open Reports, **Then** Weekly reports
   is not listed.
5. **Given** the owner opens a report offline, **When** it is among the last 52 weeks, **Then** it opens from the PC.

---

### User Story 8 - The Synapse team sees the same, and across clinics (Priority: P3)

Inside a clinic in agency mode the Synapse team sees everything the owner sees. In the admin console, the clinics
overview shows for each clinic "earned you" this month, open alerts by kind and the date of the last weekly report, so
the team knows which clinic needs attention before the owner calls.

**Why this priority**: the team runs the growth engine for clinics (plan §14); the owner's screens work without it.

**Independent Test**: with two sample clinics, open the console overview; each clinic's figure equals its own card,
and alerts match each clinic's dashboard.

**Acceptance Scenarios**:

1. **Given** two clinics, **When** the console overview opens, **Then** each shows its own figures and nothing of the
   other mixes in.
2. **Given** an alert closes in a clinic, **When** the overview is refreshed, **Then** it no longer counts it.

---

### Edge Cases

- **One payment, several reasons to count** (from an ad and followed by a flow, or in two flows): counted once, by the
  order of FR-012; the detail names the other reasons as "also".
- **A person from an ad, after 90 days**: the ad no longer claims their payments; a bring-back or next-treatment flow
  may claim later payments under its own rules; otherwise they do not count.
- **"Returning via ad"** (018: a visit or payment before the first ad touch): not a new patient from an ad; their
  payments may count only through a flow ("brought back"), never under "new patients from ads".
- **A booking made before entering a flow** (reminders, a person who booked then got a follow-up): the payment of that
  visit never counts for the flow.
- **Refunds**: lower the period in which they are recorded, in the same part as the payment they reverse; a period can
  go negative and is shown so.
- **Deposits and credit**: deposits count as payments; using credit does not count again (as 018).
- **Test runs and test numbers**: never count anywhere in this spec.
- **A flow archived or changed to another report group**: a person's run keeps the group the flow had when they
  entered it (like its version, 017), so past payments keep their group; its numbers stay in the period they belong
  to.
- **Merged persons** (016 merge): the kept person keeps the earliest first touch and every run; a payment is counted
  once.
- **A family sharing one number**: each family member counts by their own file (touches, runs, payments).
- **Still maturing windows**: a period whose 90-day (ads) or 120-day (flows) windows have not ended carries a "still
  counting" mark; the past is never rewritten except by late data, which the weekly report notes.
- **Late offline payments**: count on their own date when they sync; the dashboard updates; a prepared weekly report
  notes them.
- **Sample ad account** (018): every figure that uses sample spend carries the "sample" mark; a live clinic never mixes
  sample numbers.
- **No ad account, no flows, or a brand-new clinic**: the card shows zero with "Synapse starts counting from [growth
  start date]"; tiles and alerts that need history say why they are empty.
- **Currency**: money paid is in the clinic's currency; ad spend is converted as in 018 and marked when the rates
  differ.
- **Time zones**: periods and weeks follow the clinic's time zone and day-change hour; ad spend follows the ad
  account's day (as 018), noted when they differ.
- **Branch filter**: everything except ad spend, ROAS and the net "earned you" can be filtered by branch; those say
  "whole clinic".
- **The WhatsApp quality is unknown or the number is not connected**: the quality tile says so; no alert is raised
  for "unknown".
- **Several WhatsApp numbers** (one per branch later): quality is shown per number; the alert names the number.
- **Licence stopped or clinic switched off remotely**: reports still open read-only from what the PC holds; the nightly
  checks and the weekly job stop and resume without double reports.
- **A suggestion's button acts on people who changed since** (booked, said stop): call tasks are made only for people
  still matching the rule at the moment of pressing; "do not message" and "stop" people get no message-based action.
- **Spend visibility**: a non-owner member never receives spend, ROAS, ad alerts, ad suggestions, "earned you" or
  weekly reports on their device.

## Requirements *(mandatory)*

### Functional Requirements

**Place and who sees what**

- **FR-001**: Reports MUST gain a **Growth** section listed first for members allowed to see it, holding: the "Synapse
  earned you" card, the Growth dashboard (with alerts and suggestions), Funnel, Flows and messages, Weekly reports, and
  a link to From ad to cash (018). The existing today's summary and the Phase 1 reports MUST stay as they are.
- **FR-002**: A new permission **`reports.growth`** MUST let a member see the Growth dashboard (without money from
  ads), the Funnel (without campaigns) and Flows and messages (without message cost); the owner and the Synapse team
  hold it; the owner MAY give it to other roles (a branch manager, for example).
- **FR-003**: Ad spend, ROAS, campaign filters, ad alerts, ad suggestions and message cost MUST be visible only to
  holders of **`reports.money_ads`** (018: the owner and the Synapse team only); they MUST NOT appear on any other
  role's screen, the Today or desk screens, the Inbox, Automation screens or a person's profile.
- **FR-004**: The "Synapse earned you" card and its detail, the "brought back" money amount, and Weekly reports MUST be
  visible only to holders of `reports.money_ads` (owner and Synapse team). *Safer default, owner to confirm (owner
  list item 3).*
- **FR-005**: The data behind these figures MUST reach only the devices of members allowed to see them; a member of one
  clinic MUST never see another clinic's figures, alerts, suggestions or weekly reports.
- **FR-006**: Every Growth screen MUST work offline from the last sync for the figures computed on the PC, and MUST say
  when server-prepared figures (since the start, weekly reports, the number's quality) were last prepared.
- **FR-007**: From ad to cash MUST stay the one place for per-ad spend and ROAS; the Growth screens MUST reuse its
  definitions and link to it on the same period, and MUST NOT show different numbers for the same thing.

**"Synapse earned you" (definition)**

- **FR-008**: Each clinic MUST have a **growth start date**: by default the day its WhatsApp was first connected
  (016) or its first flow was activated, whichever came first; the Synapse team MAY set it in the console. "Since the
  start" MUST count from that day.
- **FR-009**: "Synapse earned you" for a period MUST be the net money (payments and deposits minus refunds, exact
  minor units, from the clinic's own money records) **recorded in the period** that is **attributed** to Synapse by
  FR-010 to FR-012, split into three parts: **new patients from ads**, **leads won by follow-up flows**, **patients
  brought back**.
- **FR-010**: A payment MUST be attributed to **new patients from ads** when the payer's first touch is a Meta ad
  (018's first-ad credit; an ad id, connected or not; a boosted post is not an ad, as for 018's outcomes), the payer
  is not "returning via ad" (018), and the payment is within **90 days** of the first touch (the same window as 018's
  ROAS).
- **FR-011**: A payment MUST be attributed to a **flow** when the payer entered a flow whose report group is **new
  leads**, **bring back** or **next treatment** (FR-024), in a real run (not test mode, not a test number) in which at
  least one message was delivered or a call task was done; the payment is within **120 days** of entering (017's
  window); and the visit or booking it pays for was made **after** entering (a booking that existed at entry never
  counts). It counts under **leads won by follow-up flows** when the payer had no visit before entering, and under
  **patients brought back** when they did.
- **FR-012**: Each payment MUST be counted at most once, in this order: (1) new patients from ads, (2) the flow entered
  most recently before the booking that the payment pays for; reasons not used MUST be shown as "also" in the detail
  and never added.
- **FR-013**: Refunds MUST lower the period in which they are recorded, in the part of the payment they reverse; a
  refund of a payment that never counted MUST NOT change the figure.
- **FR-014**: For holders of `reports.money_ads` the card MUST also show, for the same period, the ad spend (018's
  figure) and the message cost (017's spend days), and the figure after subtracting them, labelled "after what you
  spent through Synapse"; the Synapse subscription is not subtracted. *Safer default, owner to confirm (owner list
  item 4).*
- **FR-015**: The card MUST say in one plain sentence how the figure is counted, including that some of these people
  might have come anyway; it MUST never use the words "caused by". A "How is this counted?" sheet MUST explain the
  three parts, the windows and the order.
- **FR-016**: Opening the card MUST show the months since the start with the three parts, and for a month or part the
  people with their source (ad name, flow name), their counted payments, refunds and the "also" reasons, each opening
  the person's profile.
- **FR-017**: Figures whose windows are still open MUST carry a "still counting" mark; the card MUST show the number of
  people behind each figure.

**Growth dashboard**

- **FR-018**: The dashboard MUST show for the chosen period (today, this week, last week, this month — the default —,
  last month, a custom range of up to 400 days), each with the previous period of the same length:
  - **Leads**: people whose first contact with the clinic through a message channel falls in the period, split by
    source (from an ad, from a boosted post (as 018), direct message, unknown).
  - **Bookings**: appointments created in the period (later cancellations shown apart), split into new people and
    existing patients.
  - **Arrivals**: people who arrived in the period (an arrived appointment or a queue ticket), new and existing.
  - **Revenue**: net money collected in the period, equal to the Income report (015) for the same period and branch.
  - **Ad spend** and **ROAS** (owner only): 018's figures for the same period.
  - **Pending money**: (a) unpaid balances owed by patients now (equal to the Debts report, 015) and (b) treatment
    proposed and not done: journeys at stage "plan" (016) valued at the current list price of their service when the
    subject is a service, counted without a value otherwise.
  - **Recall not booked**: people in a run of a **bring back** or **next treatment** flow that is active or ended in
    the period without its goal, who received at least one message or call and have no booking since entering.
  - **Unanswered messages**: conversations waiting for a reply now and how many of them waited past the clinic's reply
    limit; for the period, the share of conversations whose first reply came after the limit and the median first
    reply time.
  - **WhatsApp number**: its quality (high, medium, low, unknown) and daily messaging limit, with the time read.
- **FR-019**: Each tile MUST open the list or report behind it with the same period and filters, and the list's count
  MUST equal the tile.
- **FR-020**: A branch filter MUST apply to every tile except ad spend, ROAS and the WhatsApp number, which MUST say
  "whole clinic".
- **FR-021**: A tile that cannot be computed MUST show a dash with a plain hint (as 018), never zero by default.

**Funnel and reasons for loss**

- **FR-022**: The funnel MUST count the people whose first contact falls in the period (cohort) through new lead →
  replied → Ready (017 temperature) → booked → arrived → paid, with counts, step-to-step and overall shares, the median
  time from first message to booking, and filters by source and (owner only) by campaign; a person who reached a later
  step without an earlier one MUST be counted at every step they reached and shown as "skipped" for the others.
- **FR-023**: Marking a journey lost MUST ask for a reason from a short list (price, went to another clinic, far or bad
  timing, fear, later / not now, no answer, wrong number, not interested, other) with an optional note; existing
  written reasons MUST count as "other (written)". The loss table MUST show, for the cohort: journeys lost by reason,
  "not interested" or "stop", "can't reach", "went quiet" (no booking and no message from them for 30 days), and the AI
  concerns (017) of people who did not book.

**Flows and messages**

- **FR-024**: Each flow MUST have a **report group**: new leads, bring back, next treatment, or reminders and care.
  New flows MUST get a suggested group from their trigger (a new-lead rule → new leads; a service or diagnosis rule →
  next treatment; a nightly "no visit" rule → bring back; an appointment rule → reminders and care), editable by
  members who manage automation; shipped presets MUST carry their group; reminders and care flows MUST never count in
  "earned you".
- **FR-025**: The page MUST show per flow and per group for the period: entered, sent, delivered, read, replied, "not
  interested / stop", booked and arrived after entering, money "after the flow" (017), and for `reports.money_ads`
  holders the message cost; totals per group MUST equal the sum of their flows.
- **FR-026**: The page MUST show **"Synapse brought you back X"**: the number of existing patients who arrived after
  entering a bring-back or next-treatment flow (within 120 days, counted once per person per period), since the start
  too, and for `reports.money_ads` holders the money they paid (equal to the "patients brought back" part of FR-011).
- **FR-027**: Each message (template or step) MUST show delivered, read, replied, booked and stop rates for the period,
  and MUST carry a warning when, with at least 40 sent, the stop or "not interested" rate is 5% or more, or the read
  rate is 60% or more with replies under 5%.

**Alerts**

- **FR-028**: Alerts MUST be synced rows shown on the Growth dashboard and in the app's alerts list, in plain words,
  with what to do and a button to the right place; each MUST close by itself when its condition ends and stay in a
  history; the owner MUST be able to hide one for 7 days.
- **FR-029**: The conditions MUST be checked every night after the day's data and spend pull, and those that need only
  the PC's data MUST also be checked on the PC when the dashboard opens; an alert MUST be raised at most once per kind
  and subject per day.
- **FR-030**: Alerts MUST be seen by the owner and the Synapse team; ad alerts only by `reports.money_ads` holders;
  members with `reports.growth` see the other alerts.
- **FR-031**: The five alerts and their default conditions (Synapse team can change the numbers per clinic):
  1. **Ad with no result**: an ad spent on each of the last 3 days with no new lead from it, or spent more than 3 times
     the clinic's average cost per booking over the last 14 days with no booking. Button: open the ad in From ad to
     cash.
  2. **Late messages**: yesterday at least 5 conversations needed a reply and 20% or more of them waited past the reply
     limit, or one conversation waited more than 4 hours inside opening hours. Button: open the Inbox's waiting list.
  3. **Rising no-shows**: over the last 14 days, at least 5 no-shows and a no-show rate (no-shows ÷ appointments due,
     cancellations excluded) at least 10 points above the clinic's rate of the 8 weeks before (needs at least 4 weeks
     of history). Button: open the no-shows list; if no reminder flow is active, "turn on reminders".
  4. **Tracking problems**: a day with ad spend on which fewer than half of the new WhatsApp leads carried an ad id
     (018's rule); spend not updated for more than 48 hours or the ad connection broken; or the WhatsApp connection
     broken. Button: open Settings › Ads or Settings › Messages, with "tell the Synapse team" in words.
  5. **WhatsApp number quality**: the number's quality is medium or low, or dropped since the previous reading, or its
     daily limit went down (since 2025-10-07 Meta sets the limit for the clinic's whole business account and no longer
     lowers it for quality, so this part is rare). Button: open Flows and messages sorted by stop rate.
- **FR-032**: The server MUST read each connected number's quality and daily limit (the business account's, read
  through the number) at least once a day and keep the
  readings of the last 90 days, so a drop can be detected.
- **FR-033**: The Synapse team's existing ad alerts (018) MUST stay; this spec adds the owner's copy, never a second
  alert for the team.

**Suggestions**

- **FR-034**: Suggestions MUST be computed from written rules (FR-036), shown with their count, their money at stake
  when defined, and a button when an action exists; at most one suggestion per rule at a time.
- **FR-035**: Suggestions MUST be ordered by money at stake (highest first), then by the fixed order of FR-036. Money at
  stake MUST be: the amount when the rule is about money (debts, plans, spend), else the number of people × the
  clinic's average net payment per arriving patient over the last 90 days, marked "estimate".
- **FR-036**: The ten suggestions and their rules (numbers are defaults the Synapse team can change per clinic):
  1. **Answer faster**: the median first reply time over the last 7 days is above the reply limit. Button: open the
     Inbox's waiting list.
  2. **Turn on the 72-hour race**: at least 5 new leads from ads in the last 14 days and no active new-leads flow
     started by an ad lead. Button: open the flow if it exists paused (owner can activate), else "ask the Synapse team
     to apply the preset" (the team applies it).
  3. **Turn on appointment reminders**: no active reminders-and-care flow started by a booking, and a no-show rate of
     10% or more over the last 30 days. Button: as 2, for the reminder preset.
  4. **Call the Ready leads**: leads Ready (017) with no booking and no message or call from the clinic in the last 48
     hours. Button: make call tasks.
  5. **Recall not booked**: at least 5 people counted in "recall not booked" (FR-018) for more than 14 days. Button:
     make call tasks.
  6. **Treatment not done**: journeys at stage "plan" older than 30 days with no booking. Button: make call tasks.
  7. **Services with no next step**: a service or diagnosis recorded at least 10 times in the last 30 days with no
     rule leading to a flow (017's "Next step" tab). Button: open that tab on the service.
  8. **Weak ad** (owner only): an ad whose cost per booking over the last 14 days is more than twice the account's, with
     at least the account's average cost per booking spent. Button: open the ad in From ad to cash, with the best ad of
     the same period named.
  9. **Change a message**: a message carrying a warning of FR-027. Button: open its flow step.
  10. **Collect old balances**: unpaid balances older than 30 days. Button: open the Debts report (015) on those
      patients.
- **FR-037**: "Make call tasks" MUST create one reception "Do now" call task (016) per person still matching the rule
  at the moment of pressing, never a second open task for the same person and reason, never for "do not message" or
  "stop" people when the task is a message, and MUST ask once with the count before creating.
- **FR-038**: No suggestion button MUST send a message, change money, pause or edit an ad, or apply a preset by itself;
  buttons only open screens, make call tasks, or activate an existing paused flow for a member who manages automation.
- **FR-039**: The owner MUST be able to mark a suggestion "done" or "not now"; either hides it for 14 days; each mark is
  kept with who and when.

**Weekly reports**

- **FR-040**: A week MUST run from **Saturday 00:00 to Friday 24:00** in the clinic's time zone (owner to confirm; a
  clinic setting). The server MUST prepare the week's report once per clinic and week after the Friday night jobs and
  the spend pull, by Saturday 08:00 clinic time, whether or not any PC is on.
- **FR-041**: A weekly report MUST keep: "Synapse earned you" for the week and since the start with its three parts;
  leads, bookings, arrivals, revenue, ad spend and ROAS, unanswered and late messages, no-show rate, the number's
  quality, each with the week before; the alerts open during the week; and the top 3 suggestions at preparation time
  with their counts and money at stake.
- **FR-042**: A prepared weekly report MUST NOT change; it MUST show how many late entries for its week arrived after
  it was prepared. Its suggestions' buttons MUST check the rule again when pressed and say "no longer needed" when it
  no longer holds.
- **FR-043**: The owner MUST get an in-app notice (synced alert row and the Windows notice of 016) when a report is
  ready; nothing about the weekly report MUST be sent on WhatsApp or any other outside channel.
- **FR-044**: A week with no activity, or with the clinic off, MUST still get a report saying so.

**Synapse team**

- **FR-045**: In agency mode the Synapse team MUST see every Growth screen as the owner does; the admin console's
  clinics overview MUST show per clinic "earned you" this month, open alerts by kind, and the last weekly report's
  date.
- **FR-046**: The Synapse team MUST be able to change per clinic the growth start date, the alert and suggestion
  numbers, and the week's first day, each change written to the platform audit.

**Computing, life rules and language**

- **FR-047**: Figures for the current and recent periods MUST be computed on the PC from synced data where the PC holds
  it; figures that need history the PC does not hold (since the start, payments beyond the PC's window of flow runs,
  the number's quality) MUST be prepared by the server every night per clinic and month and synced; both MUST follow
  the same definitions and give the same figure for the same month.
- **FR-048**: Every table this spec adds MUST have a written life rule: monthly "earned you" summaries kept for the life
  of the clinic (small: one row per clinic, month and part); weekly reports 25 months on the server and the last 52
  weeks on the owner's devices; alerts and their history 12 months; suggestion marks 12 months; quality readings 90
  days.
- **FR-049**: Every screen, alert, suggestion and explanation MUST be in Arabic (Egyptian and Gulf wording) and
  English; nothing MUST assume dentistry.
- **FR-050**: Growth screens MUST NOT be printed or exported in this spec (spend and earned figures stay inside the
  app, as 018). *Owner to confirm (owner list item 12).*

### Key Entities

- **Growth start date**: per clinic, the day "since the start" counts from, with who set it.
- **Attributed payment**: a computed link from one payment or refund to one part (ads, new-lead flows, brought back),
  with its source (ad or flow run) and its "also" reasons; computed, not stored, except inside the monthly summary.
- **Monthly earned summary**: per clinic, month and part: net amount and people, prepared nightly by the server for
  months the PCs cannot compute, with when it was prepared.
- **Flow report group**: a setting on each flow (new leads, bring back, next treatment, reminders and care).
- **Loss reason**: a fixed list on a lost journey, with an optional note.
- **Number quality reading**: one reading of a WhatsApp number's quality and daily limit, with its time.
- **Growth alert**: one raised condition for one clinic (kind, subject, numbers behind it, opened, closed, hidden
  until), synced to the members allowed to see it.
- **Suggestion mark**: "done" or "not now" on one suggestion rule for one clinic, with who and when.
- **Weekly report**: one frozen summary per clinic and week (figures, open alerts, top 3 suggestions, late entries
  count), with when it was prepared.
- **Growth thresholds**: per clinic, the numbers of the alerts and suggestions, defaults from Synapse.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The clinic owner sees "Synapse earned you" for this month and since the start within 5 seconds of
  opening Reports, and can say which people it comes from in under 1 minute.
- **SC-002**: On the recorded sample clinic, every figure of the card, the dashboard, the funnel, the flows page and a
  sample weekly report equals a hand-worked expected sheet exactly.
- **SC-003**: In a test of 1,000 payments and refunds mixing ad people, flow people, both, reminders, test runs, late
  syncs and merges, no payment is counted twice and none from a reminder flow or a test run is counted.
- **SC-004**: For the same month, the card's figure computed on a PC equals the server's prepared figure exactly.
- **SC-005**: Each of the five alerts is raised within 24 hours of its seeded condition and closes within 24 hours of
  its end; no alert is raised twice for the same kind and subject on the same day.
- **SC-006**: Each of the ten suggestions appears when its seeded condition holds and never when it does not; "Make
  call tasks" never creates a duplicate open task.
- **SC-007**: 99% of weekly reports are ready by Saturday 08:00 clinic time, and no clinic gets two reports for one
  week.
- **SC-008**: A walk-through of every screen as receptionist, doctor, accountant and branch manager (with
  `reports.growth`) finds no ad spend, ROAS, message cost, "earned you" amount or weekly report.
- **SC-009**: The Growth dashboard opens in under 2 seconds offline for a clinic with 12 months of data, 20,000
  people, 200 ads and 30 flows.
- **SC-010**: Sherif presents a clinic's month to a doctor from the Growth section alone in under 5 minutes, and the
  doctor can repeat what "earned you" means in his own words (feedback round after the station).

## Assumptions

- **"Earned you" is honest, not causal.** Nobody can know which of these people would have come anyway; the figure is
  the money paid by people Synapse brought (ads) or worked on (flows), with the windows and the order of FR-010 to
  FR-012, and the card says so. The windows reuse what the owner already agreed: 90 days for ads (018 ROAS), 120 days
  for flows (017 decision 9).
- **Messages answered by hand in the Inbox without a flow are not counted** in "earned you" (the Inbox is a tool, not a
  campaign); they appear in leads, bookings and the funnel.
- **Reminders and care flows are never counted** (the person had already booked); their value shows as no-shows going
  down, not as money.
- **Pending money** has no treatment plans yet (dental mode is the last station); it uses unpaid balances and journeys
  at stage "plan" valued at the list price. When treatment plans arrive, their open items replace the second part.
- **Week**: Saturday to Friday, the Egyptian working week, a clinic setting; prepared after Friday night's jobs.
- **Money at stake** is an estimate from the clinic's own average payment per arriving patient over 90 days, labelled
  "estimate".
- **Device windows**: PCs hold 13 months of spend (018), active flow runs and those ended in the last 90 days (017) and
  the clinic's money; anything beyond comes from the server's nightly monthly summary. Storing this summary is a
  justified exception to "no stored value that can be computed" (plan §16) because PCs do not hold the history; the
  plan's Constitution Check records it.
- **Number quality** is read from Meta once a day by the server with the clinic's existing WhatsApp access; no new
  owner permission is needed (to be checked in research).
- **Loss reasons** become a short list (FR-023); the change to 016's "mark lost" dialog is small and part of this
  spec.
- **Permissions**: `reports.growth` is new and given to the owner and Synapse team by default; `reports.money_ads`
  (018) stays owner-only and gates every money-from-ads figure, "earned you" and weekly reports.
- **Tests are few** (constitution X): one database test file for the attribution of "earned you" (order, windows,
  refunds, no double count, test runs excluded), the alerts and suggestions rules, visibility and isolation; one Dart
  test of the same attribution against the sample expected sheet (PC equals server); one offline test of the
  dashboard; goldens of new shared components.
- **Sample data**: 018's sample clinic is extended with sample flows, runs, quality readings and no-shows so every
  story can be built and tested before a live clinic.
- **Windows first**; the screens work at tablet width.

## Dependencies

- Spec 018 applied on dev (M1–M12, sync streams, `ads_report`), because spend, ROAS, first-ad credit and the sample
  clinic come from it.
- Spec 017 as built: flows, runs, step statistics, money "after the flow", message spend, presets, the "Next step" tab,
  AI concerns, temperature.
- Spec 016 as built: leads, touches, conversations and the reply limit, journeys, "Do now" tasks, alerts list, the
  WhatsApp connection row.
- Spec 015 as built: the Reports tab, Income, Debts and Appointments reports, `reports.view`.
- Owner actions in section B below; none is needed to build and test with the sample clinic.

## Out of Scope

- Plan §12 "later": platform comparison, revenue by service, conversations reports, team performance, retention,
  no-shows and appointments reports beyond the no-show alert.
- Rebuilding From ad to cash (018); per-ad figures stay there.
- Sending any report or alert on WhatsApp, SMS or e-mail; phone push notices (station 9).
- Printing or exporting Growth screens and weekly reports (unless owner item 12 is answered otherwise).
- Actions that act outside the app by themselves: pausing or editing ads, sending messages, applying presets.
- Treatment plans and dental mode (station 10); forms and their reports (station 8).
- A causal measure of "what would have happened anyway" (control groups, hold-outs).

## Owner decisions and actions (for Karim)

### أ. قرارات محتاجين تأكيدك (المقترح بين القوسين)

1. **«Synapse كسّبك» بيتحسب إزاي:** الفلوس اللي دفعها ناس جم من إعلان (أول ٩٠ يوم من أول تواصل، زي الـ ROAS في 018)، أو ناس دخلوا flow (ليدز جداد، رجوع، علاج جاي) وحجزوا **بعد** ما دخلوا ودفعوا جوه ١٢٠ يوم (زي «الفلوس بعد الـ flow» في 017). كل دفعة بتتحسب **مرة واحدة**: الإعلان الأول، وبعده آخر flow قبل الحجز. **(موافق)**
2. **flows التذكير والرعاية (تذكير الميعاد، التعليمات بعد الإجراء) ما بتتحسبش في «كسّبك»**، لأن المريض كان حاجز أصلًا. الرسايل اللي اترد عليها بالإيد في الـ Inbox من غير flow برضه ما بتتحسبش. **(موافق: الرقم أقل بس محدش يقدر يطعن فيه)**
3. **مين يشوف «Synapse كسّبك» والتقارير الأسبوعية:** صاحب العيادة وفريق Synapse بس (نفس صلاحية `reports.money_ads`). الداشبورد من غير فلوس الإعلانات والقمع وأداء الـ flows ليهم صلاحية جديدة `reports.growth` يقدر صاحب العيادة يديها لمدير الفرع. **(موافق)**
4. **نعرض «كسّبك» بعد خصم اللي اتصرف** (صرف الإعلانات + تكلفة الرسايل في نفس الفترة) جنب الرقم الكامل، لصاحب العيادة بس، ومن غير خصم اشتراك Synapse (التسعير لسه). **(موافق)**
5. **«من ساعة ما بدأ» = من أول يوم اتربط فيه واتساب العيادة أو اتفعّل أول flow**، وفريق Synapse يقدر يغيّره من الأدمن. **(موافق)**
6. **«الفلوس المعلقة» دلوقتي = الفلوس اللي على المرضى + العلاج المقترح اللي ما اتعملش** (رحلة في مرحلة «خطة» بسعر الخدمة في لستة الأسعار)، لحد ما خطط العلاج تيجي مع وضع الأسنان. **(موافق)**
7. **كل flow ليه «مجموعة تقرير»:** ليدز جداد · رجوع (recall) · علاج جاي · تذكير ورعاية. السيستم بيقترحها من القاعدة اللي بتشغّله، والـ presets جاية بيها، وشريف يقدر يغيّرها. **(موافق)**
8. **أسباب الرفض تبقى لستة قصيرة** بدل الكتابة الحرة: السعر · راح عيادة تانية · بعيد أو الميعاد مش مناسب · خوف · بعدين · مبيردش · رقم غلط · مش مهتم · سبب تاني (مع ملاحظة). القديم المكتوب يتحسب «سبب تاني». **(موافق؟ شريف يراجع اللستة)**
9. **الأسبوع من السبت للجمعة** بتوقيت العيادة، والتقرير الأسبوعي يجهز السبت الساعة ٨ الصبح بالكتير، وإشعار جوه البرنامج بس (مش واتساب). **(موافق)**
10. **التقرير الأسبوعي بيتقفل** بعد ما يجهز (ما يتغيرش)، ولو جت بيانات متأخرة يكتب «وصل X حاجة متأخرة بعد التقرير»، والداشبورد بيوري الرقم المحدّث. **(موافق)**
11. **أرقام التنبيهات والمقترحات الافتراضية** (FR-031 وFR-036): مثلًا إعلان صرف ٣ أيام من غير ليد · ٢٠٪ من المحادثات اتأخرت عن حد الرد · الغياب زاد ١٠ نقط عن متوسط ٨ أسابيع · رسالة ٥٪ وقفوا بعدها. فريق Synapse يقدر يغيّرها لكل عيادة. **(موافق؟ شريف يراجع الأرقام)**
12. **من غير طباعة ولا Excel** لصفحات النمو والتقارير الأسبوعية دلوقتي، عشان أرقام الصرف و«كسّبك» ما تطلعش برا البرنامج (زي 018). **(موافق؟)**
13. **زرار المقترحات ما بيعملش حاجة لوحده برا البرنامج:** بيفتح شاشة، أو يعمل مهام اتصال للريسبشن (بعد ما يسأل مرة بالعدد)، أو يفعّل flow موجود متوقف. تطبيق preset لفريق Synapse بس. **(موافق)**
14. **تكلفة الرسايل لكل flow** تظهر في التقارير لصاحب العيادة وفريق Synapse بس، ومش في شاشات الأتمتة (قرارك في 017 فاضل زي ما هو). **(موافق)**
15. **تقييم رقم الواتساب** يتقري من ميتا مرة كل يوم ونحتفظ بآخر ٩٠ يوم عشان نعرف لو نزل. **(موافق)**
16. **البوست المموّل (boosted post) مش إعلان** في «كسّبك»، زي ما 018 ما بيبعتش نتايجه لميتا. بيظهر في الليدز في سطر لوحده. **(موافق؟ جديد من الـ plan)**
17. **صلاحية `reports.growth` لازم معاها صلاحية الـ Inbox والأتمتة** (عشان مفيش بيانات تنزل على جهاز ما كانتش بتنزل عليه). محرر الأدوار بيشغّلهم مع بعض. **(موافق؟ جديد)**
18. **الفترات القديمة:** الشهور اللي فاتت بتيجي جاهزة من السيرفر كل ليلة وتشتغل أوفلاين؛ أي مدة مخصوصة أقدم من اللي على الجهاز (حوالي شهرين ونص للـ flows، شهر للرسايل) محتاجة نت. **(موافق؟ جديد)**
19. **حد الرسايل اليومي بقى على مستوى حساب البيزنس كله من ميتا (من أكتوبر ٢٠٢٥) ومش بينزل لو الجودة وقعت**؛ تنبيه الجودة فاضل زي ما هو، وتنبيه «الحد نزل» هيبقى نادر. **(للعلم)**
20. **تكلفة الرسايل موجودة أصلًا من 017 على أجهزة اللي معاهم صلاحية الأتمتة (مش ظاهرة في أي شاشة)**؛ المحطة دي مش بتوسّعها. نقفلها من على أجهزتهم في spec جاية؟ **(مقترح: أيوه، في الـ backlog)**

### ب. مطلوب منك (مش كود)

1. ~~تطبيق spec 018 على dev~~ **اتعمل 2026-11-25** (M1–M12 و`meta-ads` على dev). فاضل نشر الـ sync streams من داشبورد PowerSync.
2. **شريف:** يراجع نصوص المقترحات العشرة والتنبيهات الخمسة بالمصري، والأرقام الافتراضية (بند ١١)، ولستة أسباب الرفض (بند ٨).
3. **شريف:** يحدد «مجموعة التقرير» لكل flow موجود في عيادة التجربة، ويتأكد إن الـ presets الستة متعلّمة صح (السباق = ليدز جداد، التذكير والتعليمات = تذكير ورعاية، ٦ شهور = رجوع، الطربوش بعد العصب = علاج جاي، متابعة الغياب = رجوع).
4. **ورقة أرقام متوقعة لعيادة التجربة** (زي 018): نجهزها احنا من بيانات التجربة، وشريف أو كريم يراجعها بالإيد مرة قبل الاعتماد.
5. **جولة فيدباك:** شريف يعرض قسم النمو على دكتور واحد على الأقل بعد المحطة، ونسجّل الدكتور فهم «كسّبك» إزاي (SC-010).
