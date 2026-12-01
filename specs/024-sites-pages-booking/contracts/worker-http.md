# Contract: Worker `synapse-sites`

Route `*.bondxtech.com/*` (wildcard DNS, proxied). Site = the first label of the hostname. The apex, `www` and
reserved names answer 404 without touching KV or R2.

## Visitor

| Route | Answer |
|---|---|
| `GET /`, `GET /<page>/`, `GET /<lang>/…`, `GET /assets/*` | file of the live version from R2; edge cache keyed by version; `Cache-Control: public, max-age=60, s-maxage=86400` for HTML, one year for assets. Unknown path: the site's 404 page. No live version or `taken_down`: a neutral "not available" page (`noindex`) |
| `GET /_preview/<token>/…` | preview files, `noindex`, `no-store`, 404 after 1 hour |
| `GET /_api/state` | `{form: "open" | "closed", turnstile: "<site key>"}` from the KV pointer (no database) |
| `POST /_api/form` | JSON ≤ 4 KB, same-origin (`Origin` = the site), `Content-Type: application/json`. Checks in order: size, origin, honeypot field empty, time since page load ≥ `min_seconds`, Turnstile token (always required), IP limit. Then `sites-public`. Answers `{ok}` or `{ok:false, code}`; 429 for `limited` |

Everything else: 404. `robots.txt` and `sitemap.xml` are generated per version.

## Member (`Authorization: Bearer <member JWT>`; CORS for the app only)

| Route | Does |
|---|---|
| `POST /_admin/preview` `{org_id}` | `site_publish_begin(preview)` → validate → render → `previews/<token>/…` → `{url}` |
| `POST /_admin/publish` `{org_id}` | `site_publish_begin` → validate → render → write every file under `sites/<slug>/<n>/` → `site_publish_commit` → write the KV pointer → `{number, url}` |
| `POST /_admin/rollback` `{org_id, number}` | `site_rollback` → write the KV pointer |
| `POST /_admin/unpublish` `{org_id}` | `site_unpublish` → delete the KV pointer → `{state: "draft", url}` (the site shows the neutral "not available" page; other data centres within about a minute) |

`org_id` here only tells SQL which of the member's clinics is meant; SQL checks the membership and the key.
Errors: `not_allowed` (403), `invalid_site` (422) as `{code, errors: [{path, code}] (≤ 50), detail}` where
`detail` names the first three, e.g. `pages[0].draft.sections[2].content.title.ar too_long`, `version_conflict` (409).

## Bindings and secrets

`SITES` (R2 bucket `synapse-sites`), `SITES_KV` (hostname → live pointer); vars `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable), `ROOT_DOMAIN`,
`TURNSTILE_SITE_KEY`; secrets `SITES_SECRET` (shared with `sites-public`), `TURNSTILE_SECRET`, `IP_SALT`.

## Edge Function `sites-public` (`verify_jwt` off; header `x-sites-secret`)

`POST {action: "resolve" | "form" | "stats", …}` → the three public SQL functions. A wrong secret: 404.
