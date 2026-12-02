# Contract: builder v2 additions (spec 025)

Extends `section-schema.md`, `worker-http.md` and `sql-functions.md`. Source of truth for types: `sites/src/catalog.ts`.

## Draft

- v1: `{sections: Section[]}` (unchanged, still accepted).
- v2: `{schema: 2, sections: Node[], page?: PageSettings, header?: Node, footer?: Node}`; `header` / `footer` only on
  the home page. Node `{id: /^[a-z0-9]{1,12}$/, type, props?, style?, children?}`. Errors use the v1 shape
  `{path, code}`; new codes: `empty_section`, `bad_nesting`, `bad_layout`, `too_many_nodes`, `duplicate_id`,
  `duplicate_anchor`, `alt_missing`, `not_allowed` (code element without permission / switch), `too_large`.

## Worker HTTP

| Route | Notes |
|---|---|
| `GET https://<sub>--code.<root>/<version>/<page>-<node>.html` | custom code file from R2 `_code/`; headers: CSP `sandbox allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox; frame-ancestors https://<sub>.<root>`, `X-Robots-Tag: noindex`, `Referrer-Policy: no-referrer`, `X-Content-Type-Options: nosniff`, CORP; unknown label / file → 404 |
| `GET /_code/*` on the site | 404 (code is only served from the code origin) |
| `GET /_fonts/<file>.woff2` | self-hosted fonts, immutable |
| `GET /_admin/blocks`, `POST /_admin/blocks`, `DELETE /_admin/blocks/<id>` | saved blocks (cookie + `x-csrf`) |
| `GET /_admin/library` | platform library rows for the site's vertical |
| `PATCH /_admin/media/<file>` | `{alt?, folder?, focal?}` |
| `GET /_admin/storage` | `org_storage_usage` by kind, limit |
| `POST /_admin/code-preview` | `{html, css, js}` → `{url}` on the code origin, 1 hour, `sites.custom_code` required |
| `POST /_admin/ai` | adds `action: "draft_section"`, `image?` |

Page responses: CSP `frame-src` = Turnstile + embed hosts used on that page (R2 metadata `frames`) + the code origin
when the page has a code element; `font-src 'self'`.

New refusal codes: `custom_code_off`, `palette_locked`, `quota`.

## SQL

`_site_draft_check(draft)` v1 + v2 floor; `_site_code_guard` (permission `sites.custom_code`, switch, audit
`site_custom_code`); `site_block_list/save/delete`; `site_library_list`; `site_media_update`; `org_storage_usage(org)`,
`org_storage_ok(org, bytes)`, `_org_storage_limit/used/check`; `platform_org_set {storage_limit_bytes}`;
`platform_site_set {custom_code, credit_footer, palette_locked, reason}`; `platform_sites` returns the three switches.
