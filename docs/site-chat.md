# Website chat ("Bo")

Visitor AI chat for bondxtech.com. The widget lives in another branch; this adds the backend, the admin view and a client helper.

## What was built
- `supabase/migrations/20270590010000_site_chat.sql`: `site_chat_sessions`, `site_chat_messages`, `site_chat_settings` (one row, seeded with the BondX knowledge text), RLS on with no policies, and `site_chat_admin_list()` (service role only). Additive only.
- `supabase/functions/site-chat/` (`index.ts` wiring, `core.ts` logic, `core_test.ts`): public endpoint, `POST {session_id?, visitor_id, message, page_url, locale, turnstile_token?}` returns `{session_id, reply, lead_captured}`. Checks: enabled flag, message at most 1000 chars, per-session cap, 8 messages per minute per IP hash, global daily cap, Turnstile only when `TURNSTILE_SECRET` exists. CORS: bondxtech.com, www.bondxtech.com, `*.bondx-site.pages.dev`, localhost. Gemini key from Vault (`ai_key`) and model from `ai_settings.model`, as in `sites-ai`. Structured JSON output `{reply, lead}`; a lead is saved only when the contact looks like an email or phone number. Any model error or cap gives a fallback reply pointing to contact@bondxtech.com. Last 12 messages are sent as context. The raw IP is never stored: only an HMAC hash.
- `platform-admin` actions: `chat_list`, `chat_get`, `chat_close`, `chat_settings_get`, `chat_settings_set` (settings changes and closing are written to `platform_audit`).
- `admin/index.html`: tab "Website chats" (counters, list with lead filter, conversation view, settings and knowledge editor). Visitor text is rendered with `textContent` only.
- `website/src/lib/chat-client.ts`: `sendChat(text): Promise<string>` for the widget's `onSend`.

## Secrets and env (names only)
- Existing: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, the Gemini key in Vault (`ai_key`).
- Optional: `TURNSTILE_SECRET` (when set, the widget must send `turnstile_token`; the current client helper does not send one, so leave it unset until the widget has Turnstile), `CHAT_IP_SALT` (salt for the IP hash; if unset a keyed hash of the service key is used).
- Website build: `NEXT_PUBLIC_CHAT_ENDPOINT` (optional override).

## Deploy (supervisor)
```
npx supabase db push            # applies 20270590010000_site_chat.sql (or run the file in the SQL editor)
npx supabase functions deploy site-chat --no-verify-jwt --project-ref cusbnavrvygblecvqlcj
npx supabase functions deploy platform-admin --project-ref cusbnavrvygblecvqlcj   # keep its current JWT setting
# optional: npx supabase secrets set CHAT_IP_SALT=<random> --project-ref cusbnavrvygblecvqlcj
```
Then publish `admin/index.html` the way the console is normally published. `ai_settings` needs a model and the Gemini key set (Engine and spend tab); `ai_settings.enabled` is not required for the chat. Chat is on by default; the switch is in Website chats > Bo settings.

## Tests
`deno test supabase/functions/site-chat/` (model, database and Turnstile are mocked).

## Lead notification by email (not implemented)
`notify_email` is stored but nothing is sent: the project has no shared mailer. To add it: after `updateSession` in `core.ts` when a lead is first captured (`lead_captured_at` was null), call a mail provider (for example Resend or a Cloudflare Email Sending binding) from `index.ts` through a new `Deps.notifyLead` hook, with the provider key as an Edge secret, sending name, clinic, contact and a link to the console. Keep it best effort so a mail failure never changes the visitor's reply.
