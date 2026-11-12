# Slice 004 — which model to use at each step

A working guide for building `specs/004-booking-queue`. It is not part of the specification; it says
how to run each Spec Kit step and which Claude model fits it best, from what worked and what went
wrong in slice 003.

## The short version

| Step | Command | Model | Why |
| --- | --- | --- | --- |
| 1. Specify | `/speckit-specify` | **Opus 5.5** (done) | Scope and customer judgment; what goes in this slice and what waits |
| 2. Clarify | `/speckit-clarify` | **Opus 5.5** | Few questions, high impact; needs to weigh the pilot clinic's real work |
| 3. Plan | `/speckit-plan` | **Opus 5.5** | Queue order, offline ticket numbers, clash detection, server rules and sync: mistakes here are expensive later |
| 4. Tasks | `/speckit-tasks` | **Opus 5.5** | Story-by-story order, exact verify steps, nothing left out (slice 003 lost a day to missing registrations) |
| 5. Analyze | `/speckit-analyze` | **Opus 5.5** | Cross-checks spec, plan and tasks for gaps before any code |
| 6a. Implement: server | `/speckit-implement` (server tasks) | **Opus 5.5** | Migrations, row security, merge rules and pgTAP tests guard every clinic's data |
| 6b. Implement: domain rules | `/speckit-implement` (rule tasks) | **Opus 5.5** | Free times, queue order, ticket numbers and clash detection are the heart of the slice; each needs careful tests |
| 6c. Implement: data and sync | `/speckit-implement` (data tasks) | **Sonnet 5.5** | Follows the patterns of slices 002 and 003; review the wiring with Opus at the end of each story |
| 6d. Implement: screens | `/speckit-implement` (UI tasks) | **Sonnet 5.5** | Calendar, queue and booking screens follow the design system and existing widgets |
| 6e. Implement: strings, glossary, docs | `/speckit-implement` (text tasks) | **Haiku 5.5** | Mechanical and checked by the translations test; fast and cheap |
| 7. Review | `/code-review high` | **Opus 5.5** | At the end of each user story, before the commit |
| 8. Security review | `/security-review` | **Opus 5.5** | Once, after the server tasks: row security and the queue write rules |
| 9. Fix a failing or hanging test | — | **Opus 5.5** | Root causes need judgment (slice 003's freeze was one missing registration) |
| 10. Manual checks | — | **Karim** | On Windows, two PCs, Arabic and English: no model can do this part |

Switch the model with `/model claude-opus-5-5`, `/model claude-sonnet-5-5` or `/model claude-haiku-5-5`
before the step.

## Step by step

### 2. Clarify (Opus 5.5)

Run `/speckit-clarify`. The spec has no open markers, but these defaults deserve a yes or no from the
pilot dental clinic before planning:

- the lateness rule: a booked patient more than 15 minutes late waits after those already there;
- the queue order for "Call next": urgent, then booked by time, then the rest by arrival;
- the starting defaults for a new doctor (FR-030), especially the 14-day follow-up window;
- whether "Confirm tomorrow" should list the next working day (Saturday after Thursday) rather than
  the next calendar day.

### 3. Plan (Opus 5.5)

Run `/speckit-plan`. Ask it to cover, in `research.md` and `data-model.md`:

- how a ticket number stays unique per PC and day offline (the device code from slice 002);
- how the queue order is computed from booked time, arrival, urgent and recorded moves, so two PCs
  end with the same order (FR-023);
- how a time clash is found after sync and cleared on every PC (FR-033);
- the free-time calculation on top of slice 003's working hours and dated schedules;
- the server tables (`booking_policies` per doctor, `appointments`, `queue_tickets`, `queue_moves`,
  confirmation calls) with row security, merge rules and pgTAP checks, following `docs/SUPABASE.md`;
- the offline test from Principle II: two PCs, a whole evening offline, then reconnect.

### 4. Tasks (Opus 5.5)

Run `/speckit-tasks`. Check that:

- tasks are grouped by user story (Principle I), P1 stories first;
- every new use case has a registration task, and the locator test that builds every use case
  (added after slice 003's freeze) is extended for the new ones;
- every screen task names its widget test and its manual "run the app" check separately, so a
  screen can be marked built and tested even when the manual check waits for Karim.

### 6. Implement (mixed)

Run `/speckit-implement` one user story at a time, switching models by task type as in the table.
After each story:

1. run the full gate in the background (`dart format`, `flutter analyze`, the UI rules, the stub
   check, `flutter test`) and read the result;
2. run `/code-review high` with Opus 5.5;
3. commit and push.

Lessons from slice 003 to keep:

- a widget test with fakes does not prove the app's wiring; the locator test and a real-route check do;
- widget tests on the real local database cannot see live query results under the test clock, so
  screen tests use fakes;
- long test runs go in the background, never as a blocking command that can time out.

### 10. Manual checks (Karim)

Before slice 004 is called done:

- the reception acceptance test: a new person books, checks in and calls one patient without help;
- two PCs offline for an evening, then reconnect (SC-006, SC-008);
- one week of real use at the pilot dental clinic (SC-009).
