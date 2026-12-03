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

**`requires` keys** (all from clinic data, never from template text):
`rating` (proof rating with source), `years` (founding year), `cases` (treated cases), `insurers`, `accreditations`,
`payments` (proof.payments: ways to pay the owner ticked), `instalments` (proof.instalments === true),
`whatsapp`, `phone`, `prices` (show_prices on and ≥ 1 priced service), `doctor_photo` (≥ 1 doctor portrait),
`doctors` (≥ 1 doctor), `doctors2` (≥ 2 doctors), `branches2` (≥ 2 branches), `logo`.

**Clinic vertical**: `site.settings.vertical` when the owner set it (editor › Settings), else inferred from the services'
and doctors' specialties and the clinic name: `dental | derma | pediatrics | physio | eye | ivf | general`.

### What core already marks automatically (library/index.ts `markExamples`, at load)

You do not need to mark these yourself (doing so is harmless):

- every `offer` with a typed `price` → `example: true` (the whole offer hides on publish until confirmed);
- every `testimonials` item and every `insurance` item (payers and `payments` chips) → `example: true`;
- every `stats` item that carries its own number (`kind: "custom"`, a `value` or a `text`) → `example: true`
  (counted kinds `doctors|services|branches|specialties` and proof kinds `rating|years|cases` read real data);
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
  next free slot, book. No letter plates. Mixed (some portraits) → portrait cards, the missing ones get a small
  monogram tile. The single `doctor` widget is one full-width text card when there is no portrait.
- Monogram: `monogram(name)` (src/monogram.ts) skips «ال», «مركز», «عيادة/عيادات», «مجمع», «د.», «دكتور/ة», «Dr.»,
  «Clinic», «The»; «ه» is written «هـ» (never reads as «٥»).
- Testimonials with no confirmed quote → one compact line «★ 4.9 · 312 تقييم على Google ←» when a rating exists,
  else nothing (section collapses).
- Before / after: nothing on publish without ≥ 1 consented pair (unchanged) + the section collapses.

## 3. Header and phone first screen

- The clinic name is never truncated: it wraps to 2 lines; under 640 px the header CTA is icon-only (aria-label);
  the monogram square is dropped under 640 px when there is no logo. `site.settings.short_name` (editor field) is used
  in the header under 640 px when set.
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
- Branch hours: today's line open, the week behind a chevron toggle; no label when a branch has no hours.
- Footer: two columns from 640 px; no white stripe above the platform bar; photo credits as one line.
- Header nav shows from 960 px (phone number becomes an icon first).
- English pages: a service / doctor name without English is wrapped `lang="ar" dir="rtl"`.

## Status

(updated by the core agent as each part lands)
