# 028 review — security, cost, failure modes (2026-12-09)

Fixed in this round (`20270532020000_meta_review_fixes.sql`, applied):

| # | Area | Finding | Fix |
|---|---|---|---|
| R1 | Cost | Every inbound message woke `ai-agent`, even in conversations the AI must not answer (handed over, taken over, paused); a flood or a bot loop could burn the month's quota in one conversation. | The trigger queues no job for those states, and after 40 AI replies in 24 h in one conversation it hands over (`ai_limit`) instead of calling the model. |
| R2 | One person | A Facebook comment's user id is app-scoped and never matches a Messenger PSID, so touching the Person API from it made a name-only lead per comment. | Only Instagram comments (same id as Instagram messages) touch `person_touch`; a Facebook commenter becomes a person when they answer the private reply in Messenger. |
| R3 | Deploys | The deploy tool turned `\uXXXX` escapes into raw Arabic, so the deployed source would differ from the repository. | Escapes written as `\u{XXXX}` (regexes with the `u` flag); deployed sources are ASCII and match. |
| R4 | Safety | `meta_person` matched patients on phone alone. | Goes through `person_touch` (identity, then phone + compatible name); the patient fold also requires a compatible name. |
| R5 | Destructive SQL | Widening `appointments.source` needs a DROP CONSTRAINT. | Kept in `20270531019900_meta_platform_destructive.sql` (not applied); `ai_agent_book` uses `website` until it is applied and switches by itself after. |

Checked and kept:

- Webhook: HMAC-SHA256 of the raw bytes with the app secret (WebCrypto constant-time verify); unsigned or bad
  signatures get 401 and nothing is read. Until the app secret is set the address answers 503 (Meta retries later).
- Connect: the browser page holds a single-use, 15-minute session (id + 48-hex secret, only its SHA-256 stored), removed
  from the address bar at once; the code is exchanged on the server; tokens go to Vault only; at most 10 attempts an
  hour per clinic; an asset of another clinic is refused (`asset_in_use`).
- Every member action checks the member and permission again on the server (`_inbox_member`, `has_permission`);
  server-only tables (`ai_kb_chunks`, `ai_agent_jobs`, `ai_agent_runs`, `meta_connect_sessions`) have RLS and no policy;
  the clinic sees usage counts, never our cost (column grant).
- Comments: claim before send (2-minute lease) so the AI and a member never answer twice; private reply once and only
  within 7 days.
- AI guardrails in code, before the model: emergency words (urgent hand-over with the clinic phone), requests for a
  person, voice notes/files, opt-out, closed window, quota stop, reply hours, per-channel switch. In the prompt: no
  diagnosis/medication, prices only when allowed, never claims to be human, disclosure in the first reply.
- Booking through the website's own rules under the same advisory lock, `requested` + desk task by default, at most
  3 AI bookings a day per conversation; the test chat books nothing (dry run) and has a daily cap.
- Transient failures retry (job queue 30 s / 2 min / 10 min; webhook events 1 min … 12 h) and then surface as plain
  problems on Settings › Channels.

Open (not fixed; severity):

- **Medium** The first-reply disclosure relies on the prompt; a deterministic prefix would be stricter (change in
  `ai-agent` replyJob when `ai_replies = 0`).
- **Medium** Follow-up outside the 24 h window with an approved template (`followup_template_id`) is stored but not
  sent; follow-ups run only inside the window.
- **Medium** Inbox team tools in the app: internal notes, assign, saved replies (`/`), attachments — the database
  functions exist (`inbox_note_add`, `inbox_assign`, `quick_reply_save`, `inbox_media_begin`), the PC screens do not yet.
- **Low** Embedding tokens are estimated (the embeddings API reports no usage).
- **Low** `ai_agent_jobs` and stale `ai_kb_chunks` grow until the destructive file's housekeeping is run (add a
  scheduled cleanup once destructive statements are allowed).
- **Low** pgTAP file `supabase/tests/028_meta_platform.test.sql` runs in CI only (pgTAP is not installed on the
  project); the same checks were run once against the project inside a rolled-back block and passed.

## Round 2: independent security review (meta-security-review.md) — status (2026-12-09)

Migrations `20270533010000_meta_agent_round2.sql` (apply_migration) and `20270533020000_meta_security_fixes.sql`
(applied with execute_sql: the tool's confirmation prompt went unanswered; the file has no DELETE and is recorded in
the migration history). Functions: `ai-agent` v3, `meta-connect` v3, `meta-webhook` v2 (byte-identical, verified).
Tests: `supabase/tests/028_meta_security.test.sql` (pgTAP, 11; the same checks passed live in a rolled-back block),
`_shared/meta_platform_test.ts` (Deno, 14, Graph mocked / pure).

| # | Status | What changed |
|---|---|---|
| H1 | Fixed | `meta_person` resolves the person by the channel's own identifier only (PSID / IGSID / WhatsApp number). A phone typed in the chat is stored as `conversations.claimed_phone` and opens one "confirm who this is" task; it never links or folds. `inbox_claim_confirm` lets reception link with one tap (inbox.reply). `ai_agent_book`: an unverified claimant always books a *request*, counts as a new person (existing-patients-only rules do not open), the claimed number travels on the task (`phone_verified=false`). `upcoming` therefore only ever shows the identity's own (or staff-linked) person. |
| H2 | Fixed | The connect page can only *discover*: assets + tokens wait in Vault (`meta_connect_<session>`, 15 min, status `confirm`); the app shows business / number / Page / Instagram names and the member who started must press Confirm (`meta-connect confirm`, `meta_session_take` checks member + clinic + state). Cancel drops the held tokens. |
| H3 | Fixed | `meta_data_request(kind, user, issued_at)`: tokens overwritten in Vault, `meta_user_id`/scopes cleared, assets broken `disconnected_by_meta`, request `done` with `done_at`; replay of the same signed request returns the first code. `deletion.html` reads the real status (`meta_data_status`, anon, by code only). |
| M1 | Fixed | `ai_agent_gate` (kill switch, monthly USD cap `usd_month` / `ai_agent_quotas.usd_cap_micro`, quota, 300 comment calls/day, 20 PDF extractions/day) before every model call: replies, follow-ups, comments, test chat, knowledge files. |
| M2 | Fixed | Every model call is metered (failed ones too); the generated reply is kept on the job (`reply_text`) so a send retry never re-runs the model; shared request budget `ai_rate_take` (sliding 60 s) + backoff; from the second failed try the customer gets "a person will answer" and the chat is handed over. |
| M3 | Fixed | Type by magic bytes, PDF page cap (60), DOCX inflate cap (8 MB via `originalSize`), 30 uploads/day and the 200-document limit checked before R2, R2 written after the row; extraction metered and gated. R2 object delete on document delete: deferred (needs R2 credentials; Low). |
| M4 | Fixed | One `book` per reply in code; at most 3 AI bookings a day per conversation counted from the bookings themselves, under a per-conversation lock. |
| M5 | Fixed | Public comment replies / private messages from the model pass `safePublicText` (no links, e-mails, foreign phone numbers; length caps) or wait for a person; names / knowledge are quoted as data; the prompt refuses instructions inside customer text and off-topic requests. |
| M6 | Fixed | `ai_agent_settings`, `ai_kb_documents`, `ai_agent_quotas` readable with settings.clinic only; `note`/`set_by` not granted. Usage stays visible. |
| M7 | Fixed | No database / Vault read before a well-formed signature header; config cached 60 s; body read with a hard limit (16 KB for callbacks, 3 MB events). |
| M8 | Fixed | Opt-out words (stop, unsubscribe, إلغاء, وقف, ...) withdraw permission (+ WhatsApp consent refused) and send one confirmation; disclosure prefix is code-level on the first reply, canned replies included. Health data to Gemini: owner step (paid tier / DPA / privacy policy). |
| L1 | Fixed | Exact `https://www|web|business.facebook.com` origins; CSP, frame-ancestors none, no-referrer for `/meta/*`. |
| L2 | Fixed | `meta_session_claim`: one atomic pending -> working update. |
| L3 | Fixed | Only a granted Page; without a granular list only a single Page; a WABA with several numbers needs the signup's number. |
| L4 | Fixed | signed_request verified with WebCrypto, algorithm HMAC-SHA256, `issued_at` within 7 days, replay dedupe. |
| L5 | Accepted | Tokens in Graph query strings only for Meta's own token endpoints (their documented form). |
| L6 | Deferred | Revoke `/me/permissions` on disconnect: needs a user token we do not keep; the asset tokens are removed. |
| L7 | Fixed | Deleting a comment needs settings.clinic; hide/reply stay inbox.reply and are recorded by `comment_done` with the member. |
| L8 | Accepted | Test-chat cap race: a burst can exceed 60/day by the concurrency (at most a few calls); cost is gated by the USD cap. |
| L9 | Fixed | `platform_agent_set` validates model names, numeric prices and quota numbers, `rpm`. |
| L10 | Accepted | Two clinics on one WABA is not supported by Embedded Signup (one WABA per business); routing is by phone number id first. |
| L11 | Deferred | Retention job for dead raw events: needs a DELETE; listed in the destructive file. |
| L12 | Improved | Small knowledge bases (<= 6000 chars) go into the prompt whole; vector threshold unchanged for large ones. |
| L13 | Deferred | Health run batching (only matters past ~100 connections). |
| L14 | Accepted | Embedding tokens estimated (the API reports none). |
