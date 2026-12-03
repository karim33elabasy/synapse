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
| `GET /_admin/code-check` | `{ok}` or `not_allowed` / `custom_code_off` (403): may this member add custom code (Phase B editor) |
| `GET /_editor/assets/<file>` | the editor's ES module entry, lazy chunks and CSS (`EDITOR_FILES`), session required |
| `POST /_admin/ai` | adds `action: "draft_section"`, `image?`; Phase C: `draft_page` takes `image?` (size + description go to the model, never the bytes) and `action: "restyle_section"` `{mode: style\|mobile, prompt, section}` → `{ok, section, notes, quota}` (styles only; `mobile` writes phone / tablet) |
| `POST /_admin/media/upload-url` | Phase C: `{type: "image/webp", bytes, of: <file>, w: 480\|960\|1600}` signs a size variant `<of 32 hex>-<w>.webp`; its PUT (`…&of=<file>`) records it on the picture (`site_media_variant_add`, quota) |
| `POST /_admin/media/delete`, `DELETE /_admin/media/<file>` | `{files ≤ 100}` → `{deleted: [{file, bytes, keys}], refused: [{file, refs: [{src: draft\|version\|theme\|block, ref, label}]}], missing, storage}`; rows marked deleted (quota freed), the Worker removes the R2 keys; a used picture is refused (DELETE of one: 409 `media_in_use`) |
| `GET\|POST /_admin/media/folders` | `{op: create\|rename\|remove, name, to?}` → `[{name, count}]`; `POST /_admin/media/move` `{files, folder}`; `POST /_admin/media/derive` `{file, from}` (a crop's original) |
| `GET /_admin/history?page=<id>`, `POST /_admin/history` | `{page, kind: auto\|checkpoint, name?}`; list → `{drafts: [{id, kind, name, at, by, bytes}], versions: [{number, at, by, live, has_page}]}` |
| `GET /_admin/history/<id>`, `GET /_admin/versions/<n>?slug=` | a snapshot's draft; a page as published in version n (+ that version's header / footer) |
| `GET /_lib/<key>.webp` | library thumbnail (R2 `platform/library/<key>.webp`, platform files, not in any quota), 1 day cache |

Page responses: CSP `frame-src` = Turnstile + embed hosts used on that page (R2 metadata `frames`) + the code origin
when the page has a code element; `font-src 'self'`.

New refusal codes: `custom_code_off`, `palette_locked`, `quota`.

## SQL (Phase C–D additions, 2026-12-02)

`_site_media_refs(site)` (drafts, versions live + last 20, theme, blocks), `site_media_delete(org, files[])`,
`site_media_folder(org, op, name, to)`, `site_media_move`, `site_media_variant_add`, `site_media_derive`,
`site_media_list` (+ variants, refs, by), `_org_storage_used` (+ variant bytes), `site_publish_extras.media`
(`{file: {w, h, v}}`), `site_draft_history` + `site_history_save/list/get`, `site_version_page`, `site_editor_c`
(the session door for these), `site_library.tags` + `site_library_list` (+ tags, thumb), `site_ai_begin` (kinds
`restyle`, `mobile`; media + `media_info` for every draft_page kind), `_site_draft_check_v2` 60 sections.
Bridge: editor → app `{type: "rollback", number}`; app → editor `{type: "rolled_back", number, url}` /
`{type: "rollback_failed", code}`.

## SQL

`_site_draft_check(draft)` v1 + v2 floor; `_site_code_guard` (permission `sites.custom_code`, switch, audit
`site_custom_code`); `site_block_list/save/delete`; `site_library_list`; `site_media_update`; `org_storage_usage(org)`,
`org_storage_ok(org, bytes)`, `_org_storage_limit/used/check`; `platform_org_set {storage_limit_bytes}`;
`platform_site_set {custom_code, credit_footer, palette_locked, reason}`; `platform_sites` returns the three switches.

## Editor canvas (Phase B)

`editorCanvas(site, pages, data, slug, lang, opts, only?)` (sites/src/render.ts) → `{css, bodyClass, lang, dir, chrome,
header, headerAuto, footer, credit, sections: [{id, html}]}`: the published renderer with `opts.editor` (every node
carries `.i-<id>`; an element / widget with nothing to show, an empty column, row or section keeps a placeholder
`data-ed-ph="<type>"`; custom code is never framed). Never used for a publish or a preview link. The editor saves only
what `validateDraftV2` accepts; its tree operations keep nesting, layouts, unique ids and unique anchors.

## Spec 026 design language (2026-12-03)

- Theme: `sites.theme.pack` ∈ `atelier | clinical | warm | bold | noir` (absent → from `style`: classic → clinical, bold /
  landing → bold), `sites.theme.numerals` ∈ `latn | arab`. Tokens, fonts and the theme stylesheet are compiled into
  `assets/site.css`; body class `th-<pack>`.
- Catalogue: elements `eyebrow`, `callout`; layouts `7-5`, `5-7`, `8-4`, `4-8`; style keys `ff ls tw nums ar mask treat pad
  rule`; section props `surface`, `cover`; widget `variant` props; classes of `CLASSES` (deprecated: `glass glow dots grid
  split carousel`). Field kind `stock` (Unsplash reference `{provider, id, url, author, author_url, source_url, w?, h?, people?}`)
  on `image.stock`, `card.stock`, `offer.stock`, `bg.stock`.
- Pages with a starter photo: R2 metadata `frames` holds `unsplash`; the Worker's page CSP adds `img-src https://images.unsplash.com`
  for that page only. Fonts: `/_fonts/<family>-<ar|la>[-<w>][-italic].woff2`.
- SQL: `site_library.theme`, `site_library.state`, `site_templates.theme_key`, `site_templates.state` (`live | retired`).
