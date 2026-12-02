---
description: "Task list for spec 025: site builder v2"
---

# Tasks: Site builder v2

Format: `[ID] [P?] [tier] Description`. Tiers: **[opus]** architecture / security / SQL / renderer; **[sonnet]**
UI wiring, strings, docs; **[haiku]** lookups and checks. `[x]` = done in Phase A (2026-12-02).

## Phase A: Foundation (done)

- [x] T001 [opus] Catalogue `sites/src/catalog.ts`: node types, groups, icons, labels, props, defaults, limits, style keys, palettes, `paletteOf`, `newNode`
- [x] T002 [opus] Schema v2 `sites/src/schema2.ts` + dispatch in `validateSite` (v1 and v2), theme v2 checks
- [x] T003 [opus] Upgrade v1 → v2 `sites/src/upgrade.ts`
- [x] T004 [opus] Renderer v2: `style.ts`, `css2.ts`, `render2.ts`, `rich.ts`, `links.ts`, `theme.ts`, client `ui.ts`
- [x] T005 [opus] Custom code: `code.ts`, code origin in the Worker, headers, height script, limits
- [x] T006 [opus] Self-hosted fonts in R2 `fonts/`, `/_fonts/` route, CSP `font-src 'self'`
- [x] T007 [opus] Per-page CSP `frame-src` from R2 metadata `frames`
- [x] T008 [opus] SQL core: `_site_draft_check` v1+v2, `_site_code_guard`, `site_blocks`, `site_library`, media metadata (`20270401010000`)
- [x] T009 [opus] Generated SQL from the catalogue (`sites/build_sql.ts`), library + templates seed (`20270401010050`)
- [x] T010 [opus] Storage quota, `platform_org_set {storage_limit_bytes}`, `platform_site_set {custom_code, credit_footer, palette_locked}`, `platform_sites` (`20270401010100`)
- [x] T011 [opus] Permission `sites.custom_code` (`20270401010200`, fixture permissions.json)
- [x] T012 [opus] Restrictive storage policy for bill photos and other buckets (`20270401010300`)
- [x] T013 [opus] Library: 16 sections; templates general / dental / landing_offer re-authored as v2
- [x] T014 [opus] AI v2: `ai2.ts`, `sites-ai` draft_section + v2 draft_page; live smoke fixture
- [x] T015 [sonnet] Editor compat layer: `convert.ts`, `v2fields.tsx`, `config.tsx`, «ابنيلي سكشن» dialog
- [x] T016 [opus] Tests: `sites/test/v2.test.ts`, worker `v2.test.ts`, `test/browser/code_sandbox.mjs`, pgTAP `025_builder_v2.test.sql`
- [x] T017 [opus] Deploy Worker; apply migrations
- [ ] T018 [opus] Deploy Edge Functions `sites-ai` and `platform-admin` from the repo (verify_jwt off on both) — bundles built and committed, deploy pending
- [ ] T019 [haiku] Run the full permission-matrix pgTAP after T018 and the Dart key (Flutter)

## Phase B: Editor UI (built 2026-12-02: own canvas on the renderer's output, React, no Puck)

- [x] T101 [opus] Own canvas: render the page tree with the published renderer, hit-testing by `.i-<id>`, selection model, undo/redo stack on the tree
- [x] T102 [sonnet] Dark left panel with the two-way switch, groups and tiles from `paletteOf()`
- [x] T103 [opus] Drag and drop: ghost, dashed drop targets, insertion line, nesting rules from the catalogue (`bad_nesting` never reachable)
- [x] T104 [sonnet] Top bar: tabs, device switch, autosave note, Publish
- [x] T105 [opus] Inline text editing (rich markup round trip, per language)
- [x] T106 [sonnet] Right panel: props from `NODES[type].props`, Style per breakpoint with override dots and reset
- [x] T107 [sonnet] Layers tree, right-click menu, copy/paste (between pages, ids re-minted), multi-select, shortcuts
- [x] T108 [sonnet] Row layout picker and per-breakpoint stack / reverse / order / hide
- [x] T109 [sonnet] Global header / footer editing on every page (stored on home)
- [x] T110 [sonnet] Page settings dialog (SEO, social image, slug, noindex)
- [ ] T111 [sonnet] Strings in 5 locales for the editor — Arabic and English done (2026-12-02); the other 3 locales pending

## Phase C: AI and library

- [x] T201 [sonnet] Saved blocks UI (`/_admin/blocks`)
- [x] T202 [sonnet] Library browser per vertical with thumbnails (`/_admin/library`)
- [ ] T203 [opus] More library sections (≥ 30) and vertical sets (dental, derma, pediatrics, physio)
- [x] T204 [sonnet] Template picker with thumbnails
- [x] T205 [opus] Pull colours from logo (canvas sampling, contrast check, proposal)
- [x] T206 [opus] AI variants: "another version", rewrite one element, translate a section

## Phase D: Polish

- [x] T301 [opus] Checks before publish: alt, contrast, heading order, SEO, broken links, size budget
- [ ] T302 [sonnet] Media library: folders, search, alt, replace everywhere, usage, crop / focal point, quota meter — done except folders, free crop and delete (no delete route yet: needs `site_media_delete` + `DELETE /_admin/media/<file>`)
- [ ] T303 [opus] Image variants / Cloudflare Image Resizing in `srcset`
- [ ] T304 [sonnet] Version history UI (published versions, restore as draft)
- [ ] T305 [sonnet] Console: credit footer, custom code switch, palette lock, storage limit per clinic
- [ ] T306 [haiku] Perf report per page (bytes before images) — the editor's checks warn at 90 % of 200 KB; no report page yet

## Flutter follow-ups

- [ ] F1 Dart permission key `sites.custom_code` + strings
- [ ] F2 Storage usage meter in Settings (`org_storage_usage`)
- [ ] F3 Bill-photo upload: `quota` message
