# Contract: SQL functions

## Member functions (`authenticated`; each checks `has_permission(org, key)`)

| Function | Key | Does |
|---|---|---|
| `site_get(p_org)` → jsonb | `sites.view` | site, pages (title, slug, state), last 20 versions (number, who, when), form state, numbers of the last 30 days (visits, form opens, submissions, leads), this month's submissions and the cap in force (`month_submissions`, `cap`, null = no cap), `behind_data`, `behind_draft` |
| `site_templates_list()` → rows | signed in | active templates (key, name, kind, vertical, description per language) |
| `site_create(p_org, p_subdomain, p_template)` → uuid | `sites.edit` | makes the site and its pages from the template; the caller picks the subdomain here (later changes are platform-only); refuses a reserved, taken or malformed name; audit |
| `site_set_languages(p_org, p_default, p_extra[])` | `sites.edit` | default and extra languages from `site_languages`; audit |
| `web_request_done(p_task, p_outcome, p_note)` | `appointments.manage` | closes a `web_request` task: `booked` (confirmed), `declined` (reason needed), `reached`, `no_answer`, `wrong_number`; works offline through the normal task write as well |
| `site_apply_template(p_org, p_template)` | `sites.edit` | replaces the drafts with the template's pages; audit |
| `site_publish_begin(p_org, p_preview)` → jsonb | `sites.publish` (preview: `sites.view`) | drafts + `_site_data(org)` + next number + page codes; writes nothing |
| `site_publish_commit(p_org, p_number, p_pages, p_data, p_files, p_bytes)` → jsonb | `sites.publish` | inserts the version (refuses a number that is not max + 1), sets `live_version`, `state = live`, `data_hash`; audit |
| `site_rollback(p_org, p_number)` → jsonb | `sites.publish` | re-points `live_version` to an existing version; audit |
| `site_unpublish(p_org)` → jsonb | `sites.publish` | `state = draft`, `live_version` cleared (the versions stay, a rollback or publish brings the site back); refused (`not_allowed`) while taken down; audit `unpublished` |

A refusal raises `not_allowed`, `needs_site`, `name_taken`, `name_reserved`, `name_invalid`, `version_conflict`.

## Public functions (service role only; execute revoked from `public`, `anon`, `authenticated`)

| Function | Does |
|---|---|
| `site_resolve(p_host)` → jsonb | `{slug, state, live_version, form, langs, vl, vo}` or null. Host must be `<subdomain>.bondxtech.com`. T070: `form` is `closed` when the month's views reach the view cap (`sites.view_cap`, else `platform_settings.sites.view_cap`, default 200,000); `vl` = views left (rounded down: by 1,000 above 10,000, by 100 above 1,000, else by 10; null = no cap), `vo` = over |
| `site_form_submit(p_host, p_payload, p_ip_hash, p_ua)` → jsonb | see below |
| `site_stats_add(p_rows)` | adds visit / form-open totals; rows name the host, never an org |

### `site_form_submit`

Payload (unknown keys dropped; any `org_id` / `site_id` ignored):

| Key | Rule |
|---|---|
| `page` | slug of a page of the live version |
| `name` | 2–80 characters after trimming |
| `phone` | accepted by `_grow_phone` (Egypt and Gulf formats, Arabic digits) |
| `doctor_id`, `item_id` | kept only when they belong to the resolved org and are shown; otherwise null |
| `day` | date, today … today + 60 |
| `note` | ≤ 500 characters |
| `consent` | text version id shown on the page |
| `utm_source`, `utm_medium`, `utm_campaign`, `utm_content` | ≤ 100 each |
| `fbclid`, `gclid` | ≤ 300; `ad_id` digits ≤ 30; `ref_host` ≤ 100 |

Order: resolve host → site live and form open → validate → limits (IP per minute / day, phone per day, site per
hour) → cap → contact (find or new lead) → touch → submission → event `form_filled` → `web_request` task → stats. The submission
that reaches the cap is accepted and closes the form (`closed_cap`, audit).

Answers: `{"ok": true}` or `{"ok": false, "code": "closed" | "limited" | "invalid" | "not_found"}`. Refusals are
counted in `site_daily_stats.refused`, not stored.

## Platform functions (`is_platform_admin()`)

`platform_sites()` → list for the console (with this month's visits, form opens and submissions against the cap);
`platform_site_set(p_site, p_patch)` (`form_state`, `submission_cap`, `view_cap` (T070), `state`, `subdomain`, `reason`; a state change or
a new subdomain needs a reason of 3+ characters, `reason_required`; restoring a site with no live version puts it back
to `draft`); `platform_site_reserved(p_name, p_on)`. Each writes `site_audit` and `platform_audit`. The console reaches
them through the Edge Function `platform-admin` (`sites_list`, `site_set`, `site_reserved`).

## Phase 3: online booking (US9; `20270322010000_site_booking_core.sql`)

Public functions (service role only, reached through `sites-public` with the Worker secret; the clinic is the one of
the site named by the host, never a value from the client):

| Function | Answer |
|---|---|
| `site_booking_options(p_host text)` → jsonb | `{ok, open, currency, doctors: [{id, name, title?, specialty?, branches: [{id, name, address?, mode, pick, confirm, ahead}], services: [{id, name, minutes, price?}]}]}`: active doctors shown online whose effective way (resolver + fit check, as `online_booking_settings`) is not `off` in a branch where they have periods; services shown online that the doctor offers (`doctor_services` include, or the whole specialty minus excludes); `price` only with `online_show_prices`. A closed form: `{ok: true, open: false, doctors: []}` |
| `site_booking_slots(p_host, p_doctor uuid, p_branch uuid, p_item uuid, p_from date, p_to date)` → jsonb | `{ok, doctor_id, branch_id, mode, pick, days: [{date, periods?: [{id, starts, ends}], times?: ["HH:MM"]}]}`: only days with room. `day`: dates only; `day_period` / `queue_number`: the periods with room; `exact_time`: free start times on the grid (a period that books by place shows as a period). Range clipped to today … today + `online_ahead_days` and 31 days. Errors `{ok: false, code: not_found / closed / invalid / off}` |
| `site_book(p_host, p_payload jsonb, p_ip_hash text, p_ua text)` → jsonb | `{ok: true, kind: booked / requested, confirm: instant / reception, code_fallback?, doctor_id, branch_id, day, time? / period? {starts, ends}, number?, est?}` or `{ok: false, code: invalid / limited / closed / taken / not_found}`. T070 F1: where `online_who` is existing / new (the outcome depends on whether the phone is a patient) every success is the same neutral answer `{ok, kind: requested, confirm: reception, neutral: true, ref, doctor_id, branch_id, day, time? / period?, urgent?, fee?}` (`ref`: 8 random hex characters, also in the task's `data.ref`; no number / est / code_fallback); the server still books the eligible person at once. The no-show rule does not make the answer neutral (owner, 2026-12-02): with `online_who` = all a phone over `online_no_show_limit` gets the request answer, others the instant one |

What can be picked (one rule for slots and for the re-check in `site_book`, `_site_day_offer`): the doctor's schedule in
force that day (a dated schedule covering it, else the regular week: visiting consultants offer only their dates);
the day status (closed or absent all day: nothing; absent for a window or an open absence window: no time inside it;
`limited`: nothing once the day's maximum is reached; late start / early end / `leaves_at` shorten the period); open
absences (whole day, a period, a window); places per period = `period_max`, else the slot grid; online places =
`online_share_pct` of them, at most `online_cap`; rows that take a place = live appointments except `requested` holds
with `hold_counts` `online_share` / `outside`; online rows = `source = website` except `outside` holds; a time must
fit the service's slots (1–4) and overlap no live appointment; nothing before now + `online_min_notice_min`. The
answer never holds a count, a name or a phone.

`site_book` payload: `page`, `idem` (16–64 of `[A-Za-z0-9_-]`, required), `name`, `phone`, `consent`, `doctor_id`,
`branch_id?`, `item_id?`, `day`, `time?` (`exact_time`), `period_id?` (`day_period` / `queue_number`), `note?` (≤ 300),
the source keys of the form. Order: host → idempotency lock (a key already answered returns the same answer) →
validate → limits shared with the form (IP per minute / day, phone per day, site per hour) → doctor, branch, settings
(`off` → `closed`) → ahead / pick checks → lock per (doctor, branch, day) → re-check the choice (`taken` when gone) →
monthly cap shared with the form → the person by phone; `online_who` and the no-show rule (`online_no_show_limit` in
90 days) turn a booking into a request with the same neutral answer → appointment: `booked` (instant), a `requested`
hold with `hold_counts` and `hold_expires_at` (request, holds on, under `online_hold_max` per period or per day), or
none (holds off, over the maximum, walk-in period, the person already booked with that doctor that day) → touch,
submission (`answers.kind = booking`), `form_filled`, `web_request` task with `data.appointment_id` → key stored. A
desk rule that refuses the insert (doctor away, day closed or full) answers `taken`. `online_confirm = wa_code`: until
T059 sends codes, the booking is recorded and reception confirms it (`code_fallback: true`).

`site_request_confirm(appointment)`, `site_request_decline(appointment, reason)`, `site_holds_expire()` (pg_cron every 5
minutes): `20270320100300_online_booking_holds.sql`. Not built yet: `site_code_start(host, phone)` and the code check
(T059). Idempotency keys older than 2 days: `site_booking_keys_clean()` nightly (`20270322010100`, main session).

## Editor (phase 2, US5; `20270310100000_sites_editor.sql`)

Member functions (`authenticated`, `sites.edit`): `site_editor_load(p_org)`, `site_page_save(p_org, p_page, p_rev,
p_draft, p_title, p_slug)`, `site_page_add(p_org, p_site_rev, p_kind, p_slug, p_title, p_draft)`,
`site_page_delete(p_org, p_page, p_site_rev)` (soft: `deleted_at`), `site_pages_order(p_org, p_site_rev, p_ids)`,
`site_theme_save(p_org, p_site_rev, p_theme)`, `site_media_list(p_org)`, `site_media_quota(p_org, p_bytes)`,
`site_media_add(p_org, p_file, p_type, p_bytes, p_width, p_height, p_sha256)`, `site_editor_link_create(p_org)`.
Optimistic checks: `site_pages.rev` per page, `sites.draft_rev` for the page list and the theme → `version_conflict`.
Slugs: `^[a-z0-9-]{1,40}$`, no leading / trailing / double hyphen (`slug_invalid`), not a reserved word or a language
code (`slug_reserved`), unique among live pages (`slug_taken`). Drafts: shape, known section types, ≤ 30 sections,
≤ 200 000 bytes (`invalid_value`). Audit: `site_audit` action `settings_changed` with `detail.what` = `page_saved` (at
most one per page and member per 10 minutes), `page_added`, `page_deleted`, `page_renamed`, `pages_ordered`,
`theme_saved`, `editor_opened`, `image_added`.

Worker functions (granted to `anon`, usable only with the Worker secret in the `x-sites-secret` request header, checked
by `sites_secret_ok`; otherwise `not_found`): `site_editor_open(p_link, p_host)` → `{session, expires_at, max_age}` or
`{error}`; `site_editor_call(p_session, p_host, p_action, p_args)` with actions `check`, `load`, `page_save`,
`page_add`, `page_delete`, `pages_order`, `theme_save`, `media_list`, `media_quota`, `media_add`, `end` (session of
another site's host → `unauthorized`).

## Landing pages measured to the cash drawer (phase 2, US6; `20270323010000` … `010400`)

Member functions (`authenticated`; the org comes from the caller's membership, `has_permission`):

| Function | Key | Answer |
|---|---|---|
| `site_report(p_org uuid, p_from date, p_to date)` → jsonb | `sites.view` (money: `reports.money_ads`, else `null`) | see below; range ≤ 400 days (`invalid_value`) |
| `site_qr_list(p_org)` → jsonb | `sites.view` | `[{id, code, name, page_slug, retired, created_at, url, svg_url, scans, scans_30d}]` |
| `site_qr_create(p_org, p_name, p_page_slug)` → jsonb | `sites.edit` | `{id, code, name, page_slug}`; code = 6 of `[a-z2-9]` (neutral); a page of the site (not a variant); ≤ 200 active; audit `settings_changed/qr_created` |
| `site_qr_rename(p_org, p_id, p_name)` / `site_qr_retire(p_org, p_id, p_retired)` | `sites.edit` | `{id, name}` / `{id, retired}` (a retired code opens the home page, uncounted) |
| `site_variant_create(p_org, p_page)` → jsonb | `sites.publish` | `{id, slug, variant_of}`: copy of landing page A as B (`<a>-b`, `v-b` for a root landing); one per page (`variant_exists`) |
| `site_variant_pick(p_org, p_page, p_winner 'a'\|'b')` → jsonb | `sites.publish` | `{page_id, winner, archived_id}`: `b` moves B's draft and title onto A; the loser stays on the B row, archived (`archived_at`, `deleted_at`); publish to put it live |
| `site_pixel_set(p_org, p_pixel)` → jsonb | `sites.publish` | digits 5–20 or null; answers `site_tracking_get`; audit `pixel_set` |
| `site_tracking_get(p_org)` → jsonb | `sites.view` | `{pixel_id, event, on, off_reason: no_pixel\|ads_not_connected\|ads_sample\|ads_off\|ads_broken\|null, test_mode, risky_pages: [{slug, word}]}` |
| `site_publish_extras(p_org)` → jsonb | `sites.view` | for the Worker's render: `{pixel, event, variants: {b_slug: a_slug}}` |
| `ads_report_pages(p_org, p_from, p_to)` → jsonb | `reports.money_ads` | `[{ad_id, pages: [{slug, leads}]}]`: the page step of 018's ad-to-cash path (people whose first touch is a form touch with that ad id) |

`site_report` answer (counts are people, each at their first request on the site in the range; booked / came / cash
from that moment with 018's rules: `_appt_is_booking`, a queue ticket, payments / deposits / refunds within 90 days):

```
{period: {from, to}, currency, money: bool, still_counting: bool,
 totals: {visits, form_opens, requests, leads, new_leads, booked, came, paying, paid_90_minor|null, qr_scans},
 pages: [{slug, base, variant: 'a'|'b'|null, kind, title, archived, removed, visits, form_opens, requests, leads,
          new_leads, booked, came, paying, paid_90_minor|null}],
 campaigns: [{kind: 'qr'|'ad'|'utm'|'none', key, name|null, scans|null, leads, new_leads, booked, came, paying,
              paid_90_minor|null, spend_minor|null, spend_account_minor|null, account_currency|null, return_x|null}],
 qr: [{id, code, name, page_slug, retired, scans, leads, booked, came, paying, paid_90_minor|null}],
 ab: [{page_id, page_slug, variant_id, variant_slug, archived, min_visits, min_bookings,
       verdict: 'not_enough_data'|'a'|'b'|'no_clear_winner', basis: 'bookings'|'leads'|null,
       variants: [{variant, slug, visits, leads, booked, came, paid_90_minor|null}]}]}
```

Verdict: under `ab_min_visits` (100) per variant → `not_enough_data`; else by bookings when both together have
`ab_min_bookings` (10), else by leads with `ab_min_leads` (20), else `not_enough_data`; a winner needs a 20 % better
rate (platform settings `sites.ab_*`). No names, phones or person ids anywhere.

Public functions (service role, through `sites-public`): `site_qr_hit(p_host, p_code, p_count)` → `{path, campaign}` or
null; `site_wa_code(p_host, p_page, p_campaign)` → `{code}` (T043: the WhatsApp code of a page for a campaign, rows in
`site_campaign_codes`; a health word in the campaign gives the page's own code); `site_resolve` also answers `px` (the
pixel in force: a valid id and the clinic's ads `live` + `connected`) and `ab` (A slug → B slug of the live version);
`site_form_submit` keeps `event_id` (UUID) in `source`.

Platform (`is_platform_admin()`, through `platform-admin`): `platform_templates()`, `platform_template_save(p_key, p_row)`
(pages checked by `validateSite` in the function, then shape, slugs, no health word in a slug, no image and no
phone-like number), `platform_template_active(p_key, p_on)`, `platform_template_from_site(p_site, p_slug)` (a clinic page
stripped: galleries dropped, images removed, the clinic's name → `{clinic}`, phone-like numbers removed). Audit:
`platform_audit` `site_template_added/saved/retired/restored`.

Server events (`20270323010300`, **not applied**: DROP CONSTRAINT): one `ad_outcomes` row per submission, kind `contact`,
action_source `website`, event name `sites.meta_event`, event id = the browser's `event_id`; 018 / 023 guards at send.

## Sites more (`20270324010…`)

Consent (T040, `…010000_sites_more_consents`): `site_consent_add(p_org, p_kind, p_label, p_what, p_how)` (sites.edit;
label = initials / first name, no digits; how ∈ paper / whatsapp / verbal / form) → the row; `site_consent_list(p_org)`
(sites.view) → `{consents}`; `site_consent_withdraw(p_org, p_id)` (sites.edit); `site_consent_check(p_org)` (sites.view)
→ `{gaps: [{page, section, type, item, code: consent_missing|consent_unknown}]}` over the drafts; `site_publish_commit`
refuses `consent_missing`. Editor session: `site_editor_more(p_session, p_host, p_action, p_args)` (anon + Worker secret;
same checks as `site_editor_call`) for `consent_list`, `consent_add`.

Hints (`…010100_sites_more_hints`): `site_get(p_org).pages[]` adds `has_booking`, `has_form` (the draft holds that
section); `site_get` and `site_editor_load` add `online_booking: {doctors, instant, request}` (doctors shown online with
periods whose effective online mode at their first branch is not `off`). The app shows "add the Online booking section"
when `online_booking.doctors > 0` and no page has `has_booking`.

AI (`…010200_sites_more_ai`): table `site_ai_usage` (sites.view reads); `site_ai_begin(p_org, p_action, p_kind)`
(sites.edit; locks the site row, refuses `quota_day` / `quota_month` / `ai_off`, records a pending row) →
`{usage_id, model, site, languages, data, quota}`; `site_ai_quota(p_org)` → `{day_used, day_max, month_used, month_max,
left}`; `site_ai_finish(p_usage, p_outcome, p_tokens_in, p_tokens_out, p_note)` (service role). Rows ending in
`error` / `throttled` / `overloaded` do not count. `site_editor_more` adds `ai_begin`, `ai_quota`.

Urgent visit (US10, `…010300` not applied, `…010400`, `…010500`): keys `online_urgent` (false), `online_urgent_item`
(catalog service uuid, null), `online_urgent_cap` (3, 1–50), `online_urgent_hours` (null or `{from, to}` HH:MM). Rule
`_site_urgent_eval(org, doctor, branch, resolved_keys)` → `{item_id, period_id, s, e, fee, left, until}` | null (on, an
active service with a price, today in clinic time, a period with ≥ 15 minutes left, not closed / absent, inside the
hours, fewer than the cap of website urgent visits today); `_site_urgent_today` resolves the keys. `site_booking_options`
`branches[].urgent` and `site_booking_slots.urgent` = `{fee, left, until}` | absent. `site_book` payload `urgent: "1"` →
appointment kind `urgent`, source `website`, today, that period, item = the urgent service (fee charged by the visit's
normal rules), re-checked after the day lock; answer `{…, urgent: true, fee}`; task title "كشف مستعجل من الموقع",
`data.urgent = true`; refusals as usual (`taken` when not offered).

## Caps and alerts (T070 F2)

Platform defaults in `platform_settings.sites`: `submission_cap` 1,000 and `view_cap` 200,000 per site per month, used
where the site's own `submission_cap` / `view_cap` is null. `site_stats_add` checks the sites of each batch and writes one
`platform_audit` row per site, kind (`views` / `submissions`), level and month: `site_cap_80`, `site_cap_100` (detail
`{site_id, subdomain, kind, used, cap, month}`). `platform_sites` adds per site `view_cap`, `views_cap` (effective),
`month_views`, `alerts` (this month's cap rows) and `default_view_cap`. Over the view cap the site stays up; the form and
booking close (site_resolve `form`, and the Worker's own count); raising the cap reopens at the next refresh.
