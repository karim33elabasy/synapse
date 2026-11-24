# Research: 016 Messages inbox, leads, tags and engagement

Sources are Meta's, Supabase's and PowerSync's own documents unless marked. "Unverified" means not confirmed in an
official document; each such point has a trial in [quickstart.md](quickstart.md) before anything depends on it.

## A. What changed against the growth-engine plan

| The plan said | Research found | Decision |
|---|---|---|
| Free window is 72 hours after a click-to-WhatsApp ad | Meta's pricing page now says the window "may remain open for up to 7 days"; third parties date the change to 28 Sep 2026 (unverified) | Never hard-code the length. Take the end time from Meta's notice when it carries one, else from a setting (default 72 h) changed from the admin dashboard |
| Replies inside 24 hours cost the utility rate since 1 Oct 2026 | True, but the first 1,000 service messages per number per month are free | Show the month's free count in the connection panel |
| Media is shown from Meta on request | Media ids in notices expire after 7 days; the download link after 5 minutes | Show on request for 7 days, then "no longer available". Nothing is stored (owner's decision) |
| Meta retries a failed notice for a while | Up to 7 days | Idempotency is mandatory, not optional |
| Tables that grow are partitioned by month | PowerSync replicates each partition as its own table and does not document what happens when one is dropped | **No partitioning.** Plain tables, with a nightly job that deletes or archives old rows in batches |
| Devices sync the last 30 days | Time functions are not allowed in sync rules | A flag column `is_recent` on the row; a nightly job clears it after 30 days, and the row leaves the devices by itself |
| Coexistence may let manual sends use the clinic's number | It needs a Solution Partner or Tech Provider | **Not available now.** Manual sends leave from whichever WhatsApp is open on the PC; the app says their answers will not reach the Inbox unless it is the same number |
| A person is known by phone number | Meta is introducing business-scoped user ids; a notice may come without a phone for users with usernames | Store both the phone and Meta's user id on the identity; match on either |
| Business verification is needed | Not to message customers. An unverified business may start 250 conversations a day; replies do not count | Start clinics unverified; the guide explains how to raise the limit |

## B. Meta WhatsApp Cloud API

**R1. One receiving address, many clinics.**
- *Decision:* each clinic gets its own path, `…/wa-webhook/<clinic_key>` (a random key, not the clinic's id). The key
  finds the clinic's verify token and app secret. The signature (`X-Hub-Signature-256`, HMAC-SHA256 with the app
  secret) is checked over the raw bytes before anything is parsed.
- *Why:* each clinic owns its Meta app, so each has a different secret, and Meta offers no way to tell which secret
  signed a notice. The path makes it known before reading the body.
- *Rejected:* reading the business id from the unverified body first (works, but parses untrusted input).
- *Watch for:* Meta signs the escaped-unicode form of the body; hashing the raw bytes handles Arabic correctly.
  Bodies can reach 3 MB.

**R2. Routing inside a notice.** `metadata.phone_number_id` names the number; it must belong to the clinic of the
path, or the notice is dropped and counted.

**R3. What a notice carries.**
- An inbound message: Meta's message id (`wamid…`), the sender's phone and user id, the profile name, a type (text,
  image, audio, button or list reply) and a time.
- From a click-to-WhatsApp ad: a `referral` with `source_id` (the ad), `source_url`, `headline`, `body`,
  `ctwa_clid`. The click id is absent for ads in WhatsApp Status. Whether it comes only with the first message is
  unverified: it is saved the first time it is seen and never overwritten.
- A status: `sent`, `delivered`, `read`, `played`, `failed`, with pricing (`type`: regular, free_customer_service,
  free_entry_point; `category`) and, when failed, `errors[].code`.
- A read can arrive with no delivered; a missing read is common when the person turned read receipts off, and no
  field says which.

**R4. Failures that mean "this number cannot be reached".**
- Only code **131026** counts toward "no WhatsApp", and it is ambiguous (no WhatsApp, old app, terms not accepted),
  so two are needed and the wording is "probably has no WhatsApp".
- 131047 (window closed), 131049 (Meta held it back), 131050 (the person opted out of marketing), 131056 and 130429
  (rate limits) never count.
- 131050 sets "do not message" for marketing.

**R5. Sending a reply.** `POST /<phone_number_id>/messages` with the clinic's system-user token. Text up to 4,096
characters. Outside the window Meta refuses with 131047; whether at once or later as a failed status is
unverified, so both are handled.

**R6. Token.** A system-user token of the clinic's own business, with the messaging and management permissions.
Whether it can be made non-expiring is a choice in Meta's screen (unverified in the documents); the connection
panel shows the expiry when Meta reports one and warns 14 days before.

**R7. Limits.** 80 messages a second per number; Meta wants an answer to a notice within about a second. The
receiving function therefore stores and answers; nothing slow happens before the answer.

**R8. Number health.** `GET /<phone_number_id>?fields=quality_rating,status,name_status,verified_name,throughput`
and the business's messaging limit. Read once a day and on "refresh" in the connection panel.

**R9. Opening WhatsApp on the PC with the text filled in (unverified, to be tried on Windows 10 and 11).**
`whatsapp://send?phone=<digits>&text=<encoded>` opens the Store app directly; `https://wa.me/<digits>?text=…` is
the fallback and passes through a browser page. Digits are international with no plus sign; text is UTF-8
percent-encoded and kept under about 2,000 characters.

## C. Supabase

**R10. The receiving function.** Read the raw body, check the signature, call one database function that does
everything in a single transaction, answer 200. Free-plan limits: 150 s wall clock, 2 s CPU, 256 MB, 500,000
calls a month.

**R11. Secrets.** Supabase Vault: one secret per clinic for the token and one for the app secret, named by the
connection's id. Only server-side code reads them. A copy of the database into another project cannot decrypt them
unless the root key is copied; the manual backup guide says so.

**R12. Nightly jobs.** One `pg_cron` job in the database (no function call): clear `is_recent` after 30 days,
remove raw notices after 7 days, expire temporary tags, summarise tag history older than 12 months, recount the
90-day engagement numbers, and remove messages older than 12 months (archiving to storage arrives with the
archive in a later spec; until then they are kept).

**R13. Cost of status changes.** PowerSync sends the whole row again on each change, so a message is sent to each
online device up to four times (stored, sent, delivered, read). Message rows are kept small (no raw payload, body
capped at 4,096 characters); at 0.5 KB a row this is about 6 MB a month for a busy clinic with three PCs.

## D. PowerSync

**R14. Who receives messages.** A stream joined to the member's role, as the `audit` and `alerts` streams already
do, on the new `inbox.view` permission, with `WHERE is_recent`.

**R15. Rows that leave.** When `is_recent` is cleared, or the permission is taken away, PowerSync tells the device
to remove the row. Older pages are read from the server by a function, 50 at a time.

**R16. Arrival time.** Replication lag is "single-digit seconds" in the documents; the 10-second target of SC-001
is measured in the quickstart.

## E. Matching people

**R17. By phone.** Exact, on the E.164 number, on the server when a message arrives and on the device when a
patient is registered (registration works offline).

**R18. By name.** On the device, because the desk works offline:
- a stored `name_norm` on contacts (already written as part of `search_text`'s normalisation: alef forms to ا,
  ة to ه, ى to ي, no tashkeel or tatweel, one space);
- candidates: leads whose identity had an inbound message in the last 30 days;
- rank by shared name tokens, then Jaro-Winkler on the whole name; offer at most three above 0.88.
- It is only ever a suggestion the nurse confirms.

**R19. A phone number typed in a chat.** Found by the receiving database function with a pattern for Egyptian and
Gulf mobile numbers (with or without the country code, Arabic or Western digits). It is stored on the conversation
as a pending question; nothing is linked until the nurse answers.

## F. Tags

**R20. Storage.** A join table `contact_tags(org_id, contact_id, tag_id)` with the reverse index
`(org_id, tag_id, contact_id)`. The same shape and the same queries work in SQLite on the device.
- *Rejected:* an array of tag ids on the contact with a GIN index. Faster in Postgres, but SQLite has no such
  index, and every tag change would send the whole contact row to every device.
- *Size:* about 100 bytes a row synced. 20,000 people × 6 stored tags ≈ 12 MB.

**R21. Filters.** Has-all by chained `EXISTS` (few tags) or `GROUP BY … HAVING count = n`; has-any by
`EXISTS … IN`; has-none by `NOT EXISTS`.

**R22. Computed tags.** Each is a named SQL condition over existing columns (last visit date, lifecycle, source,
temperature, WhatsApp state). They are listed in the catalogue with `kind = 'computed'` and a `rule_key`; the
filter builder turns a chosen one into its condition. No row per person.

**R23. The old patient flags.** `patient_flags` and `contact_flags` (slice 009: "VIP", the built-in "check phone")
become the new tags, so the clinic has one system:
- a migration copies every flag into `tags` (the built-in one as a system tag) and every link into
  `contact_tags`, keeping ids;
- the profile chips and the patient filter read the new tables;
- the old tables stay, unsynced, for one release, then go.

## G. The app

**R24. Notices on Windows.** `flutter_local_notifications` is already used. A click on a toast is not handled
today; this spec handles it and opens the alert's route.

**R25. Where notices come from.** Not from the server. Each PC raises the bell alert and the toast itself when a
synced conversation shows a new inbound message, the way `DutyAlertsBridge` does for tasks. Phones will need a
push from the server; the alert is produced in one place (`InboxAlertsBridge`) so a push sender can be added
beside it later.

**R26. Remote switch and lowest version.** A small synced table `app_config` (a row for everyone and optional rows
per clinic): feature switches, lowest allowed version, a message. Read when the app starts and watched while it
runs; also read directly at sign-in, so an app too old to sync is still stopped. `package_info_plus` gives the
version.

**R27. Code push.** Out of scope here. Shorebird does not document Microsoft Store packages; Store builds update
through the Store.

## H. Agency mode

**R28. How a Synapse account enters a clinic.**
- *Decision:* each system admin has their own passcode (set in the admin dashboard, stored hashed). In the app,
  "Synapse team" on the sign-in screen asks for the admin's e-mail and passcode. The `platform-admin` function
  checks both, makes sure a hidden member of that clinic exists for the admin (role "Synapse team", every
  permission, `is_system = true`), and returns a session for it. Five wrong tries lock that admin for 15 minutes.
- *Why:* every rule in the database and every sync stream already works through `members`, so a hidden member
  needs no second set of rules.
- *Why a passcode per admin, not one shared passcode:* a shared secret that opens every clinic cannot be withdrawn
  from one person. The owner asked for no second step and no login log; this keeps both and still lets Karim
  remove one admin.
- The hidden member is left out of staff lists, of the quick sign-in list and of doctor and task pickers; its
  changes are stamped like any member's and shown as "Synapse team".

## I. Rules on messaging patients

- Saudi Arabia's data law asks for opt-in before direct marketing and treats health data as sensitive; Egypt's Law
  151 of 2020 asks for consent (law-firm summaries, not legal advice).
- **Owner's decision (23 Nov 2026):** the default is to send. "Permission unknown" is a warning to Sherif, never a
  block. A person leaves all system messages by a "Do not message" switch on their profile or by writing "stop".
- This spec records the facts later specs need: the first inbound message as permission (with its time), and the
  "do not message" state per number.

## J. Trial results

- **T3 (opening WhatsApp with the text filled in), 23 Nov 2026:** on Linux with no WhatsApp app, `https://wa.me/<digits>?text=…`
  opened WhatsApp Web with the Arabic text. Windows with the Store app is still to try. Decision: the app tries
  `whatsapp://send` first on Windows and falls back to `wa.me`.
- **Name normalisation:** the app already has one, `search_normalize` in SQL and `SearchNormalizer.normalize` in Dart
  (same rules: Arabic-Indic digits, tashkeel and tatweel removed, alef forms, ة, ى, ؤ, ئ). It is reused; no
  `name_norm` column is added.
- **Members:** an Auth user belongs to one member (`members.user_id` is unique), so the hidden Synapse-team member
  needs its own internal Auth user per admin and clinic, made by `enter_clinic`.

## Sources

- Meta: [webhook endpoint](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/create-webhook-endpoint),
  [messages](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/messages),
  [status](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/reference/messages/status),
  [error codes](https://developers.facebook.com/documentation/business-messaging/whatsapp/support/error-codes),
  [pricing](https://developers.facebook.com/documentation/business-messaging/whatsapp/pricing),
  [media](https://developers.facebook.com/documentation/business-messaging/whatsapp/business-phone-numbers/media),
  [messaging limits](https://developers.facebook.com/documentation/business-messaging/whatsapp/messaging-limits),
  [business-scoped user ids](https://developers.facebook.com/documentation/business-messaging/whatsapp/business-scoped-user-ids),
  [Business app onboarding](https://developers.facebook.com/documentation/business-messaging/whatsapp/embedded-signup/onboarding-business-app-users).
- Supabase: [function limits](https://supabase.com/docs/guides/functions/limits),
  [Vault](https://supabase.com/docs/guides/database/vault), [cron](https://supabase.com/docs/guides/cron),
  [pg_net](https://supabase.com/docs/guides/database/extensions/pg_net).
- PowerSync: [partitioned tables](https://docs.powersync.com/sync/advanced/partitioned-tables),
  [sync data by time](https://docs.powersync.com/sync/advanced/sync-data-by-time),
  [stream parameters](https://docs.powersync.com/sync/streams/parameters),
  [pricing](https://www.powersync.com/pricing).
- Flutter: [flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications).
- PostgreSQL: [pg_trgm](https://www.postgresql.org/docs/current/pgtrgm.html).

### J.4 Live trial with Meta's test number (2026-11-23)

- Receiving works in development mode for a number on the test recipient list (publishing was not needed to receive).
- **WhatsApp usernames are live:** a message from a user with a username came with only `from_user_id` / `contacts[].user_id`
  (a business-scoped user id, BSUID, like `EG.…`) and `profile.username`, no `from` phone. Fixed in
  `20261215100500_growth_bsuid.sql` and `…100510_growth_bsuid_link.sql`: such a person is stored under the BSUID with a
  phone-less lead; any notice carrying both `wa_id` and `user_id` (statuses do) links the phone and matches the patient.
- Sending to a BSUID uses the `recipient` field (Meta accepted the shape; the test number refuses it with 131030 because its
  allow-list is phone-based). `wa-send` sends to the phone when known, else to the BSUID.
- Timing: send → delivered 1.5 s (Meta's timestamps). Phone → app not measured yet (needs the app running).
- Race to watch: a status that arrives before `wa_outbound_result` stores the provider id is dropped.

### J.5 Tag filter timing (2026-11-24)

- `test/features/tags/tag_filter_speed_test.dart`: 50,000 people from the gallery's sample-data tool, three tags spread over
  them (51,666 `contact_tags` rows), the patients list's own query (first page of 50 and the total) on the local SQLite
  database of a Linux dev container.
- Has all A,B 281 ms (8,333 people) · has any A,B,C 372 ms (36,666) · has none A,B,C 319 ms (13,334) · all + any + none
  352 ms · all three, Hottest first 283 ms · has A + name "ahmed" 109 ms · Q13 (wrote on WhatsApp, not a patient) 81 ms.
  Worst 372 ms, under the 1 s of SC-006. Most of it is the total count and the order over every match, not the
  `EXISTS` lookups, which each use the `contact_tags (tag_id, contact_id)` index.
- To repeat on a clinic PC (Windows, spinning disk), run the same test there; the paging stays the list's live limit.
