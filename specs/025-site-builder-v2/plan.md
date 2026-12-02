# Plan 025: Site builder v2

## Architecture

One catalogue drives everything:

```
sites/src/catalog.ts ──► schema2.ts (validateDraftV2)  ──► Worker (save, publish, preview)
        │                    │                          ──► Edge: sites-ai/site_ai.js, platform-admin/site_schema.js
        │                    └─► build_sql.ts ──► sites/sql/builder_v2_generated.sql (node types, layouts, library,
        │                                          templates) ──► migrations 20270401010050_*
        ├─► style.ts / css2.ts / render2.ts (renderer v2) ◄── upgrade.ts (v1 → v2)
        ├─► ai2.ts (AI prompts, cleaning)
        └─► editor (paletteOf, newNode, NODES[type].props)
```

- **Renderer** (`sites/src/render.ts` orchestrates): upgrade v1 pages, render v2 pages (`render2.ts`), compile styles
  (`style.ts`, one `Sheet` per page → `assets/pg*.css`), site.css (`css2.ts`: base, theme tokens, fonts), `ui.js`
  (embeds, tabs, countdown, counters, animations, code height), custom code files (`code.ts`), credit strip.
- **Worker**: serves pages with a per-page CSP from R2 metadata `frames`; code origin `<sub>--code.<root>` serves only
  `_code/` files with strict headers; `/_fonts/`; editor routes for blocks, library, media metadata, storage, code
  preview.
- **SQL**: `_site_draft_check` accepts v1 and v2 (floor: schema, node types, layouts, ids, limits);
  `_site_code_guard` (permission, kill switch, audit); `site_blocks` (org scoped, RLS on `sites.edit`); `site_library`
  (platform rows per vertical); media metadata (`site_media_update`: alt, folder, focal); storage quota functions and
  restrictive storage policy; platform switches.
- **Edge**: `sites-ai` (draft_section, v2 draft_page), `platform-admin` (v2 templates, `allow_custom_code`). Both use
  esbuild bundles built by `sites/build_schema.mjs` (no editor labels, minified).
- **Editor (Phase B)**: Puck removed. Own canvas: the renderer's editor mode (`editorCanvas`) in a same-origin frame at
  the device width; tree operations (`editor/src/tree.ts`), pointer drag session (`dnd.ts`), canvas engine (`engine.ts`:
  incremental section rendering, overlays, hit-testing, inline rich text), panels in React; ES module build with lazy
  chunks (CodeMirror 6, AI, media, theme, pages, settings) served by the Worker from `EDITOR_FILES`. Why not Puck 0.21:
  its canvas renders React components, while the page here is the renderer's HTML string with one generated stylesheet;
  slots and inline text would have meant re-implementing every widget as a React component and keeping two renderers in
  step. dnd-kit is not used either: it does not follow drags into an iframe; one pointer session over the frame does.

## Phases

- **A Foundation** (done): catalogue, schema, upgrade, renderer, SQL, library, templates, AI v2, Worker, compat editor,
  tests, deploy.
- **B Editor UI** (done 2026-12-02): the visual builder of spec § 4 on top of the tree (own canvas, Puck removed).
- **C AI + library**: more library sections per vertical, AI page/section variants, pull colours from logo, saved
  blocks UI, template thumbnails.
- **D Polish**: checks before publish, version history UI, media library (folders, replace everywhere, crop), image
  variants / Cloudflare Image Resizing, dark variant switch, perf budget report.
- **C–D built (2026-12-02)**: pictures are deleted by marking rows (`site_media_delete`, quota freed) and the Worker
  removes R2 objects; size variants are browser-made WebP copies on the same row (no Image Resizing needed); history is
  a per-page ring table (overwrite, never delete); library thumbnails are platform R2 files rendered by Playwright from
  the fixture; the AI gets library designs as structure examples (precomputed text in the bundle, not the library) and
  restyles by node id (styles only). Migrations `20270403010000 … 010400`.

## Risks

- The tree is larger than v1 drafts: draft limit 200 KB; the SQL floor counts nodes.
- Upgrade fidelity: tested on the three v1 templates and the live Elmagd drafts; visual differences are accepted
  (v2 is the new design).
- Custom code: phishing inside the frame remains possible (see spec § 3.9).
- Edge bundles must be rebuilt (`node build_schema.mjs`) whenever the catalogue changes; `test/v2.test.ts` checks the
  generated SQL is in sync, not the bundles.
