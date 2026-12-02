# Spec 025: Site builder v2 (clinic websites)

**Status**: Phase A (foundation) built and live on the Worker and the database (2026-12-02). Phase B (the visual editor) built
and deployed with the Worker (2026-12-02; see § 4 and tasks.md). Phases C–D (2026-12-02): picture library complete
(delete, folders, crop / rotate, size variants and `srcset`), 50 library designs with thumbnails and 9 page
templates, version history, in-place editing of list texts, 60 sections, AI page / restyle / phone version (sites-ai
redeploy pending). Open: T111 other locales, T305 console, T306 report page.
**Builds on**: spec 024 (sites, pages, booking, forms, AI, editor v1, Worker, R2, publish pipeline).
**Owner decisions encoded**: tree model, two palettes, every v1 section survives as a widget, typed styles per
breakpoint, AI builds trees only, custom code in a separate sandboxed origin, credit footer, brand palette, 100 MB quota.

## 1. Why

v1 pages are a list of fixed sections with a few switches. Clinics ask for "a section like this one" and get "pick one
of eleven". v2 makes the page a free tree of rows, columns and elements that a non-technical owner can build by
dragging, while the platform keeps what v1 guaranteed: valid, fast, safe, bilingual pages with clinic data that is
always current (doctors, services, hours, booking).

## 2. Users and stories

- **US1 Owner builds a page** (P1): drags a section, splits it into columns, drops a heading, text, picture, button;
  sees it on desktop / tablet / phone; publishes.
- **US2 Owner uses clinic widgets** (P1): doctors, services, hours, branches, booking, WhatsApp, forms, FAQ, offers
  read live clinic data; the owner chooses which and how they look, never retypes them.
- **US3 Existing sites keep working** (P1): every v1 draft opens in the v2 editor as an equivalent tree; the published
  v1 version keeps serving until the owner republishes.
- **US4 Library and templates** (P1): ready sections per vertical and three starter templates, re-authored as v2 trees.
- **US5 «ابنيلي سكشن»** (P2): the owner describes a section in Egyptian Arabic (optionally picks a picture); the AI
  answers with a v2 section tree that passes the same validator as a hand-built one.
- **US6 Brand** (P2): one palette per clinic (tokens, swatches, tonal scale, readable ink, dark variant), fonts,
  buttons, logo, favicon; the platform can set and lock it.
- **US7 Custom code** (P2): an owner with `sites.custom_code` adds an HTML/CSS/JS box that runs in a sandboxed frame
  on a separate origin.
- **US8 Media library** (P2): folders, search, alt text, replace everywhere, usage, crop / focal point, quota.
- **US9 Saved blocks, global header/footer, page settings, version history** (P3).
- **US10 Checks before publish** (P3): accessibility (alt, contrast, heading order), SEO, size budget, broken links.

## 3. The model

### 3.1 Tree

`Page → Section → Row → Column → Element | Widget`. Node: `{id, type, props?, style?, children?}`.

- `id`: `^[a-z0-9]{1,12}$`, unique per page (the renderer's class `.i-<id>` and anchors depend on it).
- A **section** holds rows only (never empty); a **row** has `props.layout` (`1`, `1-1`, `1-1-1`, `1-1-1-1`, `2-1`,
  `1-2`, `3-1`, `1-3`, `1-2-1`) and exactly as many **columns**; a column holds items (elements / widgets).
- Rows stack on phone by default (tablet keeps 2 columns, 3+ wrap); per breakpoint the owner can set `stack`,
  `reverse`, `order` and `hide`.
- Limits (`LIMITS` in `sites/src/catalog.ts`): 60 sections (40 until 2026-12-02; raised after a measurement), 12 rows / section, 30 items / column, 800 nodes / page,
  200 KB draft, 200 KB rendered page before images.
- Draft: `{schema: 2, sections, page?, header?, footer?}`. `header` / `footer` live only on the home page and are the
  site's global chrome. `page` holds page settings (SEO title, description, social image, noindex).

### 3.2 Catalogue (single source: `sites/src/catalog.ts`)

Every node type has: kind (structure / element / widget), palette (`build` or `clinic`), group, line-icon name, short
ar + en label, typed props (`Field2`), defaults (the node created on drop), the clinic data it reads, its v1 origin,
whether it needs a script, frame hosts, consents, and whether the AI may emit it.

- **أدوات البناء (build)**: basic: heading, text, button, buttons, icon, divider, spacer, list, quote, badge;
  structure: section, row, column; media: image, gallery, slideshow, video, logo, logos, map;
  interactive: accordion, tabs, counter, countdown, card, social, menu; advanced: code (custom code).
- **ويدجتس العيادة (clinic)**: clinic: services, doctors, doctor, specialties, hours, branches, stats, insurance;
  actions: booking, form, whatsapp, call, contact, qr; trust: testimonials, before_after, faq, offer;
  site: header, footer, lang_switch.

### 3.3 Style

`style = {desktop?, tablet?, phone?, anim?, delay?, cls?, sticky?}`; desktop first, tablet and phone override only what
they set. Typed keys only (`STYLE_KEYS`): spacing (`pt pb ps pe mt mb gap` on a fixed scale), width (`w maxw minh
minvh`), alignment (`align valign`), row behaviour (`stack reverse order cols hide`), typography (`fs fw lh color`),
background (`bg`: colour token / swatch / hex, gradient, R2 image `/media/...` with focal point and overlay), border
(`bw bc bs`), radius `r`, shadow `sh`. Animations from a fixed list, `cls` from a fixed class list, `sticky` for the
header. No raw CSS anywhere in the tree. The renderer compiles styles to `.i-<id>` rules in one stylesheet per page,
with `(max-width:1023.98px)` tablet and `(max-width:639.98px)` phone media queries. No inline styles.

### 3.4 Texts and links

Texts are per language (`{ar, en, ...}`). Rich text: bold, italic, underline, links, lists and `{accent:...}` spans,
parsed by the renderer (never HTML). Links: `https:`, `tel:`, `mailto:`, `/slug#anchor`, `#anchor`, and actions
`@book @call @whatsapp @map`. RTL / LTR from the language; logical CSS properties throughout.

### 3.5 Theme and brand palette

Tokens: primary, accent, bg, surface, text, muted, success, danger + up to 6 named swatches; tonal scale 50–900 plus
hover / pressed / dark for primary and accent; readable ink computed for every coloured background (WCAG check, with an
auto-fix suggestion in the editor); light and dark variants. Fonts: Cairo, Tajawal, IBM Plex Sans Arabic, Almarai,
self-hosted (`/_fonts/`, OFL, `font-src 'self'`). Buttons: shape and style presets. The palette is site level; the
platform can set it and lock it (`palette_locked` → theme saves refused with `palette_locked`). "Pull colours from
logo" is editor-side (Phase B): sample the logo in a canvas, propose primary / accent, run the contrast check.

### 3.6 Upgrade v1 → v2

`upgradeDraft` (sites/src/upgrade.ts) turns each v1 section into an equivalent v2 section: hero → heading, rich text,
buttons, background; text → heading + rich; clinic sections → their widget with v1 content and default titles; v1
footer → site footer; a header is added. It is pure, deterministic, and runs in the editor on open and in the
renderer when a v1 draft is published. Published v1 versions are never touched.

### 3.7 Rendering

Semantic HTML (`header`, `main`, `section`, `footer`, heading order kept), generated classes, lazy images with
`srcset` (pre-sized variants; Cloudflare Image Resizing when enabled), click-to-load embeds (YouTube no-cookie, Vimeo,
Google Maps) built by `ui.js` in sandboxed frames, per-page CSP whose `frame-src` lists only the embed hosts that page
uses (stored per file in R2 metadata `frames`). `previewSections` / `previewPage` stay for the editor.

### 3.8 AI («ابنيلي سكشن», v2 pages)

`sites-ai` actions `draft_section` and `draft_page` answer v2 trees. The model gets the catalogue of AI types only
(no code, no form, no embed hosts), Egyptian Arabic, no medical guarantees or prices that are not in the clinic data.
The server cleans the answer (types, props, links to actions/anchors only, styles key by key, owner pictures only,
contrast guard) and validates it with `validateSite`; quotas as spec 024 (a section counts as `draft_page` kind
`section`). The AI never emits raw HTML / CSS / JS and never emits the custom code element.

### 3.9 Custom code element

- Element `code` in build › advanced «كود مخصص / Custom code»: `title`, `html`, `css`, `js`, height `auto` or fixed per
  breakpoint. Library preset `code_full` (full-width section).
- Never inlined. The page has `<iframe sandbox="allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox"
  loading="lazy" referrerpolicy="no-referrer" title="...">` (no `allow-same-origin`, no top navigation) pointing at
  `https://<sub>--code.<root>/<version>/<page>-<node>.html`, a static file written to R2 under the published version.
- Code origin headers: CSP with `sandbox allow-scripts allow-forms allow-popups ...` and `frame-ancestors` the site,
  `X-Robots-Tag: noindex`, `Cross-Origin-Resource-Policy: cross-origin` scoped by frame-ancestors, `Referrer-Policy:
  no-referrer`, nosniff. The parent page lists the code origin in `frame-src` only on pages that use the element.
- Auto height: a tiny injected script posts `{syn:"h", h}`; the parent accepts it only from that iframe's window and
  clamps to 4000 px.
- Limits: 60 KB per element (html + css + js), 5 per page, no NUL. Same takedown / unpublish / cap rules as the site;
  the element is listed in the site Report.
- Permission `sites.custom_code` (owner yes, everyone else no) is checked when a page containing a code element is
  saved (`_site_code_guard`), whether the code changed or not. Platform kill switch `platform_site_set {custom_code:
  on|off}` (default on); off → saves with code refused (`custom_code_off`) and the renderer drops code elements. An
  audit row is written when code is saved or changed (who, page, node, sizes; never the code). Team templates may
  contain code only when the platform enables it (`allow_custom_code` in platform-admin).
- Threat notes: the code runs in an opaque origin, cannot read the clinic page, cookies, storage or navigate the top
  page (tested in a real browser). Remaining risk: phishing or misleading content inside the frame (a fake login form)
  and outbound requests to any host from the frame. Mitigations: permission only for owners, audit, kill switch,
  takedown, report link, noindex on the code origin. See `specs/024-sites-pages-booking/security-review.md` § 025.

### 3.10 Platform credit footer

A strip "Powered by SYNAPSE · BondX Tech" / «يعمل بـ SYNAPSE · BondX Tech» linking to `https://bondxtech.com`
(`rel="noopener"`), subtle, injected by the renderer after the site footer, outside the tree (the owner cannot edit or
remove it). Only the platform admin can set `platform_site_set {credit_footer: on|light|off}` (default on), audited
with a reason; shown in the console's site row.

### 3.11 Storage quota

Hard 100 MB per clinic across site media, bill photos, brand files and other uploads. `org_storage_usage(org)` reports
by kind; the limit lives in `platform_settings` (`storage.limit_bytes = 104857600`) with a per-clinic override only via
`platform_org_set {storage_limit_bytes}` (audited). Enforced on the Worker's signed upload (before issuing the URL and
at finalize) and on the bill-photo path (restrictive storage policy). Refusal code `quota`. Usage shown in the editor
media library, the app (Settings) and the console. Rate limits are out of scope.

## 4. Editor UI direction (Phase B)

Weebly-style (references in the 025 scratch folder `builder-refs/ref1…ref4`):

- **Left panel, dark**, with a two-way segmented switch «أدوات البناء | ويدجتس العيادة». Groups with small uppercase
  headings (BASIC, STRUCTURE, MEDIA, INTERACTIVE, ADVANCED / CLINIC, ACTIONS, TRUST, SITE) and a 2-column grid of square
  tiles (line icon above a short label). `paletteOf()` in catalog.ts gives groups and tiles in order.
- **Drag** a tile → a blue ghost follows the cursor; drop targets show dashed outlines and a blue insertion line; the
  node created is `newNode(type)`.
- **Top bar**, slim: Build / Pages / Theme / Settings tabs, device switch (desktop 1280 / tablet 768 / phone 390),
  autosave note, and Publish as the one strong button.
- **Canvas**: the real white page (renderer output), outlines only on hover and selection, text edited in place, drag
  handles, right-click menu (copy, paste, duplicate, delete, save as block, move up/down), multi-select, shortcuts
  (Ctrl+C/V/D/Z/Y, Delete, arrows), layers tree, undo / redo, template picker with thumbnails.
- **Right panel**: the selected node's content, then Style per breakpoint (the device switch picks which breakpoint is
  edited; overridden values show a dot and a reset).

Built (Phase B, 2026-12-02): the canvas is the renderer's own output in a same-origin frame at the device's width
(`editorCanvas`, editor mode: `.i-<id>` on every node, placeholders for empty nodes), with a pointer-driven drag session
(blue ghost, insertion line or dashed zone computed from the real layout, drop near a section's edge = new section) and
the tree rules in `sites/editor/src/tree.ts`. In the Arabic interface the whole layout is mirrored (the dark panel on the
right, the inspector on the left). The inspector column is always reserved (no layout jump): without a selection it shows
the checks before publish. A page holds at most 40 sections (`LIMITS.sections`), so "a 60-section page" is out of range;
40 sections render in about 10 ms, one changed section in about 2 ms.

## 5. Non-functional

- Performance: < 200 KB per page before images (HTML + CSS + JS); images lazy with srcset; fonts self-hosted, subset,
  `font-display: swap`; one CSS file per page plus shared site.css.
- Accessibility: alt required on images (decorative is an explicit choice), contrast checked, heading order checked,
  focus visible, reduced motion respected by animations.
- SEO: title / description per page, social image, canonical, sitemap, noindex per page, structured data from clinic
  data (spec 024).
- Security: no HTML / CSS / JS from owners or the AI in the page; every text escaped; links checked; embeds and code
  sandboxed; validator in TypeScript (Worker, Edge) and the floor in SQL from the same catalogue.

## 6. Out of scope

Rate limits on storage; e-commerce; blog; member areas; custom domains beyond spec 024.

## 7. Flutter follow-ups (not in this repo slice)

Dart permission key `sites.custom_code` + strings (root `test/core/auth/permission_matrix_test.dart` fails until it is
added); storage usage meter in Settings; bill-photo `quota` message; console UI for `credit_footer`, `custom_code`,
palette lock and `storage_limit_bytes`.
