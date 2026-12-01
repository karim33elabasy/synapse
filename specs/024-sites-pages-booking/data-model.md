# Data model 024

All new tables: `org_id` + RLS, **not synced**, no member writes except through the functions in
[contracts/sql-functions.md](contracts/sql-functions.md). Phase 1 unless marked.

## sites

| Column | Type | Rule |
|---|---|---|
| id | uuid pk | |
| org_id | uuid → organizations | one live row per org (unique where `deleted_at is null`) |
| subdomain | text | `^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$`, unique among all rows younger than 12 months after removal, not in `site_reserved_names` |
| template_key | text → site_templates | |
| lang / second_lang | text | `ar` / `en`; second may be null |
| theme | jsonb | choices from the fixed set: `palette`, `font`, `corners`; brand colours from `organizations.brand` |
| settings | jsonb | `show_prices` (false), `hidden_items[]`, `hidden_doctors[]`, `whatsapp` (E.164), `phone` |
| state | text | `draft` → `live` ⇄ `taken_down` (platform only) |
| live_version | int null | number of the live `site_versions` row |
| form_state | text | `open`, `closed_cap`, `closed_admin` |
| submission_cap | int null | null = platform default |
| data_hash | text | hash of the data snapshot at last publish (for "behind your clinic data") |
| created_at, updated_at, created_by, deleted_at | | |

## site_pages

`id`, `org_id`, `site_id`, `kind` (`home` / `page` / `landing`), `slug` (`''` for home; `^[a-z0-9-]{1,40}$`; no
health words in slugs made by templates), `title` jsonb `{ar,en}`, `position`, `draft` jsonb (the section list,
[contracts/section-schema.md](contracts/section-schema.md)), `draft_at`, `draft_by`. Unique (`site_id`, `slug`).

## site_versions (immutable)

`id`, `org_id`, `site_id`, `number` (unique per site, 1, 2, 3…), `pages` jsonb (snapshot of every page), `data`
jsonb (the clinic data used), `files` jsonb (paths and sizes), `bytes`, `renderer` (module version), `published_by`,
`published_at`. No update, no delete. The last 20 are listed; older files may be removed from R2 later.

## site_templates (platform)

`key` pk, `name` jsonb, `kind` (`clinic` / `landing`), `vertical` (null = any), `pages` jsonb, `position`,
`is_active`. Readable by any signed-in member; written by migrations (phase 2: "save as template" by the team).
Phase 1 rows: `general`, `dental`, `landing_offer`.

## site_submissions

`id`, `org_id`, `site_id`, `page_slug`, `version`, `answers` jsonb (name, phone, doctor_id, item_id, day, note),
`consent_version`, `source` jsonb (utm_source / medium / campaign / content, fbclid, gclid, ad_id, referrer host),
`contact_id`, `touch_id`, `ip_hash` (salted, cut; cleared after 30 days), `created_at`. Read: `sites.view`.

## site_ip_hits

`site_id`, `ip_hash`, `minute`, `n`: counters for the per-IP limit; rows older than a day are removed by the life
rule (the removal function ships in its own migration).

## site_daily_stats

pk (`site_id`, `page_slug`, `day`); `org_id`, `visits`, `form_opens`, `submissions`, `refused`. Totals only.

## site_page_codes

`code` pk (`SP-XXXXXX`), `org_id`, `site_id`, `page_slug`, `created_at`. Phase 2 adds per-visit rows with `source`
and `expires_at`.

## site_reserved_names (platform)

`name` pk. Seed: `www`, `app`, `api`, `admin`, `mail`, `editor`, `cdn`, `login`, `status`, `sites`, `sites-api`,
`synapse`, `bondx`, `bondxtech`, `support`, `help`, `billing`, `pay`, `secure`, `account`, `docs`, `blog`, `dev`,
`test`, `staging`, plus the offensive-word list.

## site_audit (insert-only)

`id`, `org_id`, `site_id`, `actor_member_id` (null = platform admin), `admin_id`, `action` (`created`,
`template_applied`, `published`, `rolled_back`, `unpublished`, `form_closed_cap`, `form_reopened`, `cap_changed`,
`taken_down`, `restored`, `subdomain_changed`, `settings_changed`), `detail` jsonb (before / after), `at`.

## site_secrets (private, no policies)

`key` pk, `sha256`. Holds the hash of the Worker's shared secret and the IP-hash salt reference.

## platform_settings (existing) — new key `sites`

`{"submission_cap": null, "view_cap": null, "rate_ip_per_min": 5, "rate_ip_per_day": 30, "rate_phone_per_day": 3,
"rate_site_per_hour": 120, "min_seconds": 3, "meta_event": "Contact"}`. Caps are null (no limit) until pricing
decides the numbers.

## Changes to existing objects

| Object | Change | Phase |
|---|---|---|
| `permission_catalogue()`, `role_templates()`, live owner / synapse_team roles | `sites.view`, `sites.edit`, `sites.publish` | 1 |
| `_grow_new_lead(org, name, phone, channel)` | `form` case | 1 |
| `_engine_event_keys()` | `form_filled` | 1 |
| `messages` | `after insert` trigger for page codes | 1 |
| `contacts.source` | new value `form` (no constraint today) | 1 |
| `booking_policy_settings` whitelist / resolver / setter | `online_*` keys incl. `online_request_hold`, `online_hold_max`, `online_hold_expire_min` | 3 |
| `appointments` | `source = website`; status `requested` (if missing); hold expiry job | 3 |
| `catalog_items`, `doctors` | "shown online" flag (synced: sync-config + local schema) | 3 |
| permissions | `booking.online_settings` | 3 |

## Phase 2–4 entities (outline)

`site_images` (+ `site_consents`), `site_variants`, `site_qr_codes`, `site_ai_usage`, `site_editor_links` (one-time
links), `site_pixels`; phase 3 `site_phone_codes` (hashes, 10 minutes); phase 4 `site_domains`.

## State

```
site:   draft ──publish──► live ──takedown (platform)──► taken_down ──restore──► live
form:   open ──cap reached──► closed_cap ──reopen (platform)──► open ;  open ⇄ closed_admin (platform)
request (phase 3): requested ──confirm──► booked ; ──decline / expiry──► freed (lead and task stay)
```
