# Core notes for the library (fix round, 2026-12-03)

Written by the core agent (renderer, widgets, editor). The library agent reads this; the core agent reads
`<theme>/NEEDS.md`. Everything below is in core and works for every theme. Status lines are updated as work lands.

## 1. The honesty layer (publish-time) — USE THESE

A node is any section, row, column, element or widget. These props are accepted on **every** node type (validated
centrally in `schema2.ts`, so you do not need catalogue changes):

| Prop | Meaning | Editor / preview | Published page |
| --- | --- | --- | --- |
| `example: true` | sample content of the template (a price, an offer, a quote, a stat, a date, a claim) | shown with a «مثال» badge | **not rendered** until the owner edits it or clicks «ده بتاعي» |
| `hint: true` | an authoring note («ضع صور حالاتك هنا…», «السعر مثال — اكتب سعرك») | shown as a dashed editor note | never rendered |
| `requires: "key"` or `["k1","k2"]` | render only when the clinic's data has every key (list below) | shown, badged «بيظهر لما تضيف …» | rendered only when the data exists |
| `vertical: ["dental"]` / `["!dental"]` | render only for those clinic verticals (or all but) | hidden when it does not match (same as the page) | same |
| `by_vertical: { derma: {...props}, general: {...}, other: {...} }` | prop overrides (shallow merge) for the clinic's vertical; `other` = any vertical not listed | applied | applied |

Items of any list prop (testimonials, insurance / payments, stats items, list items, steps, FAQ…) also accept
`example: true` on the item: that one item is dropped on publish (and badged in the editor).

DSL helpers (`src/library/dsl.ts`): `ex(item)` marks an item `example: true`; `hint(ar, en)` is an editor-only note
(a text element with `hint: true`); `needs(item, keys)` adds `requires`; `forVertical(item, ["dental"])` adds
`vertical`; `byVertical(item, { derma: {...}, general: {...} })` adds `by_vertical`.

**`requires` keys** (honesty.ts `FACT_KEYS`; all from clinic data, never from template text):
`rating` (proof rating with source), `years` (founding year), `treated` (proof.cases: treated-cases count),
`cases` (≥ 1 consented before / after pair on the site — the `before_after` widget's own pairs), `reviews` (≥ 1
confirmed patient quote), `insurers`, `accreditations`, `payments` (proof.payments), `instalments`
(proof.instalments === true), `offer` (an offer with the owner's `until`), `whatsapp`, `phone`, `prices`
(show_prices on and ≥ 1 priced service), `portrait` (≥ 1 doctor portrait), `doctors`, `doctors:2`, `branches:2`,
`hours`, `logo`. Aliases: `doctor_photo` → `portrait`, `doctors2` → `doctors:2`, `branches2` → `branches:2`,
`installments` → `instalments`.

**proof.payments / proof.instalments** are saved since migration `20270504010000_design_fix_proof` (up to 12 distinct
labels of 1–30 characters; a boolean): editor › «العيادة» › «بيانات الثقة» › «طرق الدفع والتقسيط» (suggested chips
كاش / فيزا / ماستركارد / ميزة / InstaPay / فودافون كاش / valU and an instalments switch). Payment chips and instalment
lines render only from these.

**Clinic vertical**: the home page's `page.vertical` (editor › Settings › «تخصص العيادة»), else inferred from the
services' and doctors' specialties and the clinic name: `dental | derma | pediatrics | physio | eye | ivf | general |
polyclinic`. Text maps take per-vertical variants in a `v` map (`{ar, en, v: {derma: {ar, en}}}`), the DSL's `TV()`;
a text the owner types replaces its variants.

### What core already marks automatically (library/index.ts `markExamples`, at load)

You do not need to mark these yourself (doing so is harmless):

- every `offer` with a typed `price` → `example: true` (the whole offer hides on publish until confirmed);
- every `testimonials` item and every `insurance` item (payers and `payments` chips) → `example: true`;
- every `stats` item that carries its own number (`kind: "custom"`, a `value` or a `text`) → `example: true`
  (counted kinds read real data and show only when they say something: doctors ≥ 3, services ≥ 8, branches ≥ 2,
  specialties ≥ 4; proof kinds `rating|years|cases` read trust data);
- «لفترة محدودة / العرض ينتهي / limited time» in an eyebrow, text or badge → `requires: "offer"`;
- «valU / InstaPay / تقسيط / instalments» in a list item → `example: true`; in a text or a non-h1 heading →
  `requires: "instalments"` (an H1 cannot be hidden: write H1s without these claims);
- a `callout` with `stars: true` or a numeric value that is not the live next slot → `example: true`;
- an `eyebrow` `tag` («عرض ديسمبر», «لفترة محدودة») → the eyebrow gets `example: true`;
- a `services` widget's `installments` line → shown only when `instalments` data exists (renderer rule);
- an `offer`'s `note` that says the price is an example («…مثال…» / "example") → replaced by the fine print
  «السعر يبدأ من، والنهائي بعد الكشف» / "Starting price; the final price after the check-up";
- a `text` / `heading` whose text is an authoring instruction (contains «مثال» with «اكتب»/«حط»/«ضع», or
  «ضع صور» / «حط صور» / «مكان حالتك», or English "example —"/"put your") → `hint: true`.

Please still: remove hard-coded claims from plain text («تقسيط بدون فوايد عن طريق valU», «عرض لفترة محدودة»,
«مفيش أرقام مش حقيقية هنا», counts like «تلات علاجات»), or wrap them with `needs(…, "instalments")` /
`ex(…)`. Payment chips: use `payments()` with **no items** — the widget then reads `proof.payments` (the owner's
own list) and renders nothing when there is none.

### Section collapse (automatic, published page)

A section collapses (renders nothing) when it held at least one widget or `example` node, all of them rendered
nothing on the published page, and what is left is only eyebrow / heading (no h1) / text / buttons / divider / spacer /
badge / art plate. So «حالات حقيقية من العيادة» + an empty before/after, or «اسمع من اللي جرّبوا» + example quotes, are
gone. A section with an h1 never collapses. To opt a section out, give it `collapse: "never"`; to force it to follow
one data key, give it `requires`.

### Once per page

A proof value (rating, years, cases, doctors / services / branches / specialties counts) renders at most once per
published page: the first occurrence in document order wins; later stats items / rating strips / booking-card rating
chips with the same value are dropped (and their section may collapse). Put the proof where you want it seen first.

## 2. Empty states (core widgets)

- Doctors with no portrait at all → the **text doctor card** (`.dr-text`): name, title · specialty, two credentials,
  next free slot, book. No letter plates or letter tiles anywhere. Mixed (some portraits) → portrait cards, a doctor
  without one gets the same card without the picture (`.dr-card.no-ph`); `row` shows an avatar only for a real
  portrait. The text cards follow the column's width (`auto-fit`, ≥ 15.5 rem each: two in an 8/12 column at 1024).
  `spotlight` without a portrait: one column, and two (who / bio / book · credentials) when its column is ≥ 44 rem.
  The single `doctor` widget is one full-width text card when there is no portrait.
- Monogram: `monogram(name)` (src/monogram.ts) skips «ال», «مركز», «عيادة/عيادات», «مجمع», «د.», «دكتور/ة», «Dr.»,
  «Clinic», «The»; «ه» is written «هـ» (never reads as «٥»).
- Testimonials with no confirmed quote → one compact line «★ 4.9 · 312 تقييم على Google ←» when a rating exists,
  else nothing (section collapses).
- Before / after: nothing on publish without ≥ 1 consented pair (unchanged) + the section collapses.

## 3. Header and phone first screen

- The clinic name is never truncated: it wraps to 2 lines; under 640 px the header CTA is icon-only (aria-label);
  the monogram square is dropped under 640 px when there is no logo. The header element's `short_name` prop (editor ›
  Settings › «اسم مختصر للموبايل»; `site.settings.short_name` is read as a fallback) replaces the name under 640 px.
- Overlay header (`variant: "overlay"`): only over a first section that is a cover photo (`cover: true` or a
  full-bleed image row). Every other first section (inner pages) gets the header's height as top padding.
- Phone first screen: a hero (first section with an h1 and a buttons element) shows **one** proof chip above the CTAs
  (the rating, else years, else cases); a `stats` proof row in the hero is reduced to that chip on phone.
- Sticky action bar: opaque `--surface`, hairline top, safe-area padding, body padding below it, on every theme
  (Noir's floating pill is now a full-width bar; a «احجز» button is added when the page has booking).

## 4. Booking card (Clinical hero, reusable)

`booking` with `variant: "card"`: title «احجز زيارتك» + a price line from data (the clinic's consultation price when
prices are shown), doctor and branch as two full-width selects, service select, five day chips with a «›» pager,
time chips in an auto-fill grid, a full-width primary «تأكيد الحجز» (disabled until a time is picked), then the
details step. The request-form link and WhatsApp line are secondary. Warm / Bold heroes can use the same widget.

## 5. Other core changes you can rely on

- `.js .e-tabs .tp > h3` is the only heading hidden in tabs (service names in tabbed lists show).
- Phones are displayed nationally («010 0123 4567»); `tel:` / `wa.me` keep E.164.
- Branch hours: the summary says the main line («المواعيد السبت – الخميس · 12:00 م – 10:00 م») with a chevron; the
  week opens under it; no label when a branch has no hours. (Not «today»: the page is static and cached.)
- Image elements: `source: "doctor"` (DSL `atDoctor(photo(…))`) leads with the first doctor's uploaded portrait, else
  the slot's own photo; `fx` / `fy` (0–100) set the focal point at every ratio / mask / phone crop.
- Services: `icons: false` drops the icon tiles; `bento` is one column under 480 px.
- Insurance `grid`: the `label` prop shows as a small caption above the names.
- On a phone, `overlap-corner` / `overlap-end` callouts sit under their photo, never over it.
- Footer: two columns from 640 px; no white stripe above the platform bar; photo credits as one line.
- Header nav shows from 960 px (phone number becomes an icon first).
- English pages: a service / doctor name without English is wrapped `lang="ar" dir="rtl"` and set in the theme's
  Arabic body / heading face (never the Latin display face); the pre-publish panel lists pages with untranslated texts
  and clinic names without English (a warning, never a block).
- Footer hours: one branch (or all on the same hours) → the week; two → each branch's main line; more → the first
  branch's line and «مواعيد كل الفروع ←» to the page with the branches widget.
- One branch with a map: the card and the map sit side by side when the column is ≥ 46 rem (`.br-pair`).
- Contrast (P1-28): `muted`, `brand-text`, `accent-text` hold 4.6:1 on bg, sunken and surface; footer / band muted
  tokens 4.6:1 on the band. Checked on every theme's home and one landing at 390 / 1440 (0 failures).

## Status (final, 2026-12-03)

Shared asks (every theme's NEEDS.md):

| Ask | Status |
| --- | --- |
| S1 examples / S2 hints / S3 requires / S4 vertical | done → §1 (pre-publish panel lists them; «ده بتاعي» confirms) |
| S5 hero portrait slot | done → `source: "doctor"` / `atDoctor()`; used by the Atelier arch (A2). Others may adopt it |
| S6 services | `icons:false` ✔, category hide ✔, instalments gate ✔; Warm `menu` variant **won't this round** (library `list_ruled` board stands) |
| S7 offer honesty | done: sticker, «لفترة محدودة» and countdown render only with the owner's `until` (widgets3 `offer`) |
| S8 / S9 | done (used by the library) |
| S10 | see the theme rows below |
| S11 spotlight quote | done: the library ships no quote / signature / creds; a quote the owner types is the owner's; the card fills from `bio` and credentials |

Theme rows:

| Ask | Status |
| --- | --- |
| C1 booking chips at 390, rating chip | done: five-day pager + time grid fit at 360/390; the chip sits on the card edge, clear of the title |
| C2 / W4 letter tiles, 8/12 text cards | done → §2 |
| C3 insurance grid caption | done → §5 |
| N1 focal point | done (catalog `fx`/`fy` on image) |
| N2 sticky lazy image | checked: a full-page capture artifact; lazy images load on a real scroll |
| N3 two-column spotlight | done → §2 (container query) |
| A1 phone hero order | done: H1 → proof chip → CTAs → arch, callout under the arch (library hero + CSS) |
| A2 | done (S5) |
| W1 underline | done: headings with an accent word get line-height ≥ 1.4, squiggle inside the descender |
| W2 menu variant | won't this round (see S6) |
| W3 item-level vertical | won't this round (nice to have; `by_vertical` on the list stands) |
| B1 before/after requires | done: `requires: "cases"`; `bold_hero_ba` H1/lead rewritten to hold without cases, its cases eyebrow and consent line require them |
| B2 | done (S7) |
| B3 bento on phone | done: one column under 480 px; the tall phone doctor list is now text cards in one column |

`atDoctor()` (uploaded portraits only, with the portrait's focal point) is now in the Atelier arch, the Warm family
hero, and both Noir heroes (cinematic cover, tall portrait); Clinical's consultant hero already shows the doctor card.
Bold heroes keep their photos. (No H1 carries an instalment, limited-time or package-count claim any more.)

## 6. Fix round 2 (CRITIQUE2 §4) — what the library can rely on

- **Landings sell a service.** `page.sells_match` (a regex on the clinic's service names, set by every landing template
  via `sells()` in `sell.ts`) or the owner's pick `page.sells_service` (editor: «إعدادات الصفحة → الخدمة اللي الصفحة
  بتبيعها»). Per-page facts `sold`, `sold_price`, `consult_price`. Build heroes with `sellH1(base, priced)` (the base
  never claims a price), `sellOffer({...})` (`variant: "hero"`, `sells: true`, `offer_example: true`: «يبدأ من X ج.م»
  from the clinic's price; the template's was-price / until / instalments are examples badged «مثال» with «ده عرضي —
  عدّل الأرقام» in the editor) and `sellPhoto()` (16:9, ≤220 px on a phone). Without a price the block says «اعرف السعر
  في الكشف · <a check-up of the page's own kind>».
- **Claims are bound to facts.** `src/claims.ts` CLAIM_RULES (Arabic + English deny-list → fact). `markExamples`
  auto-binds template text that matches (text / items → `requires`, widget texts → `by_fact`); H1s are never hidden.
  New facts `promise:<key>` from «وعود العيادة» (`proof.promises`, honesty.ts PROMISES); check lists of promise items
  render only the promises ticked (`promises: true`). Use `factH1(item, base, fact, alt)` for a head that may promise
  something only with data.
- **Thin sites.** `src/adapt.ts`: one doctor → no published doctors page (its block joins About, menu links go), a
  doctor renders once per page, empty image slots and anchors to collapsed sections drop; a section left with only
  frame elements and payment chips collapses.
- **Photos.** `own(item)` marks a clinic-identity slot (reception, branch, team): stand-in stock shows in the editor
  only. No stock id is shared between themes; Atelier and Noir apply ONE `--grade` to every photo.
- **Classes.** `sell-photo`, `ledger` (Clinical's ruled price ledger), `poster` (Bold's oversized home hero and big
  price rows).
