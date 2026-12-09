# Implementation Plan: 028 Meta Platform

Sequence: connect → inbox gaps → AI agent + settings + knowledge base → comments → metering → review.
Migrations use the prefix `2027053…`. New Edge Functions: `meta-connect`, `meta-webhook`, `meta-send`, `ai-agent`.
`wa-webhook`, `wa-send`, `wa-templates`, `flow-send`, `ai-rate` keep working unchanged (legacy per-clinic connect).

## 1. Configuration (owner-provided, works the moment it is set)

| Where | Key | Notes |
|---|---|---|
| `platform_settings.meta_app` | `app_id`, `es_config_id`, `fb_config_id`, `graph_version`, `connect_url` | not secret; `fb_config_id` optional (one config may cover all assets) |
| Vault `meta_app_secret` | the app secret | set from the admin console (`platform_meta_set_secret`) or Edge secret `META_APP_SECRET` |
| Vault `meta_verify_token` | webhook verify token | generated on first read, shown in the console |
| `platform_settings.ai_agent` | models (`reply`, `smart`, `embed`), prices per 1M tokens, default quota, limits | editable in the console |
| Edge secrets `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET` | knowledge-base files | unset → the text is still indexed, the original file is not kept |

Edge secrets `META_APP_ID`, `META_APP_SECRET`, `META_VERIFY_TOKEN` are read first when present; else the database values.

## 2. Data model

All new tables: `org_id`, RLS on, select by `my_org_ids()` + permission, no write policy (writes through functions).

### Changed
- `channel_connections` + `provider` (`manual`|`embedded`), `waba_id`, `asset_name`, `verified_name`, `scopes text[]`,
  `webhook_subscribed_at`, `webhook_last_at`, `registered_at`, `last_error`, `last_error_at`, `connected_by`.
  `broken_reason` also allows `permission_missing`, `webhook_unsubscribed`, `account_restricted`, `disconnected_by_meta`.
- `conversations` + `assignee_member_id`, `assigned_at`, `ai_state` (`auto`|`paused`|`handover`), `ai_paused_until`,
  `ai_handover_reason`, `ai_followups`, `ai_last_reply_at`, `channel` (copy for filters).
- `messages` + `by_ai boolean`.
- `wa_raw_events` + `attempts`, `next_try_at`, `source`.
- `appointments.source` also allows `messenger`, `instagram`.

### New (synced unless noted)
| Table | Purpose |
|---|---|
| `meta_connect_sessions` (server) | one connect attempt: org, member, secret hash, status, result, expiry |
| `channel_errors` | visible problems per clinic: kind, code, count, first/last, resolved |
| `conversation_notes` | internal notes |
| `quick_replies` | saved answers with variables |
| `ai_agent_settings` | one row per clinic: everything on the agent settings screen |
| `ai_kb_documents` | knowledge items (note, faq, file): title, status, sizes; text in `body` for notes |
| `ai_kb_chunks` (server) | chunk text + `vector(768)` + HNSW index |
| `ai_agent_jobs` (server) | queue: reply, comment, followup, kb; attempts, backoff, dead |
| `ai_agent_runs` (server; read through RPC) | one row per model call: tokens, cost, outcome |
| `ai_agent_usage` | per clinic per month: messages, comments, tokens, cost, warned/stopped marks |
| `ai_agent_quotas` | per clinic quota set by BondX |
| `social_comments` | Facebook/Instagram comments with reply state |
| `comment_rules` | per post / ad / all rules |

## 3. Flows

### Connect
1. App → `meta-connect {action:"start", org_id}` (`settings.clinic`) → `{url, session_id}`; opens the browser.
2. Page `web/meta/connect.html` → `{action:"session"}` with the session secret → app id + config ids; loads the
   Facebook SDK; `FB.login({config_id, response_type:"code", override_default_response_type:true, extras:{setup:{},
   sessionInfoVersion:"3"}})`; listens for the `WA_EMBEDDED_SIGNUP` message (waba id, phone number id).
3. Page → `{action:"exchange", code, waba_id, phone_number_id, kind}` → server: `oauth/access_token` → `debug_token`
   → discover WABA/number, Pages, Instagram → subscribe + register → `meta_platform_save` (Vault) → result.
4. App polls `{action:"status"}`; channel rows arrive by sync.
5. `health` (cron daily + **Check now**), `disconnect`, `reconnect` (= start again).

### Webhook (`meta-webhook`, one address for the app)
GET verify. POST: signature → per entry: route by `phone_number_id` / WABA id / Page id / Instagram id →
`wa_ingest` / `meta_ingest` (existing) / `meta_comment_ingest` (new). Unroutable or failed → `wa_raw_events` with
`next_try_at`; `meta_webhook_retry` (cron) replays. `/deauth` and `/data-deletion` take Meta's `signed_request`.
A database trigger on inbound `messages` and on new `social_comments` queues the AI job and wakes `ai-agent`
(pg_net, engine secret), so the legacy `wa-webhook` path gets the agent too without being changed.

### AI reply (`ai-agent`)
claim job (debounce 4 s) → `ai_agent_context(conversation)` in one SQL call (settings, quota verdict, facts, last 12
messages, state) → guards in code (agent on, channel on, hours, not paused, not opted out, window open, quota) →
emergency words → urgent hand-over without a model call → embed the question (only when the KB has chunks) →
`ai_kb_search` top 4 → Gemini `generateContent` with tools (`list_slots`, `book_appointment`, `save_lead`,
`handover`), at most 4 rounds, reply model first, the smart model only once a booking tool is in play →
send through Meta (text, 24 h window) → `ai_agent_done` (message row `by_ai`, run row, usage, state).
Transient errors: retry 30 s, 2 min, 10 min, then dead + `channel_errors`.

### Comments
ingest → job → up to 8 comments of one clinic in one classify call (JSON schema) → rule → claim (`comment_claim`) →
Graph call (reply / private reply / hide / delete) → `comment_done`.

### Metering
`ai_agent_run_add` computes the cost from `platform_settings.ai_agent.prices[model]` (input, cached input, output per
1M tokens, USD micro) and adds to `ai_agent_usage`. Billable units: one per AI answer sent to a customer (message) or
per AI comment action; classification-only, tests, embeddings and KB extraction are recorded with cost but not billable.

## 4. Cost design
- Reply model default `gemini-3.5-flash-lite`; smart model only for booking rounds; embeddings `gemini-embedding-001`
  at 768 dimensions.
- Stable prompt prefix (rules + clinic facts) first so the provider's implicit prompt cache applies; cached tokens are
  recorded and priced separately.
- Context: last 12 messages, each cut to 600 chars; top 4 KB chunks of ~900 chars.
- Debounce merges rapid customer messages into one call; comments are classified in batches.
- No model call for: agent off, outside hours, paused, quota stop, opt-out, emergency words, unsupported media.

## 5. Failure handling (visible to the clinic)
`channel_errors.code` → plain text in the app: `token_expired`, `permission_missing`, `webhook_unsubscribed`,
`number_not_registered`, `no_whatsapp`, `rate_limited`, `window_closed`, `ai_no_key`, `ai_provider_down`,
`ai_quota_warning`, `ai_quota_stopped`, `kb_failed`, `webhook_dead_letter`, `comment_failed`.

## 6. App (Flutter)
- `lib/features/channels/` — Settings › Channels: connect, health, errors, disconnect.
- `lib/features/ai_agent/` — settings rows, test chat, knowledge base, usage, saved replies, comment rules.
- `lib/features/inbox/` — channel chips, unread/assignee filters, assign, notes, saved replies, attach, AI state.
- `lib/features/comments/` — the Comments tab.
- Local schema + `powersync/sync-config.yaml` (PowerSync deploy pending).

## 7. Admin console
`admin/index.html`: top-level **Meta & AI** section (app settings, secret, webhook address and verify token, AI
models/prices/default quota, usage of all clinics) and per clinic an **AI agent** tab (usage, quota, errors).
Direct RPCs with `admin_assert` (no `platform-admin` change).

## 8. Tests
- pgTAP `supabase/tests/meta_platform.test.sql`: tenant isolation, comment idempotency + reply claim, quota verdicts,
  auto-pause on human reply, cost arithmetic.
- Deno `_shared/meta_platform_test.ts`: signature, routing, emergency words, reply-hours, chunking, cost, Graph mocked.
- Dart: saved-reply variables, reply-hours labels, usage maths.

## 9. Review pass (security, cost, failure modes)
Done after the build; findings and fixes are listed at the end of `docs/meta-tech-provider-setup.md` is NOT the place:
they go into `specs/028-meta-platform/review.md`.
