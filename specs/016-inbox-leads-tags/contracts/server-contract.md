# Server Contract: 016

Migrations are numbered `2026121510xxxx`. Existing functions are patched at exact anchors (raise when the anchor is
not found exactly once; skip when already applied), as the rules of `docs/SUPABASE.md` require.

## Migrations

| # | File | What |
|---|---|---|
| M1 | `…_growth_tables.sql` | The new tables and columns of [data-model.md](../data-model.md), indexes, RLS, the `powersync` publication, the copy of patient flags into tags |
| M2 | `…_growth_rules.sql` | Permissions and role templates; `merge_row` patches (which tables a device may write, and with which permission); the functions below |
| M3 | `…_growth_jobs.sql` | `pg_cron` job `growth_nightly` and the every-minute `growth_tick` |

## Edge Functions

### `wa-webhook` (new, no sign-in; called by Meta)

- `GET /wa-webhook/<clinic_key>`: answers Meta's check when `hub.verify_token` equals the clinic's token.
- `POST /wa-webhook/<clinic_key>`:
  1. read the raw bytes (refuse above 3 MB);
  2. find the connection by `clinic_key`; unknown → 404, counted;
  3. check `X-Hub-Signature-256` with the clinic's app secret in constant time; wrong → 401, the connection is
     marked `broken: signature_failed` after 5 in a row;
  4. call `wa_ingest(connection_id, body)`;
  5. answer 200 whatever `wa_ingest` returns (an error is stored in `wa_raw_events` for us; Meta must not retry
     for our fault).
- No other work. No AI, no report, no outbound call.

### `wa-send` (new; called by the app with the member's session)

| Action | Body | Does |
|---|---|---|
| `reply` | `conversation_id`, `client_id`, `text` | Checks `inbox.reply` and that the conversation is the member's clinic's; inserts the message (`queued`, id = `client_id`, so a retry is the same row); calls Meta; sets `sent` with the `provider_id`, or `failed` with the code. Returns the row |
| `resend` | `message_id` | For a `failed` message |
| `media_url` | `message_id` | Checks `inbox.view`; asks Meta for the media and streams it back. Nothing is stored. A 7-day-old id returns `gone` |
| `test` | `connection_id`, `to` | Synapse team only: sends "Synapse test" |
| `refresh_health` | `connection_id` | Reads quality, limit, token expiry from Meta |

Errors are codes only: `not_allowed`, `window_closed`, `not_connected`, `broken`, `rate_limited`, `gone`,
`meta_<code>`.

### `platform-admin` (existing; new actions)

| Action | Does |
|---|---|
| `set_system_admin` | Platform owner only: add or remove a platform admin, set the display name |
| `set_passcode` | Platform owner sets an admin's passcode (stored hashed) |
| `enter_clinic` | Body: `email`, `passcode`, `org_id`. No session needed. Checks the admin and the passcode (5 wrong tries lock 15 minutes); ensures the hidden member (`is_system`, role "Synapse team"); returns a session for it and the clinic's name |
| `list_clinics` | For the same e-mail and passcode: the clinics to choose from |
| `connect_whatsapp` | Platform admin: `org_id`, `phone_number_id`, `business_id`, token, app secret. Stores the secrets in Vault, creates the connection with a new `clinic_key` and verify token, returns the receiving address and the verify token to paste into Meta |
| `disconnect_whatsapp` | Removes the secrets, marks `not_connected` |
| `set_app_config` | Switches, lowest version, message; for everyone or one clinic |

## Database functions

| Function | Called by | Does |
|---|---|---|
| `wa_ingest(connection_id, body jsonb)` | `wa-webhook` | One transaction. For each message: skip when `provider_id` exists; find or create the identity (by phone or platform user id); find the contact (one → attach; several → `needs_person`; none → create a lead with an opportunity and the system event `lead_created`); find or open the conversation; insert the message; set `waiting_since`, `window_ends_at`, `unread_count`; save a `referral` as an `ad_touch` and, when the contact has none, as `first_touch_id`; detect a typed phone number (R19) and "stop" words (Arabic and English); record permission; write `events` (`message_received`). For each status: move the state forward, fill times and pricing, set `free_ends_at`, count 131026, update counters; recompute engagement and temperature. Stores the raw body with the result |
| `engagement_of(identity)` / `temperature_of(contact)` | every writer | The rules of the data model; pure SQL, immutable on their inputs |
| `set_temperature(contact_id)` | `wa_ingest`, the booking and arrival hooks, the nightly job | Writes `contacts.temperature` only when it changes |
| `answer_pending_phone(conversation_id, answer)` | device (`merge_row` route) | `yes`: adds the number to the contact (existing phone rules), joins a lead with the same phone; `no`: clears it |
| `attach_conversation(conversation_id, contact_id or null)` | device | Reception's choice for a shared number; null makes a new lead |
| `link_lead(lead_id, patient_id)` | device, on registration | Runs the existing `merge_contacts` with the patient as the survivor; moves identities, conversations, touches, opportunities and tags |
| `tag_contact(contact_id, tag_id, expires_at, by_kind, by)` / `untag_contact(...)` | device (a member with `tags.manage`, or any member for a clinic tag on a patient they may edit), server functions | Enforces the 100 limit, writes history, refuses archived and computed tags |
| `save_tag(...)`, `archive_tag(id)` | device with `tags.manage` | Catalogue |
| `people_by_tags(all[], any[], none[], search, limit, after)` | reports and the Synapse console; devices run the same query locally | Keyset pages of 50 |
| `messages_before(conversation_id, before, limit)` | device, online | Older pages (R15) |
| `record_manual_message(...)` | device (`merge_row` route for `messages` with `sent_via = 'manual'`) | Checks the daily limit and `do_not_message`; a "no WhatsApp" outcome sets `wa_state = 'none'` by hand |
| `set_do_not_message(contact_id, value)` | device with `patients.edit` | Sets the switch and the permission of every number of the contact |
| `growth_nightly()` | `pg_cron`, 03:15 clinic time per timezone group | In batches of 5,000: clear `is_recent` on messages and conversations past 30 days; delete `wa_raw_events` past 7 days; end temporary tags; drop stage tags whose stage passed; summarise `tag_history` past 12 months; recount the 90-day counters; recompute temperatures that depend on time (`cold_after_days`) |
| `growth_tick()` | `pg_cron`, every minute | Nothing but: mark connections whose token expires within 14 days. (Tasks are computed on the device from synced rows, so no tick is needed for them) |

## `merge_row` patches

- `messages`: a device may insert only `sent_via = 'manual'` rows (permission `inbox.reply`) and update only
  `state` from `manual_pending` to `manual_sent`.
- `conversations`: a device may update only `unread_count` (to 0) with `inbox.view`.
- `contact_tags`, `tags`, `opportunities`, `engagement_settings`: routed to their functions above.
- Everything else of this spec is refused from a device.

## What a member may read

| Rows | Who |
|---|---|
| `conversations`, `messages`, `channel_identities`, `ad_touches` | role has `inbox.view` |
| `tags`, `contact_tags`, `opportunities`, `engagement_settings`, `app_config`, `channel_connections` (no secret columns: a view) | any member of the clinic |
| `tag_history`, `wa_raw_events`, Vault | no member; server functions and platform admins |

## Tests (few, by the owner's instruction)

One pgTAP file, `supabase/tests/016_growth.test.sql`:
1. A notice stored twice gives one message; a status older than the current one changes nothing.
2. A notice for a number of clinic B sent to clinic A's address is dropped; a member of A reads nothing of B in any
   new table.
3. Lead and patient: unknown number → lead; number of one patient → attached; shared number → `needs_person`;
   `link_lead` moves the conversation and the first touch.
4. Engagement and temperature: the table of the data model, one case per row, plus read receipts off.
5. Tags: a temporary tag ends; the 101st tag is refused; a removed tag is in history and not in the active table.

`every_synced_table_has_rls.test.sql` already covers RLS on the new tables.
