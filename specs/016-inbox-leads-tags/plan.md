# Implementation Plan: Messages Inbox, Leads, Tags and Engagement

**Branch**: `016-inbox-leads-tags` (work on `claude/magical-bohr-1puzrr`) | **Date**: 2026-11-23 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/016-inbox-leads-tags/spec.md`, the approved
`docs/growth-engine-plan.md`, and the owner's notes: plan very well; the default is to send to everyone, with "do
not message" per person; an advanced, premium UI; few tests.

## Summary

Part 1 of the growth engine. A clinic's WhatsApp number is connected once by the Synapse team. From then on every
message to it is stored at any hour, becomes a lead with the ad that brought it, and shows in an Inbox inside the
app where reception answers by permission. A lead is joined to the patient it becomes. People carry tags (the
clinic's, the system's, and computed ones that cost no storage) and one temperature worked out from what they do
with messages, with no AI. Reception's "Do now" list tells her whom to answer and call. The Synapse team enters any
clinic with a passcode and can switch a feature off for everyone.

**How it is built.**
- **Receiving** is one small Edge Function per notice: check Meta's signature, call one database function, answer.
  All logic is in Postgres (`wa_ingest`), so it is cheap, transactional and stored once.
- **Sending** goes through a second function that holds the clinic's token; no secret ever reaches a PC.
- **Screens** read the local database, as everywhere in the app. Only sending needs the internet.
- **Devices** receive the last 30 days of messages, and only members with the inbox permission.
- **Nothing is partitioned** and no media is stored ([research.md](research.md) A).

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50 (Windows first, same code for tablet and later phones); Postgres 15
and TypeScript on Deno (Supabase Edge Functions)

**Primary Dependencies**: existing only: flutter_bloc, get_it, dartz, easy_localization, go_router, PowerSync,
supabase_flutter, flutter_local_notifications, url_launcher, package_info_plus. No new package.

**Storage**: Postgres (Supabase) with Vault for the clinics' secrets; SQLite through PowerSync on devices. New
tables and columns in [data-model.md](data-model.md).

**Testing**: few, by the owner's instruction: one pgTAP file (five groups, [contracts/server-contract.md](contracts/server-contract.md));
Dart unit tests for name matching and the "Do now" items; golden pictures of the six new shared components; one
offline test (Inbox readable, reply refused with the reason). `dart format`, `flutter analyze`, the UI rule check.

**Target Platform**: Windows 10/11 desktop; Android tablet layout kept working

**Project Type**: offline-first desktop app with a Supabase backend

**Performance Goals**: a notice answered to Meta in under 1 s; a message visible in a running app within 10 s; a
reply delivered within 5 s; list and filter of 50,000 people by three tags under 1 s; local actions within 100 ms

**Constraints**: free plans (500,000 function calls a month, 500 MB database, PowerSync 2 GB synced); no media
stored; secrets on the server only; every table with a life rule; nothing dental-only; Arabic (three forms) and
English

**Scale/Scope**: 12 new tables, 5 changed; 3 migrations; 2 new Edge Functions and 7 new actions on an existing one;
2 new feature folders (`inbox`, `tags`) and additions to 6 existing ones; 6 new shared components; about 220
strings; target 10 clinics, each up to 1,000 messages a day

## Constitution Check

| Principle | Check | Status |
|---|---|---|
| I. Runnable vertical slices | Seven stories, each ends in something Sherif uses; tasks grouped by story | Pass |
| II. Offline-first | The Inbox, lists, tags and tasks read locally. **Sending a message needs the internet**: added to the allowed exceptions (amendment below) | Pass with amendment |
| III. Money is append-only | No money here | n/a |
| IV. The database is the authority | RLS on every table; permissions rechecked in `wa-send`, `merge_row` and each function; secrets in Vault | Pass |
| V. Nothing is lost | Tag history, events for messages, outcomes and links; the Synapse team's changes are stamped like a member's | Pass |
| VI. Reception UX contract | The system raises the tasks; one screen; questions she cannot skip; plain words; hints | Pass |
| VII. Arabic and English | All strings through `add_strings` and `make_male_arabic` | Pass |
| VIII. Feature-first clean architecture | `lib/features/inbox`, `lib/features/tags`; rules in pure domain files | Pass |
| IX. Generic core | Specialties from the clinic's departments; no specialty column; tags and computed rules are generic | Pass |
| X. Tests are part of the slice | **Fewer tests, by the owner's instruction** (amendment below) | Pass with amendment |
| XI. Scope discipline | Rules, flows, AI, ads, reports and forms are specs 017 and 018 | Pass |
| XII. Phase 2 guard rails | **The consent rule changes by the owner's decision** (amendment below). Statuses only move forward: kept. Engine on the server: kept | Pass with amendment |
| XIII. Premium design | [contracts/ui-contract.md](contracts/ui-contract.md); new components enter the gallery first; a mock-up is approved before coding | Pass |

**Constitution amendment 1.4.0 (made with this plan, in its own commit):**
- **II:** "sending a message to a patient" joins the allowed online exceptions.
- **X:** for the growth engine (specs 016–018) tests cover the risky logic only: receiving, tenant isolation,
  matching, engagement and temperature, tag rules, the flow engine and its sending guards. The Phase 1 rule is
  unchanged.
- **XII, first point, replaced by:** "The default is to send. A number with no recorded permission is a warning
  shown to the person who builds the flow, never a block. A person marked 'do not message', or who wrote 'stop',
  receives no system message; this is checked when a message is queued and again when it is sent."

Re-checked after design: still passing.

## Project Structure

### Documentation (this feature)

```text
specs/016-inbox-leads-tags/
├── spec.md, plan.md, research.md (A–I, R1–R28), data-model.md, quickstart.md (T1–T3, Q1–Q18)
├── contracts/server-contract.md, contracts/ui-contract.md
└── checklists/requirements.md
docs/whatsapp-setup.md            # the team's guide to connect a clinic (written in this spec)
```

### Source Code

```text
supabase/migrations/2026121510xxxx_growth_tables.sql     # M1
supabase/migrations/2026121510xxxx_growth_rules.sql      # M2
supabase/migrations/2026121510xxxx_growth_jobs.sql       # M3
supabase/functions/wa-webhook/index.ts                   # receive
supabase/functions/wa-send/index.ts                      # reply, resend, media, test, health
supabase/functions/platform-admin/index.ts               # + system admins, enter_clinic, connect, app_config
supabase/tests/016_growth.test.sql
powersync/sync-config.yaml                               # inbox stream; new tables in clinic and platform
admin/index.html                                         # system admins, passcodes, connect WhatsApp, switches

lib/core/db/cols/growth_cols.dart, tables.dart, schema.dart
lib/core/sync/data/synapse_connector.dart                # routes for the new tables
lib/core/auth/domain/entities/permission.dart, permission_catalogue.dart   # inbox.view, inbox.reply, tags.manage
lib/core/auth/...                                        # Synapse-team entry; never saved to member_sessions
lib/core/config/app_config.dart (+ watcher)              # remote switches, lowest version
lib/core/alerts/...                                      # toast click opens the route
lib/core/widgets/                                        # AppConversationTile, AppMessageBubble, AppMessageState,
                                                         # AppWindowChip, AppTemperatureChip, AppTagChip,
                                                         # AppTagPicker, AppThreePane (+ gallery, goldens)

lib/features/inbox/
├── domain/ (entities: conversation, message, identity, ad_touch; rules: window_rules.dart, name_match.dart;
│            inbox_repo.dart, inbox_usecases.dart)
├── data/ (local_inbox_datasource.dart, inbox_remote.dart (wa-send), inbox_repo_impl.dart)
└── presentation/ (inbox_screen.dart, widgets/ (list, thread, composer, person_pane, blocking_questions),
                   manager/ (cubits), inbox_alerts_bridge.dart)

lib/features/tags/
├── domain/ (tag.dart, computed_tags.dart, tag_filter.dart, tags_repo.dart, tags_usecases.dart)
├── data/ (local_tags_datasource.dart, tags_repo_impl.dart)
└── presentation/ (tags_settings_screen.dart, temperature_settings_screen.dart, manager/)

lib/features/patients/...     # temperature and tags on the profile and list; ready lists; journeys; "came from";
                              # do-not-message; lead banner and "same person?" in the register sheet
lib/features/desk/domain/do_now.dart, duties.dart (+ data, list, bridge)   # six new kinds and outcomes
lib/features/settings/...     # Messages (connection, limits, my notices)
lib/features/sign_in/...      # "Synapse team" entry
lib/features/shell/...        # Inbox tab with badge; maintenance and update screens
lib/core/router/app_routes.dart, app_router.dart

test/features/inbox/ (name_match_test.dart, window_rules_test.dart, inbox_offline_test.dart)
test/features/desk/ (do_now_messages_test.dart)
test/goldens/ (growth_components_test.dart)
```

**Structure decision.** Two new feature folders. The inbox owns conversations and sending; tags own the catalogue,
computed tags and filters. Patients, desk, settings, sign-in and the shell each gain a small part. All rules that
decide something (windows, matching, "Do now" items) are pure Dart in `domain`; engagement and temperature are
pure SQL on the server so there is one implementation.

## Phases (for /speckit-tasks)

1. **Trials and mock-up.** T1–T3 of the quickstart; the HTML mock-up of the Inbox for the owner's approval; the
   constitution amendment.
2. **Foundation.** M1–M3 applied and tested; permissions; local schema and connector routes; the six shared
   components in the gallery; `app_config` and the lowest-version gate.
3. **US7 (P1): Synapse team.** System admins and passcodes in the dashboard; `enter_clinic`; the sign-in entry; the
   hidden member; connect WhatsApp; the remote switch; `docs/whatsapp-setup.md`.
4. **US1 (P1): Inbox.** `wa-webhook`, `wa_ingest`, `wa-send`; the `inbox` stream; the Inbox screen; media on
   request; older pages; notices and the toast click.
5. **US2 (P1): Leads.** Lead creation and the first touch; shared numbers; the typed-number question; the register
   sheet's link and "same person?"; lead to patient; journeys; "came from".
6. **US3 (P2): Tags.** The catalogue and its settings screen; the flags copied over; `tag_contact`; computed tags;
   the picker; the patient filter; expiry and history.
7. **US4 (P2): Temperature.** Counters, engagement and temperature on the server; the chip everywhere; ready lists;
   the thresholds screen; WhatsApp state and "do not message".
8. **US5 (P2): Do now.** The six kinds, outcomes, the bridge.
9. **US6 (P3): Send by hand.** The task, opening WhatsApp, the outcomes, the daily limit.
10. **Polish.** The pgTAP run and advisors; docs (SUPABASE.md with its stale paths fixed, glossary, Master Plan
    note, growth-engine plan "as built"); the help rule; Sherif's walk Q1–Q18; a feedback round before spec 017.

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| A hard delete in `contact_tags` | Only active tags are kept there, so years of tagging do not grow the table every device syncs | Soft delete keeps every past tag on every device; the fact is not lost, it is in `tag_history` |
| A screen that needs the internet to act (reply) | A message cannot be sent offline | Queuing replies offline would send them hours late into a closed window, at a cost, without the sender knowing |
| Fewer tests than principle X | The owner's instruction for this milestone | n/a (amendment 1.4.0) |
| A passcode per admin instead of one shared passcode | One admin can be removed without changing everyone's secret | A single shared passcode opens every clinic and cannot be withdrawn from one person |
