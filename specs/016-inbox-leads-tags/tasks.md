---
description: "Tasks for 016 Messages Inbox, Leads, Tags and Engagement"
---

# Tasks: Messages Inbox, Leads, Tags and Engagement

**Input**: `specs/016-inbox-leads-tags/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: few, by the owner's instruction (constitution X as amended in 1.4.0). Only:
- the pgTAP file T014 (receiving once, isolation, leads, temperature, tags);
- Dart tests T015 (name matching, window rules) and T047 ("Do now" items);
- goldens of the new shared components T012;
- the offline test T030.

**Organization**: by user story, as in plan.md's phases. Tasks are deliberately large: one task is a whole piece a
person can try.

**Conventions for every task**:
- **Strings.** Inbox strings in `lib/core/strings/inbox_strings.dart` (`InboxStrings`, keys `inbox.*`); tag and
  temperature strings in `lib/core/strings/tag_strings.dart` (`TagStrings`, keys `tags.*`). Add them with
  `python3 tool/add_strings.py <file> <Class> rows.json`, each row `[Const, key, English, {ar-EG, ar-EG-male (only
  when a word addresses the user), ar-SA, ar}]`, then `python3 tool/make_male_arabic.py --adopt` and `--check`.
  Gulf wording uses مراجع for patient and الطبيب for doctor.
- **Server functions.** Security definer, empty `search_path`, revoked from public and anon. Patch live functions
  (`merge_row`, `merge_contacts`, `permission_catalogue`, `role_templates`) at exact anchors: raise when the anchor
  is not found exactly once, skip when already applied. Extend checks from their live definition, reading both the
  `ARRAY[...]` and `'{...}'` forms. Append flags with `array_append`.
- **New tables.** The standard columns of `docs/SUPABASE.md` §4, `_stamp` trigger, RLS on with a `_select` policy
  on `my_org_ids()`, no write policy, added to the `powersync` publication, in the same migration. No
  partitioning ([research.md](research.md) A).
- **Screens.** Only `App*` components and tokens ([contracts/ui-contract.md](contracts/ui-contract.md)); every field
  gets `help:`, every Save gets `disabledReason:`; files under 400 lines; nothing dental-specific.
- **Use cases** return `Either`; register everything in `lib/core/utils/services_locator.dart`.
- **Secrets** never leave the server. No media is stored anywhere.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Trials, mock-up and amendment

**Purpose**: settle the three unknowns and get the owner's approval of the look before any screen is coded.

- [X] T001 Run trial T1 of `quickstart.md`: create a throwaway Edge Function `supabase/functions/wa-trial/index.ts` that logs the verified body and answers 200; with the owner's test Meta app (Live mode, unverified business) subscribe the `messages` field to it, send a WhatsApp message from a phone and reply once with `POST /<phone_number_id>/messages`. Record in `specs/016-inbox-leads-tags/research.md` §J "Trial results": did the notice arrive, its exact shape (with and without a click-to-WhatsApp referral), the reply's delivery, any error. Delete the trial function afterwards. **Needs from the owner:** a test number, a Meta app with a system-user token and app secret (see T020's guide). — Done 2026-11-24 with the real `wa-webhook` instead of a throwaway function: signature, receiving, sending, statuses and WhatsApp usernames checked live with Meta's test number (research §J.4).
- [ ] T002 [P] Run trial T3 on Windows 10 and 11 (the owner runs a 10-line Dart snippet given in the same research section, or a `start whatsapp://send?phone=…&text=…` command): Arabic text with the Store WhatsApp app installed, and with it missing; then `https://wa.me/…`. Record which opens with the text in `research.md` §J.
- [X] T003 [P] Build the HTML mock-up of the Inbox for the owner: `specs/016-inbox-leads-tags/mockup/inbox.html`, a single self-contained page using the exact tokens of `docs/DESIGN_SYSTEM.md` §2–§4 (IBM Plex Sans and IBM Plex Sans Arabic), showing the three panes of the UI contract (list with Waiting/All/Mine tabs, thread with bubbles and state ticks, the window strip in all four tones, the blocking "is this their number?" banner, the composer, the person pane with temperature, tags and journeys) plus the "Do now" lines and the tag picker. Toggles for light/dark and Arabic/English (RTL). Realistic Egyptian sample data, no dental-only wording. If Figma is connected, also push the same screens to a new Figma file with `/figma-generate-design`. Publish the HTML for review and **stop for the owner's approval**; fold every requested change back into `contracts/ui-contract.md` before Phase 4.
- [X] T004 Apply the constitution amendment 1.4.0 already committed, and update the docs it touches in the same change: `docs/Master Plan.md` §8–§10 (consent wording points to the new rule), `docs/growth-engine-plan.md` §18 (record "default is to send; do-not-message"), and fix the stale paths in `docs/SUPABASE.md` §4.9 (`powersync/sync-config.yaml`, `lib/core/db/schema.dart`). — Done 2026-11-24 (Master Plan consent wording, growth plan §18, SUPABASE.md paths).

**Checkpoint**: trials recorded, mock-up approved, docs agree.

---

## Phase 2: Foundation (blocking)

- [X] T005 Write migration M1 `supabase/migrations/20261215100000_growth_tables.sql` per [data-model.md](data-model.md): new tables `channel_connections`, `channel_identities`, `conversations`, `messages`, `ad_touches`, `opportunities`, `tags`, `contact_tags`, `tag_history`, `tag_history_monthly`, `engagement_settings`, `app_config`, `wa_raw_events`, with their checks verbatim (e.g. `messages.state in ('queued','sent','delivered','read','failed','manual_pending','manual_sent')`, `messages.body` length ≤ 4096, `conversations.last_message_preview` ≤ 120, `contacts.temperature in ('hot','warm','cold','not_interested','unreachable','not_yet')`, `channel_identities.wa_state in ('unknown','confirmed','none')`, `tags.kind in ('normal','system','temporary','stage','computed')`); unique `(org_id, provider_id)` on messages, `(org_id, channel, address)` on identities, primary key `(org_id, contact_id, tag_id)` and index `(org_id, tag_id, contact_id)` on `contact_tags`; partial index `(org_id, waiting_since) where waiting_since is not null`. Changed tables: `contacts.lifecycle` check gains `'lead'` (read the live check in both forms); new contact columns `first_touch_id`, `temperature`, `temperature_at`, `do_not_message`, `name_norm`; `members.is_system`; `platform_admins.passcode_hash, failed_tries, locked_until, display_name`. Copy `patient_flags` into `tags` and `contact_flags` into `contact_tags` keeping ids (the built-in "check phone" flag becomes a system tag). Server-only columns of `channel_connections` (`clinic_key`, `*_secret_id`) stay out of a view `channel_connections_public` that devices sync. Apply to dev with the Supabase MCP.
- [X] T006 Write migration M2 `supabase/migrations/20261215100100_growth_rules.sql`: permissions `inbox.view`, `inbox.reply`, `tags.manage` in `permission_catalogue()` and `role_templates()` (owner all; receptionist the first two) with a backfill of `roles`; the functions of [contracts/server-contract.md](contracts/server-contract.md): `wa_ingest`, `engagement_of`, `temperature_of`, `set_temperature`, `answer_pending_phone`, `attach_conversation`, `link_lead`, `tag_contact`, `untag_contact`, `save_tag`, `archive_tag`, `people_by_tags`, `messages_before`, `record_manual_message`, `set_do_not_message`; the `merge_row` patch for the new tables (devices write only what the contract allows); the `merge_contacts` patch so a merge moves identities, conversations, touches, opportunities and active tags to the survivor; a `normalise_name(text)` SQL function identical to the Dart one in T015 and a backfill of `contacts.name_norm`. Apply to dev. — Applied to dev 2026-11-23. Done differently: tag catalogue edits go through `merge_row` (no `save_tag`/`archive_tag`); names reuse the existing `search_normalize` (no `name_norm`). Also added: `wa_outbound`/`wa_outbound_result` (for wa-send), `mark_manual_message`, `set_wa_state`, lead→patient trigger on appointments and queue tickets, `tags_guard`. Receiving path checked end to end in a rolled-back test.
- [X] T006b Migration M2b `supabase/migrations/20261215100150_growth_rules_b.sql`: `people_by_tags(p_any uuid[], p_all uuid[], p_none uuid[], p_limit int)` and the `merge_contacts` patch so a merge moves identities, conversations, touches, opportunities and active tags to the survivor (same moves as `link_lead`). Apply to dev.
- [X] T007 Write migration M3 `supabase/migrations/20261215100200_growth_jobs.sql`: `growth_nightly()` (batches of 5,000: clear `is_recent` after 30 days, delete `wa_raw_events` after 7 days, end temporary tags and passed stage tags with history rows, summarise `tag_history` older than 12 months into `tag_history_monthly`, recount the 90-day counters, recompute time-dependent temperatures) scheduled with `pg_cron` at 01:15 UTC; `growth_tick()` every minute (token expiry within 14 days → `broken_reason = 'token_expiring'` warning). Prune `cron.job_run_details` older than 7 days in the nightly job. Apply to dev. — Applied to dev 2026-11-23; cron jobs `growth-nightly` (01:15 UTC) and `growth-tick` (every minute). Checked in a rolled-back test: expired tag ended with history, old conversation left "last 30 days", token within 14 days flagged.
- [X] T008 [P] Update `powersync/sync-config.yaml`: a new `inbox` stream joined to the member's role on `inbox.view` (pattern of the existing `audit` stream) with `conversations` and `messages` filtered `WHERE is_recent`, `channel_identities`, `ad_touches`; add `tags`, `contact_tags`, `opportunities`, `engagement_settings`, `channel_connections_public`, clinic `app_config` rows to the `clinic` stream; global `app_config` rows to `platform`; remove `patient_flags` and `contact_flags`. List columns explicitly. Validate with the PowerSync dashboard and deploy (owner step if needed). — Done 2026-11-23 in the repo. `channel_connections` is synced directly (its secrets live in `channel_secrets`, so no view is needed). `patient_flags`/`contact_flags` stay synced until the UI switches in T037. **Owner step left:** paste the file into the PowerSync dashboard → Validate → Deploy.
- [X] T009 [P] Local schema and connector: `lib/core/db/cols/growth_cols.dart` (column constants), `lib/core/db/tables.dart` (names, `withMetadata` for device-written tables), `lib/core/db/schema.dart` (tables and local indexes: `contact_tags (tag_id, contact_id)` and `(contact_id)`, `messages (conversation_id, created_at)`, `conversations (last_message_at)`, a local-only `inbox_alert_marks`), and routes in `lib/core/sync/data/synapse_connector.dart` `_send`: `messages` (manual only), `conversations` (`unread_count` only), `contact_tags`/`tags`/`opportunities`/`engagement_settings` to their functions through the remote; everything else of this spec refused. — Done 2026-11-23. Tag removal goes through `untag_contact_row(id)` (new, applied to dev) because an uploaded delete carries only the id. Manual messages carry a local-only `contact_id` column. Sync and db tests pass.
- [X] T010 [P] Permissions in Dart: `inbox.view`, `inbox.reply`, `tags.manage` in `lib/core/auth/domain/entities/permission.dart` (writes set), `permission_catalogue.dart` (a new group "Messages"), `lib/core/strings/permission_strings.dart`, and `supabase/tests/fixtures/permission_keys.txt`. — Done 2026-11-23 (group key `messages`; strings added with tool/add_strings.py; role and permission tests pass).
- [X] T011 [P] Remote switches and lowest version: `lib/core/config/app_config.dart` (entity, the clinic row wins over the global one), a watcher on the synced `app_config` plus a direct read at sign-in, `package_info_plus` comparison; a `FeatureGate` widget that replaces a paused feature with `AppEmptyState` ("This part is paused for maintenance" + the message), and a blocking update screen online / `AppBanner` offline in `lib/features/shell/presentation/`. — Done 2026-11-23 in `lib/core/config/` (`AppConfig`, `AppConfigWatcher`, `FeatureGate`, `UpdateGate`). Uses `AppEnv.appVersion` (no new package). The gates are placed in the shell with the inbox screens (T021); the sign-in direct read is left out because the synced row arrives with the first sync.
- [X] T012 Shared components in `lib/core/widgets/`, each registered in the gallery (`lib/features/dev_gallery/presentation/sections/`) with golden pictures in light/dark × Arabic/English in `test/goldens/growth_components_test.dart`: `AppConversationTile`, `AppMessageBubble` + `AppMessageState`, `AppWindowChip`, `AppTemperatureChip` (word + icon + tone; never colour alone), `AppTagChip` + `AppTagPicker`, `AppThreePane` (360 · flexible · 360, folding at 1280 and 900). Follow the approved mock-up of T003 exactly. Add missing tokens to the design system first. Done: seven `App*` files in `lib/core/widgets/`, gallery section `growth_component_sections.dart`, 36 goldens (`images/growth_*`), behaviour tests in `test/core/widgets/inbox_components_test.dart`; new size tokens in `AppSizes` (inbox pane 340, three panes from 1600, bubble 560, row 72/80) and Inbox icons in `AppIcons`; no colour token was missing. Pane widths follow the mock-up and the /inbox section (340, not 360); panes fold at 1600 and 900 (1280 only collapses the rail).
- [X] T013 [P] Strings: `lib/core/strings/inbox_strings.dart` and `lib/core/strings/tag_strings.dart` with every word of the UI contract (about 220 rows) in English, Egyptian, Egyptian male, Gulf and Modern Standard Arabic; glossary rows for lead, conversation, temperature, tag, journey, reply window, free window. — Done 2026-11-23: 374 rows (InboxStrings 282, TagStrings 92), five languages, glossary rows `inbox.terms.*`; four non-addressing words added to NOT_FEMALE in tool/make_male_arabic.py. Sign-in "Synapse team" link left to its own task.
- [X] T014 pgTAP `supabase/tests/016_growth.test.sql`, the five groups of the server contract: (1) the same notice twice gives one message and an older status changes nothing; (2) a notice for clinic B's number at clinic A's address is dropped, and a member of A reads nothing of B in any new table; (3) unknown number → lead with opportunity and first touch, one patient's number → attached, shared number → `needs_person`, `link_lead` moves conversation and first touch; (4) engagement and temperature, one case per row of the data model's table plus read receipts off; (5) a temporary tag ends with history, the 101st tag is refused, a removed tag leaves `contact_tags` and stays in `tag_history`. Run against dev. — Done 2026-11-23: 30 checks, run against dev with tool/pgtap_wrap.py (28 passed on the first run; the two reply-timing checks were a test mistake, fixed and re-run green).
- [X] T015 [P] Pure Dart rules with their tests: `lib/features/inbox/domain/rules/name_match.dart` (`normalise` identical to SQL `normalise_name`: alef forms → ا, ة → ه, ى → ي, no tashkeel or tatweel, one space; token overlap then Jaro-Winkler ≥ 0.88; at most three), `lib/features/inbox/domain/rules/window_rules.dart` (reply window from `window_ends_at`, free window from `free_ends_at`, tones: open, under one hour, closed, free); tests `test/features/inbox/name_match_test.dart` and `test/features/inbox/window_rules_test.dart`. — Done 2026-11-23; `normalise` reuses `SearchNormalizer.normalize` (no separate SQL `normalise_name`, see T006 note).

**Checkpoint**: tables, functions, jobs, sync and components are live on dev; the pgTAP file passes.

---

## Phase 3: User Story 7 - The Synapse team works inside any clinic (Priority: P1)

**Goal**: Sherif enters the test clinic, connects its WhatsApp, and Karim can pause a feature for everyone.

**Independent test**: quickstart Q1–Q3 and Q17.

- [X] T016 [US7] `supabase/functions/platform-admin/index.ts`: actions `set_system_admin`, `set_passcode` (bcrypt hash; platform owner only), `list_clinics` and `enter_clinic` (e-mail + passcode, no session; five wrong tries lock 15 minutes; ensure the hidden member `is_system = true` with a role "Synapse team" holding every permission; return a session for that member through the Auth admin API and the clinic's name), `connect_whatsapp` (store token, app secret and a new verify token in Vault; create the connection with a random `clinic_key`; return the receiving address `…/functions/v1/wa-webhook/<clinic_key>` and the verify token), `disconnect_whatsapp`, `set_app_config`. Log every action to `platform_audit`. Deploy. — Done 2026-11-23. Split in two functions: `team-enter` (app, no session; list_clinics, enter_clinic) and `platform-admin` (console; list_team, set_system_admin, set_passcode, connect_whatsapp, disconnect_whatsapp, whatsapp_status, get/set_app_config). SQL in M4 `20261215100300_growth_platform.sql` + `…100310_growth_admin_lookup.sql`. Both deployed; Vault cycle checked in a rolled-back test.
- [X] T017 [US7] Admin console `admin/index.html`: a "Synapse team" section (list, add, remove, set passcode), a per-clinic "WhatsApp" card (connect form with the four Meta values, the returned address and verify token with copy buttons, state, test send, disconnect), and a "Switches" card (features on/off for all or one clinic, lowest version, message in both languages). — Done 2026-11-23. "Test send" waits for `wa-send` (T022).
- [X] T018 [US7] App sign-in entry: a quiet "Synapse team" link on the lock screen in `lib/features/sign_in/presentation/` (e-mail, passcode, then the clinic list) calling `enter_clinic`; the session is kept in memory only and never written by `session_datasource.dart` `recordSignIn` to `member_sessions` (skip when the member `is_system`). Hide `is_system` members from staff lists, doctor and task pickers and the quick sign-in list (`lib/features/settings/...staff`, `lib/features/tasks/...`). Stamps show "Synapse team" for them in history and timelines. — Done 2026-11-23. Session kept in memory via `MemberSessionPool.adoptInMemory`; on a registered PC only its own clinic can be entered. Left: receipt "served by" in `local_billing_datasource.dart` still shows the admin name; queued changes of the team member left after a restart park as "session missing".
- [X] T019 [US7] Settings › Messages screen `lib/features/settings/presentation/messages_settings_screen.dart`: connection card (state chip, number, quality, daily limit, free service messages this month, token expiry; **Send a test** and **Refresh** for the Synapse team through `wa-send` actions `test` and `refresh_health`), reply limit and manual daily limit fields (`settings.clinic`), my own notices switch. Route in `lib/core/router/app_routes.dart` and the settings list. — Done 2026-11-23. Send a test / Refresh show "not available yet" until `wa-send` actions exist (T022); the notices switch is stored in `device_settings` `inbox.notices.<memberId>` for the notifier (T029).
- [X] T020 [P] [US7] The team's guide `docs/whatsapp-setup.md`: the clinic registers its Meta business with its own papers; a new number; create the app (Business type) and put it in Live mode with a privacy policy URL; add WhatsApp; a system user with the three permissions and a long-lived token; read `phone_number_id` and business id; connect from the admin console; paste the address and verify token in the app's Webhooks and subscribe `messages`; add a payment method (service messages beyond 1,000 a month need it); test. With screenshots placeholders, in Arabic and English. Note what changes when we register a company (one-click connect, coexistence). — Done 2026-11-23 (Arabic and English, 19 screenshot placeholders).

**Checkpoint**: Q1–Q3 and Q17 pass.

---

## Phase 4: User Story 1 - Reception answers WhatsApp from the app (Priority: P1)

**Goal**: messages arrive at any hour and reception answers from the Inbox.

**Independent test**: quickstart Q4–Q6 and Q16.

- [X] T021 [US1] `supabase/functions/wa-webhook/index.ts`: GET verify per `clinic_key`; POST reads raw bytes (refuse over 3 MB), finds the connection, verifies `X-Hub-Signature-256` with `crypto.subtle.verify` over the raw bytes, calls `wa_ingest`, answers 200 whatever it returns; five signature failures in a row mark the connection `broken: signature_failed`. Unknown key → 404. No other work. Deploy with `--no-verify-jwt`. — Done 2026-11-23, deployed. Checked live with a temporary connection: verify answers the challenge (wrong token 403), a signed notice is stored as a lead and turns the connection "connected", a bad signature 401, an unknown key 404; test rows and keys removed after.
- [X] T022 [US1] `supabase/functions/wa-send/index.ts`: actions `reply` (checks `inbox.reply` and the clinic; inserts the `queued` row with the device's `client_id` so a retry is the same row; calls `POST /v27.0/<phone_number_id>/messages` with `preview_url: false`; sets `sent` with `provider_id` or `failed` with `failure_code`; 131047 → `window_closed`), `resend`, `media_url` (checks `inbox.view`; `GET /<media_id>` then streams the file; nothing stored; expired → `gone`), `test`, `refresh_health` (quality, status, name status, messaging limit, token expiry). Errors as codes only. Deploy. — Done 2026-11-23, deployed (Graph API v26.0, overridable by the `GRAPH_VERSION` secret). `test` sends Meta's `hello_world` template; `resend` sends the failed text as a new message with the device's new client id.
- [X] T023 [US1] Inbox data layer: entities `lib/features/inbox/domain/entities/` (conversation, message, identity, ad_touch), `inbox_repo.dart` and use cases (watch conversations by tab and filter with keyset pages of 50, watch a thread, send, resend, load earlier pages, open media, mark read), `lib/features/inbox/data/local_inbox_datasource.dart` (live queries on the local tables), `inbox_remote.dart` (`wa-send` calls; `messages_before`), `inbox_repo_impl.dart` (offline → `NeedsInternetFailure`). — Done 2026-11-23. Keyset paging; sending checks the connection first (offline → NeedsInternetFailure, nothing written).
- [X] T024 [US1] Inbox screen `lib/features/inbox/presentation/inbox_screen.dart` on `AppThreePane` with `widgets/` (`conversation_list.dart` with tabs Waiting/All/Mine, search and the filter sheet; `thread_view.dart` with header, window strip, bubbles, day separators, "New messages ↓", load earlier; `composer.dart` with Enter/Shift+Enter, 4,096 counter, per-conversation draft, offline state; `person_pane.dart` for unknown and known people), cubits in `presentation/manager/`. All five states. Keyboard per the contract (Ctrl+I, arrows, Ctrl+↑/↓, F3, Ctrl+T, Esc). Fold to two and one pane by window class. — Done 2026-11-23. Deviations: media tile shows kind + file type (size not stored); "Do not message" confirms without a reason (the RPC has none); temporary tags use their default days; no fade-in for new messages. Polish: "Load earlier" sits half under the header at the top of the scroll.
- [X] T025 [US1] Rail and routes: an "Inbox" destination after Queue for `inbox.view` with a badge of conversations waiting (`lib/features/shell/presentation/widgets/app_rail.dart`, `app_scaffold_shell.dart`), routes `/inbox` and `/inbox/:conversationId` in `lib/core/router/`, wrapped in the `FeatureGate` of T011 under the switch `inbox`. — Done 2026-11-23 (FeatureGate on the route; UpdateGate around the shell content).
- [X] T026 [US1] Notices: `lib/features/inbox/presentation/inbox_alerts_bridge.dart` raises a bell alert and a Windows notice for each new inbound message of a conversation the member may see, once per message (local `inbox_alert_marks`), collapsing several into "N new messages"; respects the member's notices switch. In `lib/core/alerts/` handle the toast click (`onDidReceiveNotificationResponse`) to open the alert's route. Keep producing alerts in this one bridge so a phone push can be added beside it. — Done 2026-11-23 (only messages of the last 15 minutes raise a notice, so a first sync does not flood the bell). Left: a toast clicked while the app is closed does not open the conversation yet.
- [X] T027 [US1] Media tiles in the thread: kind, size, **Open** → `media_url` streamed into a viewer (image) or the system player (audio, video, document) from a temporary file deleted on close; "No longer available" after 7 days or on `gone`. — Done 2026-11-23 (download through dart:io because the functions client cannot return binary bodies).
- [X] T028 [US1] Profile section "Messages" (last three messages, **Open conversation**) in `lib/features/patients/presentation/` and the connection-broken `AppBanner` on the Inbox for members and the Synapse team. — Done 2026-11-23.
- [ ] T029 [US1] Live check of SC-001 and SC-002 (trial T2 of the quickstart): time from a phone message to the running app, and from Send to the phone; record in `research.md` §J; if over target, add a direct fetch of the open conversation while the Inbox is in front.
- [X] T030 [US1] Offline test `test/features/inbox/inbox_offline_test.dart`: with no connection the Inbox lists synced conversations and a thread, and Send returns `NeedsInternetFailure` with the composer's message. — Done 2026-11-23.

**Checkpoint**: Q4–Q6 and Q16 pass. **MVP**: with Phase 3 this is already useful to a clinic.

---

## Phase 5: User Story 2 - Leads become patients (Priority: P1)

**Goal**: every writer is a lead with their ad; a lead joins the patient it becomes.

**Independent test**: quickstart Q7–Q10.

- [X] T031 [US2] Blocking questions in the thread (`lib/features/inbox/presentation/widgets/blocking_questions.dart`): "Is this their number?" (Yes/No → `answer_pending_phone`) and "Who is writing?" for shared numbers (people as buttons + Someone new → `attach_conversation`), as an `AppBanner` that cannot be closed and blocks the composer until answered. — Started with T024: both questions are built as banners that cannot be closed; "Who is writing?" hides the composer until answered. Review here. Done 2026-11-24: both questions block the composer; offline the answers are disabled with a plain line.
- [X] T032 [US2] Register-patient link in `lib/features/patients/presentation/register_patient_sheet.dart` and the existing phone-matches panel: same phone as a lead → info banner and `link_lead` on save; no phone match → "Is this the same person?" with up to three candidates from `name_match.dart` over leads who wrote in the last 30 days → **Yes, link** / **No**. Works offline (the link is a synced call queued like other writes). — Done 2026-11-24. Offline link: an upload-only local table `lead_links` sent as `link_lead` (not `contact_merges`: wrong survivor, needs patients.merge, refuses open tickets). Left: a link discarded from Needs attention keeps its local row.
- [X] T033 [US2] Lead lifecycle and first touch: `lead → active` on booking or arrival (hook into the existing booking and arrival writers so the device sets lifecycle; the server's `set_temperature` follows), "Came from" section on the profile (first ad's headline and date, or Direct message / Walk-in), and the lead state in the patients list (a "Leads" saved view). — Done 2026-11-24 (`lib/core/db/lead_growth.dart` mirrors the server trigger locally; "Leads" view shows only when the PC has leads; "Came from" falls back to "From an ad"/"Direct message"/"Walk-in" for members without inbox.view).
- [X] T034 [US2] Journeys: `opportunities` entity, repo and use cases in `lib/features/patients/` (open, change stage, mark lost with a reason), the profile section "Journeys" with **+ New** (subject from the clinic's departments or services, or free text), and the person pane's journeys list. One journey opens automatically with a new lead. — Done 2026-11-24 (profile "Journeys" and the inbox person pane).

**Checkpoint**: Q7–Q10 pass.

---

## Phase 6: User Story 3 - Tags (Priority: P2)

**Goal**: Sherif builds the catalogue; the app tags people from normal work; filters are fast.

**Independent test**: quickstart Q12–Q13.

- [X] T035 [US3] Tags domain and data: `lib/features/tags/domain/` (`tag.dart`, `computed_tags.dart` with the shipped rule keys of the data model and their local SQL conditions, `tag_filter.dart` has-all/any/none with search, `tags_repo.dart`, use cases), `lib/features/tags/data/` (local datasource with chained `EXISTS`/`NOT EXISTS` queries and keyset pages, repo impl calling `tag_contact`/`untag_contact`/`save_tag`/`archive_tag`). Order: clinic and Synapse tags before system tags. — Done 2026-11-24 (`lib/features/tags/`; 18 computed rule keys evaluated locally; tag edits through merge_row, no save_tag/archive_tag RPCs).
- [X] T036 [US3] Settings › Tags `lib/features/tags/presentation/tags_settings_screen.dart`: `AppTable` (colour, names, specialty, kind chip, people count, archived), add/edit side sheet (English name, optional Arabic name, descriptions, eight colours, specialty from departments, sub-specialty, kind: Normal / Temporary with days / While a lead), read-only system and computed tags with "What adds it", archive with confirmation naming the tag. `tags.manage` only. — Done 2026-11-24 (`/settings/tags`, `tags.manage`).
- [X] T037 [US3] Replace the old flags in the UI: profile chips, the patient filter and the flag picker read `tags`/`contact_tags` (`lib/features/patients/...` files that use `patient_flags`/`contact_flags`), using `AppTagChip` and `AppTagPicker` (Ctrl+T); remove the old flag repositories once nothing reads them. — Done 2026-11-24. Flag UI removed; flag tables stay synced and mirrored into tags by triggers (`20261215100600_growth_flags_to_tags.sql`) until every PC runs this version.
- [X] T038 [US3] Patients list filter: has all / has any / has none of tags (computed included) and name search, with "Hottest first" sort; measure 50,000 people × 3 tags under 1 s on the device with the gallery's sample-data tool and record it in `research.md` §J. — Done 2026-11-24. 50,000 people × 3 tags: worst case 372 ms (research §J.5). Kept the list's existing paging (live query with a growing limit) instead of keyset pages.

**Checkpoint**: Q12–Q13 pass.

---

## Phase 7: User Story 4 - Temperature (Priority: P2)

**Goal**: hot, warm and cold everywhere, from message behaviour alone.

**Independent test**: quickstart Q14.

- [X] T039 [US4] Temperature in the UI: `AppTemperatureChip` with its one-line reason beside every person in the Inbox list and header, the person pane, the profile header, the patients list column and filter, and reception's lists; "Hottest first" ordering in reception's lists. — Done 2026-11-24 (the temperature filter is the tags filter; patients list column appears once someone has a temperature).
- [X] T040 [US4] WhatsApp state and do-not-message on the profile: state chip beside the phone with the menu (Confirmed, Has no WhatsApp, Not sure) writing `wa_state` by hand; the "Do not message" switch with a reason dialog calling `set_do_not_message`; the description text of the contract. — Done 2026-11-24 (reason stored via `set_do_not_message(p_contact, p_value, p_reason)`, migration `…100710`).
- [X] T041 [US4] Ready lists as saved views in the patients screen: Hot today, Reads but does not answer, Cannot be reached (computed tags), with counts. — Done 2026-11-24 (built-in views with counts, shown only when they hold someone).
- [X] T042 [US4] Settings › Temperature `lib/features/tags/presentation/temperature_settings_screen.dart`: the five thresholds of `engagement_settings` with descriptions, a live count per temperature for the current numbers, **Back to defaults**; writes through `merge_row`; the server recomputes on save. — Done 2026-11-24 (`/settings/temperature`; recompute on save by trigger, migration `…100700`).

**Checkpoint**: Q14 passes.

---

## Phase 8: User Story 5 - The system tells reception what to do (Priority: P2)

**Goal**: the "Do now" list drives reception from the messages.

**Independent test**: quickstart Q11 and the "Update number" line of Q14.

- [X] T043 [US5] Domain: new `DoNowKind`s and `DoNowAction`s in `lib/features/desk/domain/do_now.dart` (reply, hotLead, confirmNumber, windowClosing, updateNumber, sendByHand) and their items computed in `lib/features/desk/domain/duties.dart` from synced conversations, identities and contacts: waiting past `reply_limit_minutes`; hot with no contact in 2 hours; `pending_phone`; free or reply window under 5 hours with no reply; `wa_state = 'none'`; manual messages pending. One item per reason; it disappears when the reason ends. — Done 2026-11-24 (hot lead limited to leads).
- [X] T044 [US5] Data and list: feed the new items in `lib/features/desk/data/local_duties_datasource.dart`, labels in `lib/features/desk/presentation/widgets/do_now_list.dart`, taps in `desk_page.dart` (open the conversation, the profile, or the outcomes dialog), rank just below money and arrivals. — Done 2026-11-24.
- [X] T045 [US5] Outcomes dialog (`AppDialog` with chips: Booked, Reached, No answer, Not interested, Wrong number, plus a note) writing an `events` row (`message_task_outcome`) on the person; Not interested withdraws permission; Wrong number sets `wa_state = 'none'`. — Done 2026-11-24.
- [X] T046 [US5] Bell: extend `lib/features/desk/presentation/manager/duty_alerts_bridge.dart` with titles for reply and hot lead. — Done 2026-11-24.
- [X] T047 [US5] Test `test/features/desk/do_now_messages_test.dart`: each kind appears for its reason, once, and leaves when the reason ends. — Done 2026-11-24.

**Checkpoint**: Q11 passes.

---

## Phase 9: User Story 6 - Sending by hand (Priority: P3)

**Goal**: a prepared message goes out through WhatsApp on the PC.

**Independent test**: quickstart Q15.

- [X] T048 [US6] Manual message flow: **Send by hand** on the profile and in a closed-window thread opens a sheet with the text (prefilled, editable); saving writes a `messages` row `sent_via = 'manual'`, `state = 'manual_pending'` through `record_manual_message` (daily limit, do-not-message) and a "Send by hand" Do-now line; **Open in WhatsApp** launches the scheme chosen in T002 (`whatsapp://send` then `wa.me`) with international digits and UTF-8 percent-encoding; then **Sent** (`manual_sent`) or **Has no WhatsApp** (`wa_state = 'none'`). The thread shows "Sent by hand" with no ticks, and a one-time note that answers reach the Inbox only when the PC's WhatsApp uses the clinic's number. — Done 2026-11-24 (extends the inbox manual flow; profile Send by hand; one-time clinic-number note per PC).

**Checkpoint**: Q15 passes.

---

## Phase 10: Polish

- [X] T049 Supabase advisors (security and performance) on dev; fix every new warning (FK indexes, function search paths). — Done 2026-11-23: two FK indexes added (`app_config.org_id`, `conversations (identity_id, org_id)`); unused-index notes are expected on new tables; security: no server-only function is callable by anon or authenticated, device RPCs check permissions inside. Re-run once at T052.
- [X] T050 Help rule: add the new screens and sheets to `tool/help_rule.dart` daily screens; every field has `help:`. — Done 2026-11-24 (spec 016 screens added to the help rule; every field has help).
- [X] T051 Docs: `docs/SUPABASE.md` (new tables, functions, jobs, the two Edge Functions, Vault use, the manual-backup note that Vault secrets need the root key), `docs/glossary.md`, `docs/growth-engine-plan.md` "As built" notes for stations 1–2, `docs/backlog.md` (archive of messages to R2, phone push, coexistence after registration). — Done 2026-11-24 (SUPABASE.md slice 016 section, glossary, growth plan "as built", backlog).
- [ ] T052 Final gate: `dart format --set-exit-if-changed lib test`, `flutter analyze` with no errors or warnings, `dart run tool/check_ui_rules.dart`, the few tests of this spec, the pgTAP file; then the quickstart walk Q1–Q18 with Sherif on the test clinic and a feedback round recorded in `specs/016-inbox-leads-tags/feedback.md` before spec 017 starts. — Code gate passed 2026-11-24: format clean, analyze 0 errors/warnings, UI rules OK, 1,713 app tests pass, pgTAP 30/30 on dev. Left: the quickstart walk Q1–Q18 with Sherif and `feedback.md`.

---

## Dependencies

- **Phase 1** first: T003's approval gates every screen task (T012, T019, T024 onward). T001 gates T021–T022.
- **Phase 2** blocks all stories. Inside it: T005 → T006 → T007; T008–T013 and T015 in parallel after T005; T014 after T006–T007.
- **US7 (Phase 3)** before US1, because a clinic must be connected to receive.
- **US1** before US2 (leads come from messages) and US5 (tasks come from conversations).
- **US3** and **US4** depend only on Phase 2 and can run beside US2.
- **US6** after US5 (its task line lives in Do now).

## Parallel examples

- Phase 2: T008 (sync config), T009 (local schema), T010 (permissions), T011 (app config), T013 (strings), T015
  (rules) together once T005 is applied.
- US1: T027 (media) beside T026 (notices) once T024 exists.
- US3 and US4 side by side after US1: T035–T038 and T039–T042.

## Implementation strategy

1. **Trials and mock-up** (Phase 1): one to two days, mostly waiting for the owner's test Meta app and approval.
2. **MVP = Phase 2 + US7 + US1:** a clinic connected by the team, messages in the Inbox, replies from the app.
   Sherif tries it on the test clinic and gives feedback.
3. **Then US2 → US5** (leads, tasks), **US3 and US4** in parallel (tags, temperature), **US6** last.
4. Each phase ends with Sherif trying its quickstart lines; changes go in before the next phase.
