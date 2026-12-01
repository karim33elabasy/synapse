# Contract: Worker `synapse-sites`

Site = the first label of the hostname (`<slug>.bondxtech.com`). On `workers.dev` (dev only): `/s/<slug>/…`.
Reserved names answer 404 without touching R2.

## Visitor

| Route | Answer |
|---|---|
| `GET /`, `GET /<page>/`, `GET /en/…`, `GET /assets/*` | file of the live version from R2; edge cache keyed by version; `Cache-Control: public, max-age=60, s-maxage=86400` for HTML, one year for assets. Unknown path: the site's 404 page. No live version or `taken_down`: a neutral "not available" page (`noindex`) |
| `GET /_preview/<token>/…` | preview files, `noindex`, `no-store`, 404 after 1 hour |
| `GET /_api/state` | `{form: "open" | "closed", turnstile: "<site key>" | null}` from the pointer (no database) |
| `POST /_api/form` | JSON ≤ 4 KB, same-origin (`Origin` = the site), `Content-Type: application/json`. Checks in order: size, origin, honeypot field empty, time since page load ≥ `min_seconds`, Turnstile token (when configured), IP limit. Then `sites-public`. Answers `{ok}` or `{ok:false, code}`; 429 for `limited` |

Everything else: 404. `robots.txt` and `sitemap.xml` are generated per version.

## Member (`Authorization: Bearer <member JWT>`; CORS for the app only)

| Route | Does |
|---|---|
| `POST /_admin/preview` `{org_id}` | `site_publish_begin(preview)` → validate → render → `previews/<token>/…` → `{url}` |
| `POST /_admin/publish` `{org_id}` | `site_publish_begin` → validate → render → write every file under `sites/<slug>/<n>/` → `site_publish_commit` → write `_live.json` → `{number, url}` |
| `POST /_admin/rollback` `{org_id, number}` | `site_rollback` → write `_live.json` |

`org_id` here only tells SQL which of the member's clinics is meant; SQL checks the membership and the key.
Errors: `not_allowed` (403), `invalid_site` with the schema errors (422), `version_conflict` (409).

## Bindings and secrets

`SITES` (R2 bucket `synapse-sites`); vars `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable), `ROOT_DOMAIN`,
`TURNSTILE_SITE_KEY`; secrets `SITES_SECRET` (shared with `sites-public`), `TURNSTILE_SECRET`, `IP_SALT`.

## Edge Function `sites-public` (`verify_jwt` off; header `x-sites-secret`)

`POST {action: "resolve" | "form" | "stats", …}` → the three public SQL functions. A wrong secret: 404.
