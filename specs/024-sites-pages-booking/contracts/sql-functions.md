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
| `site_resolve(p_host)` → jsonb | `{slug, state, live_version, form, langs}` or null. Host must be `<subdomain>.bondxtech.com` |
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
`platform_site_set(p_site, p_patch)` (`form_state`, `submission_cap`, `state`, `subdomain`, `reason`; a state change or
a new subdomain needs a reason of 3+ characters, `reason_required`; restoring a site with no live version puts it back
to `draft`); `platform_site_reserved(p_name, p_on)`. Each writes `site_audit` and `platform_audit`. The console reaches
them through the Edge Function `platform-admin` (`sites_list`, `site_set`, `site_reserved`).

## Phase 3 (outline)

`site_slots(host, doctor, from, to)` (free / full only), `site_code_start(host, phone)`, `site_book(host, payload,
code)`, `site_request_confirm(appointment)`, `site_request_decline(appointment, reason)`, `site_holds_expire()`; holds follow `online_hold_counts`.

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
