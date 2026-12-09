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
