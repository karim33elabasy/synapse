# sites (spec 024)

Section library, renderer and form script (`src/`), and the Cloudflare Worker `synapse-sites` (`worker/`) that serves
`*.bondxtech.com`. Contracts: `specs/024-sites-pages-booking/contracts/`.

## Cloudflare resources

| Resource | Name |
|---|---|
| Worker | `synapse-sites`, route `*.bondxtech.com/*` (no `workers.dev`) |
| Route without Worker | `www.bondxtech.com/*` (keeps `www` on the Pages project; the apex is not matched) |
| DNS | proxied wildcard `AAAA * → 100::` |
| R2 | bucket `synapse-sites` (`sites/<slug>/<n>/…`, `previews/<token>/…`, lifecycle: previews deleted after 1 day) |
| KV | namespace `SITES_KV` (`site:<slug>` → live pointer `{v, state, form, langs, at}`) |
| Turnstile | widget `synapse-sites` (site key in `wrangler.toml`) |
| Rate limit | binding `FORM_LIMIT` (5 per minute per IP on `/_api/form`) |

## Deploy

```sh
cd sites && npm ci
npm run test:worker                       # guards (Node 22)
CLOUDFLARE_API_TOKEN=… npm run deploy     # wrangler deploy from worker/
```

Secrets (once, or to rotate; generate on the machine, never write them to a file):

- `SITES_SECRET`: random 32 bytes hex, `wrangler secret put SITES_SECRET`; store its SHA-256 hex in
  `public.site_secrets` key `worker` (docs/SUPABASE.md). `sites-public` refuses the Worker until both match.
- `IP_SALT`: random 32 bytes hex.
- `TURNSTILE_SECRET`: the secret of widget `synapse-sites` (Cloudflare API `GET …/challenges/widgets/<sitekey>`),
  piped straight into `wrangler secret put`.

## Routes for the app (`/_admin/*`)

`POST https://<subdomain>.bondxtech.com/_admin/{preview|publish|rollback|unpublish}` with `Authorization: Bearer <member
JWT>` and JSON `{org_id}` (`rollback` also `number`). Answers: preview `{url, expires_in}`, publish and rollback
`{number, url}`, unpublish `{state: "draft", url}` (the KV pointer is deleted; the versions stay); errors `{code}`:
`unauthorized` 401, `not_allowed` 403, `needs_site` / `not_found` 404,
`version_conflict` 409, `invalid_site` 422 (+ `errors: [{path, code}]` and a short `detail`), `invalid_value` 400/422. Browser origins must be listed in
`ADMIN_ORIGINS`; the desktop app sends no `Origin`.

## The platform's controls (admin console › Sites)

Take down / restore (reason required), close or reopen the form, the monthly cap, a new subdomain and reserved names,
through `platform-admin` (`sites_list`, `site_set`, `site_reserved`) over `platform_site_set` /
`platform_site_reserved`. The Worker learns a change from `site_resolve` within about a minute (no purge needed). A new
subdomain serves nothing until the clinic publishes again: the live version's files sit under `sites/<old>/<n>/`.
