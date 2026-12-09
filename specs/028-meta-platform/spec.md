# Feature Specification: Meta Platform — one-click connect, unified inbox, AI agent, comments, metering

**Feature Branch**: `028-meta-platform` (work on `claude/magical-bohr-1puzrr`)

**Created**: 2026-12-09

**Status**: Decided by the owner's brief (2026-12-09); built in this round

**Input**: BondX is registering as a Meta Tech Provider / Solution Partner. Clinics connect THEIR OWN Meta assets
through OUR Meta app. The owner wants: one-click connect, one inbox for WhatsApp + Messenger + Instagram (+ comments),
an AI agent that answers and books with the clinic's own knowledge, comment replies and moderation, and metering with
quotas that we configure per clinic.

## Sources (what already exists and is built on, never duplicated)

- **Spec 016** (built): `channel_connections`, `channel_secrets` (Vault ids), `channel_identities`, `conversations`,
  `messages`, `ad_touches`, `wa_raw_events`, `wa_ingest`, `wa-webhook` (one address per clinic, per-clinic app secret),
  `wa-send` (reply, resend, media download, health), the three-pane Inbox, tags, lead → patient.
- **`20270301100000_meta_inbox.sql`** (built): Messenger and Instagram messages in the same Inbox (`meta_ingest`,
  `meta_connect_save`, Page token in Vault).
- **Spec 017** (built): rules, flows, templates (`wa-templates`), `ai-rate` (Gemini, key in Vault via `ai_settings`,
  `ai_calls` log, `ai_usage`), the engine secret and `_engine_call` (pg_net + pg_cron).
- **Spec 024** (built): online booking through the booking policies (`_site_booking_cfg`, `_site_day_offer`), the
  `requested` appointment that holds a place, the `web_request` desk task (Confirm / Decline), `_site_hold_settle`.
- **Spec 018 / `meta-ads`** (built, owned by the ads agent): the clinic's ads token. Not changed here.
- **Readiness migrations**: RLS by `my_org_ids()` + `has_permission`, writes through `security definer` functions with
  `search_path = ''`, server-only tables without policies.

## What changes in one paragraph

Until now the Synapse team typed a clinic's token, app secret and number into the admin console, one Meta app per
clinic. With the Tech Provider app there is **one Meta app, one app secret, one webhook address** for every clinic,
and the clinic owner connects with **one button**. Everything else (ingest, inbox, templates, flows) stays as built
and now also receives events from the new single address. On top: team tools in the Inbox, an AI agent with a
knowledge base, comments, and usage metering.

## User stories

### US1 — One-click connect (P1)
*As the clinic owner* I press **Connect Meta** in Settings › Channels. My browser opens a BondX page with Meta's own
window; I pick my business, WhatsApp number, Facebook Page and Instagram account. When I come back to the app the
three channels show **Connected**, with the number, the Page name, the Instagram name, quality rating, messaging
limit, token health and webhook status. No token is ever shown or typed.

Acceptance:
1. With `meta_app` configured, the button opens the system browser (desktop) or a new tab (web) on
   `https://app.bondxtech.com/meta/connect.html#…`; the session is single-use, bound to the clinic and the member,
   and expires after 15 minutes.
2. The code is exchanged on the server only; the long-lived business token and Page tokens are stored only in Vault.
3. After the exchange the server: subscribes our app to the WABA, registers the number (two-step PIN kept in Vault),
   subscribes the Page (messages, postbacks, deliveries, reads, referrals, feed) and records the Instagram account.
4. The Channels screen shows per asset: status, name, quality, limit, token expiry, last webhook time, last error in
   plain words with what to do. **Check now** re-reads health. **Reconnect** repeats the flow and keeps history.
   **Disconnect** (with a reason) unsubscribes, deletes the tokens from Vault and keeps conversations.
5. Not configured yet (`meta_app` empty): the button is replaced by a notice "BondX has not finished the Meta setup";
   nothing breaks. The legacy manual connection of spec 016 keeps working.
6. A Page or number already connected to another clinic is refused (`asset_in_use`).

### US2 — Unified inbox (P1)
*As a receptionist* I see WhatsApp, Messenger and Instagram conversations in one list, filter by channel, **Unread**,
**Mine**, **Unassigned**; I assign a conversation to a colleague, write an internal note the customer never sees,
insert a saved reply by typing `/`, attach a photo or a document, see sent / delivered / read / failed on my
messages, and see whether the AI agent is replying, paused or handed over to me. The patient card on the side links or
creates the patient, shows the next appointment and the balance, and books from the chat (already built).

Acceptance:
1. Channel chips above the list (All, WhatsApp, Messenger, Instagram) and filters Unread / Unassigned / Assigned to me.
2. **Assign** (`inbox.reply`): to me (Ctrl+M) or a member; the list shows the assignee's initials.
3. **Internal note** (Ctrl+Shift+N or the note switch in the composer): stored in `conversation_notes`, shown in the
   thread in a distinct colour, never sent.
4. **Saved replies**: `/` opens the picker filtered as I type; Enter inserts; variables `{{name}}`, `{{clinic}}`,
   `{{branch_phone}}`, `{{next_appointment}}` are filled from local data, an unknown one is left for me to fix.
   Managed in Settings › Saved replies (`settings.clinic`); they sync to the PC.
5. **Attach** (image, PDF, audio, video up to 8 MB): uploaded through the server to Meta and sent in the open window.
6. Opening a conversation marks the customer's messages as read on WhatsApp/Messenger (blue ticks), best effort.
7. Search also finds a word inside the synced messages (30 days), not only the last message.
8. When the WhatsApp window is closed the composer offers **Send a template** (already built).
9. An AI message carries an **AI** mark; the header shows **AI replying / AI paused until 14:05 / Waiting for you**
   with **Take over** and **Give back to AI**.

### US3 — AI agent (P1)
*As the owner* I switch on the agent, give it a name and a tone, choose when it answers, what it may tell, and whether
its bookings are confirmed at once or wait for reception. I add what it should know (notes, FAQ, documents). I try it
in a test chat before any customer talks to it.

Acceptance:
1. Settings › AI agent shows one row per setting with its current value (the owner's reference layout): name, time
   zone, reply hours (24/7, a schedule, only outside working hours), follow-up (on/off, delay, maximum), AI pause
   duration, auto-pause when a human replies, auto-hide comments (with categories); plus per-channel switches,
   booking mode, what the AI may disclose, hand-over rules, tone and dialect, extra instructions.
2. The agent answers only from: the clinic's structured facts (branches, phones, working hours, doctors, schedules,
   services, prices only if allowed, booking rules), the knowledge base (retrieved per message), and the conversation.
   Unknown → it says so and hands over; it never invents a price, a doctor or a time.
3. It registers the lead (name, phone), offers free times from the real booking rules, and books. Booking mode
   `needs_confirmation` creates a `requested` appointment + a desk task; `auto_confirm` books when the clinic's online
   policy allows instant booking, otherwise it still creates a request. `off`: it takes the wish and hands over.
4. Hand-over: when a member replies in a conversation the AI pauses there for the pause duration (if auto-pause is on)
   and resumes by itself; **Take over** pauses until **Give back**. A complaint, an angry customer, a request for a
   human, or N unanswered questions hand over with a desk task. An emergency hands over **urgently** and answers with
   the clinic's phone, without waiting for the model.
5. Guardrails: no diagnosis, no medication advice, no prices when disabled, no promises of results, no data of other
   patients, never claims to be a human when asked. Language follows the customer (Egyptian / Gulf Arabic, English).
6. Follow-up: if the customer went silent after an AI reply, one short follow-up after the delay, at most N, only
   inside the open window (outside it only an approved template the owner picked, WhatsApp).
7. **Try the agent** (جرّب الإيجنت): a chat in the settings screen that runs the same pipeline, sends nothing to
   Meta, books nothing (bookings are simulated), and never counts against the clinic's quota.
8. Knowledge base: notes and FAQ typed in the app; files (PDF, DOCX, TXT, MD, CSV up to 5 MB) uploaded through the
   server, stored in R2, chunked and embedded (pgvector). Each item shows Ready / Processing / Failed.

### US4 — Comments (P2)
*As the social media person* I see new Facebook and Instagram comments in the Inbox's **Comments** tab, reply
publicly, send a private reply that opens a DM conversation, hide or delete. The AI can do the same by my rules.

Acceptance:
1. Every comment is stored once (`org_id, comment_id` unique); our own comments are ignored.
2. Manual: public reply, private reply (once per comment, within Meta's 7 days), hide/unhide, delete.
3. Rules (Settings › Comments): scope all posts / one post / one ad; when price question / booking question / contains
   words / anything → reply publicly, reply + DM, DM only, hide, delete, or leave in the queue.
4. AI: classifies (question, price, booking, praise, complaint, spam, abuse, other), applies the first matching rule,
   else the defaults; auto-hide for the chosen categories; complaints always go to the queue.
5. **Never twice**: a reply is claimed in the database before it is sent; a second actor (AI or human) is refused.
6. A private reply creates/links the conversation so the lead continues in the Inbox.

### US5 — Metering and quotas (P1)
*As BondX* I see per clinic the AI messages, AI comments, tokens and cost of the period and set the quota.
*As the owner* I see what I used and what is left.

Acceptance:
1. Every model call writes one `ai_agent_runs` row: clinic, channel, conversation/comment, kind, model, input,
   output, cached and thinking tokens, cost (from the price table in settings), outcome, latency.
2. A period row per clinic and month accumulates billable AI messages and AI comments, tokens and cost.
3. Quota per clinic (`ai_agent_quotas`), defaults in platform settings: N messages + N comments per month, warning at
   80 %, hard stop. Warning → one notice to the owner. Stop → the AI stops, the conversation is handed to a human
   with a desk task and a banner; nothing is sent to the customer by the AI.
4. Clinic: Settings › AI agent › Usage. Admin console: Meta app section (settings, webhook address) and per-clinic
   AI usage, cost and quota editing.
5. Amounts and prices are settings, not code.

### US6 — Reliability and safety (P1)
1. Webhook: `X-Hub-Signature-256` checked with the app secret on the raw bytes; a bad signature is refused and counted.
2. Idempotent ingest (provider ids unique), duplicates answered 200.
3. Events that cannot be routed or stored are kept (`wa_raw_events`) with attempts and retried with backoff; after 5
   tries they are dead and the clinic and the console see an error row.
4. Sends: transient failures (network, 429, 5xx) retry with backoff inside the AI job queue; permanent ones surface in
   plain words (token expired, number not on WhatsApp, window closed, rate limited, permission missing).
5. Opt-out: "stop" (already built) and `do_not_message` stop the AI too; the AI never starts a conversation.
6. 24-hour window and template categories are respected by every send path.
7. Tests never call Meta: the Graph API is mocked.
8. Tenant isolation: RLS on every new table; server-only tables have no policy; every function checks the member.
9. Meta's deauthorize and data-deletion callbacks are answered.

## Out of scope (recorded)

- WhatsApp calling, catalogues, payments, Flows (Meta's form product).
- Voice-note understanding (the agent answers "I can read text only" and hands over).
- Automatic plan/price decisions: the mechanism exists, amounts are not set.
- Coexistence (WhatsApp Business app + API on one number): the embedded signup config may enable it; nothing in our
  code blocks it, it is not tested here.

## Permissions

No new permission keys. `inbox.view` reads the inbox, comments and usage; `inbox.reply` replies, assigns, writes
notes, moderates comments; `settings.clinic` connects channels, edits the agent, the knowledge base, saved replies and
comment rules. The Synapse team (platform admins) edit the Meta app settings and quotas.

## Meta review requirements (summary; the checklist is `docs/meta-tech-provider-setup.md`)

Permissions requested: `whatsapp_business_management`, `whatsapp_business_messaging`, `business_management`,
`pages_show_list`, `pages_manage_metadata`, `pages_messaging`, `pages_read_engagement`, `pages_manage_engagement`,
`pages_read_user_content`, `instagram_basic`, `instagram_manage_messages`, `instagram_manage_comments`, `ads_read`,
`ads_management` (ads agent), `human_agent` feature. Each has a screen in the app that shows its use (connect,
inbox reply, comment reply/hide/delete, private reply, health). The AI agent discloses that it is an automated
assistant in its first message, and a human hand-over exists (Meta's automation policy).
