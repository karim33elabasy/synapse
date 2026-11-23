# Data Model: 016

Every new table has the standard columns of `docs/SUPABASE.md` §4 (`id`, `org_id`, stamps, `server_received_at`,
`deleted_at` where rows can be removed), RLS on in its migration, a `_select` policy on `my_org_ids()`, and no
write policy: writes go through functions. "Synced" names who receives the table on devices.

## Changed tables

| Table | Change |
|---|---|
| `contacts` | `lifecycle` also allows `'lead'`. New: `first_touch_id` (the ad touch that brought the person, never changed once set), `temperature` text (`hot`, `warm`, `cold`, `not_interested`, `unreachable`, `not_yet`), `temperature_at`, `do_not_message` bool default false, `name_norm` text (normalised name for matching). Index `(org_id, temperature)` |
| `members` | `is_system` bool default false (the hidden Synapse-team member). Hidden from every staff list |
| `roles` | Permission catalogue gains `inbox.view`, `inbox.reply`, `tags.manage`. Owner: all. Receptionist template: the first two |
| `platform_admins` | `passcode_hash`, `failed_tries`, `locked_until`, `display_name` |
| `patient_flags`, `contact_flags` | Copied into `tags` and `contact_tags`, then taken out of the sync streams (R23) |

## New tables

### `channel_connections` (synced to all members of the clinic; no secret in it)

| Column | Notes |
|---|---|
| `channel` | `'whatsapp'` now |
| `clinic_key` | random, unique; the path of the receiving address. Server only (not synced) |
| `phone_number_id`, `business_id`, `display_phone` | Meta's ids; `phone_number_id` unique |
| `status` | `not_connected`, `connected`, `broken` |
| `broken_reason` | plain code: `token_expired`, `signature_failed`, `number_removed`, `payment_missing` |
| `quality`, `messaging_limit`, `token_expires_at`, `checked_at` | from Meta, read daily |
| `free_window_hours` | default 72; the fallback when Meta's notice carries no end time |
| `reply_limit_minutes` | default 30: when "waiting for a reply" becomes a task |
| `manual_daily_limit` | default 50 |
| `token_secret_id`, `app_secret_id`, `verify_token_secret_id` | Vault ids. Server only |

### `channel_identities` (synced, `inbox.view`)

How a person is known on a channel. One row per (clinic, channel, address).

| Column | Notes |
|---|---|
| `channel` | `whatsapp`, `messenger`, `instagram` |
| `address` | E.164 phone for WhatsApp; the platform's user id for the others |
| `platform_user_id` | Meta's business-scoped id, when sent |
| `profile_name` | as the platform gives it |
| `contact_id` | null while reception has not chosen (a shared number) |
| `wa_state` | `unknown`, `confirmed`, `none`; `wa_state_by` (`inbound`, `delivered`, `failures`, `manual`); `undeliverable_count` |
| `permission` | `unknown`, `given`, `withdrawn`; `permission_at`; `permission_source` (`inbound_message`, `stop`, `profile`, `not_interested`) |
| Counters | `last_inbound_at`, `last_delivered_at`, `last_read_at`, `last_reply_at`, `sent_90`, `delivered_90`, `read_90`, `replied_90`, `median_read_secs`, `median_reply_secs`, `reads_known` bool (false until one read is ever seen) |
| `engagement` | `engaged`, `reads_no_reply`, `does_not_read`, `unreachable`, `said_no`, `unknown` |

Unique `(org_id, channel, address)`. Index `(org_id, contact_id)`.

### `conversations` (synced, `inbox.view`)

| Column | Notes |
|---|---|
| `identity_id`, `contact_id` (copy, for lists) | one open conversation per identity |
| `connection_id` | |
| `last_message_at`, `last_message_preview` (120 chars), `last_direction` | |
| `waiting_since` | set by an inbound message, cleared by any reply |
| `window_ends_at` | 24 h after the last inbound message |
| `free_ends_at` | end of the free entry-point window, when one is open |
| `unread_count` | inbound since a member last opened it |
| `first_touch_id` | the ad that started it |
| `pending_phone` | a number typed in the chat, waiting for the nurse's answer; `pending_phone_answer` (`yes`, `no`) |
| `needs_person` | true when the number belongs to several people |
| `rating`, `rating_source` | lowest + `automatic` for a single-message conversation; the AI of spec 017 writes here later |
| `is_recent` | true while it has a message in the last 30 days |

Indexes: `(org_id, last_message_at desc)`, partial `(org_id, waiting_since) where waiting_since is not null`.

### `messages` (synced, `inbox.view`, only `is_recent`)

| Column | Notes |
|---|---|
| `conversation_id`, `direction` (`in`, `out`) | |
| `kind` | `text`, `image`, `audio`, `video`, `document`, `button`, `other` |
| `body` | text, up to 4,096; a caption for media |
| `media_id`, `media_mime` | Meta's id only; nothing else of the file |
| `provider_id` | Meta's `wamid`; unique per clinic; null for a manual message |
| `sent_via` | `api`, `manual` |
| `state` | `queued`, `sent`, `delivered`, `read`, `failed`, `manual_pending`, `manual_sent`; only moves forward |
| `sent_at`, `delivered_at`, `read_at`, `failed_at`, `failure_code` | columns, not rows (FR-016) |
| `pricing_type` | from Meta: `regular`, `free_customer_service`, `free_entry_point` |
| `sender_member_id` | for outbound |
| `is_recent` | cleared by the nightly job after 30 days |

Unique `(org_id, provider_id)`. Index `(conversation_id, created_at)`. Kept 12 months on the server.

### `ad_touches` (synced, `inbox.view`)

`contact_id`, `conversation_id`, `channel`, `ad_id`, `click_id`, `headline`, `source_url`, `source_type`,
`touched_at`. Insert-only. `ad_id` null means "direct message".

### `opportunities` (journeys; synced to all)

`contact_id`, `subject_kind` (`department`, `item`, `free`), `subject_id`, `subject_text`, `stage` (`lead`,
`booked`, `attended`, `plan`, `completed`, `returned`, `lost`), `lost_reason`, `touch_id`, `opened_at`,
`stage_at`. One is opened with a new lead; reception adds others.

### `tags` (synced to all)

`key` (stable, unique per clinic), `name_en`, `name_ar`, `description_en`, `description_ar`, `color_index`,
`department_id` (specialty), `sub_specialty` text, `kind` (`normal`, `system`, `temporary`, `stage`, `computed`),
`default_days` (temporary), `stage` (stage-bound), `rule_key` (computed), `owner` (`synapse`, `clinic`, `system`),
`sort`, `archived_at`.

### `contact_tags` (synced to all): active tags only

`contact_id`, `tag_id`, `added_by_kind` (`member`, `synapse`, `function`), `added_by` (member id or function
name), `added_at`, `expires_at`. Primary key `(org_id, contact_id, tag_id)`; index `(org_id, tag_id, contact_id)`.
A removed or ended tag's row is **deleted** (the one hard delete allowed here; history keeps the fact). At most
100 per contact, checked in the writing function.

### `tag_history` (server only)

`contact_id`, `tag_id`, `action` (`added`, `removed`, `ended`), `by_kind`, `by`, `at`. Insert-only. Twelve months
of rows; older months are replaced by `tag_history_monthly(org_id, tag_id, month, added, removed, ended)`.

### `engagement_settings` (one row per clinic; synced to all)

Thresholds with shipped defaults: `hot_reply_minutes` 30, `reads_no_reply_after` 3, `does_not_read_after` 3,
`cold_after_days` 14, `not_yet_single_message` true. Changed by a member with `tags.manage` or the Synapse team.

### `app_config` (synced to all)

`org_id` null (everyone) or a clinic; `switches` jsonb (`{"inbox": false, …}`), `min_version` text, `message_en`,
`message_ar`. The clinic's row wins over the general one.

### `wa_raw_events` (server only)

`clinic_key`, `received_at`, `body` jsonb, `result` (`stored`, `duplicate`, `dropped`, `error`). Seven days.

### `inbox_alert_marks` (local only, on the device)

Which inbound messages this PC has already raised a notice for.

## State rules

- **Message state** only moves forward: `queued → sent → delivered → read`; `failed` ends it; a later state fills
  earlier times; a late `delivered` after `read` changes nothing.
- **WhatsApp state:** `unknown → confirmed` on an inbound message or a delivered notice; `→ none` on the second
  131026 with no delivery between them; any later delivery or inbound message returns it to `confirmed`; a member
  can set it by hand.
- **Permission:** `unknown → given` on the first inbound message; `→ withdrawn` on "stop", "not interested",
  Meta's 131050, or the profile switch, for every contact on that number; the profile switch gives it back.
- **Lifecycle:** `lead → active` when an appointment is booked or the person arrives (the existing events).
- **Temperature** (one SQL function, `temperature_of(identity, contact, settings)`, called by every writer):

| Result | When (defaults) |
|---|---|
| `not_interested` | permission withdrawn, or `do_not_message` |
| `unreachable` | `wa_state = 'none'` and no other reachable identity |
| `not_yet` | the conversation has a single message |
| `hot` | replied within `hot_reply_minutes` in the last 2 days, or an open task "asked for a time" |
| `warm` | replied in the last `cold_after_days`, or `reads_no_reply` |
| `cold` | everything else, including `does_not_read` |

  The AI score of spec 017 enters this function as one more input.

- **Engagement:** `engaged` (a reply in the last 14 days) · `reads_no_reply` (the last N outbound messages read,
  none answered) · `does_not_read` (the last N delivered, none read, and `reads_known`) · `unreachable` ·
  `said_no` · `unknown`.

## Computed tags shipped (no rows)

| Key | Condition |
|---|---|
| `is_lead`, `is_patient` | lifecycle |
| `wrote_on_whatsapp` | has a WhatsApp identity with an inbound message |
| `came_from_ad`, `direct_message` | first touch |
| `temp_hot`, `temp_warm`, `temp_cold`, `temp_unreachable`, `temp_not_interested` | temperature |
| `eng_engaged`, `eng_reads_no_reply`, `eng_does_not_read` | engagement |
| `has_whatsapp`, `no_whatsapp` | WhatsApp state |
| `no_visit_6m`, `no_visit_12m` | last visit date |
| `waiting_for_reply` | conversation |

System tags that are stored (because they record a moment, not a state): none in this spec. Functions of the app
that need a stored tag call `tag_contact(...)` with `added_by_kind = 'function'`.

## Retention (FR-045)

| Table | On devices | On the server |
|---|---|---|
| `messages` | 30 days | 12 months, then removed (archive in a later spec) |
| `conversations` | while recent | kept |
| `wa_raw_events` | never | 7 days |
| `tag_history` | never | 12 months, then monthly totals |
| `ad_touches`, `opportunities`, `contact_tags`, `tags` | all | kept |

## Sync streams added

| Stream | Rows | Who |
|---|---|---|
| `inbox` | `conversations` (recent), `messages` (recent), `channel_identities`, `ad_touches` | members whose role has `inbox.view` |
| `clinic` (existing) | `tags`, `contact_tags`, `opportunities`, `engagement_settings`, `channel_connections` (without server-only columns), `app_config` | every member |
| `platform` (existing) | `app_config` where `org_id is null` | everyone |
