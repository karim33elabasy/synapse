# The design-language library (spec 026) — authoring guide

The library is authored **per theme**. Each theme has its own folder; designs never share a file, so agents working on
different themes (or different categories of one theme) never touch the same file.

```
src/library/
  README.md              this guide
  types.ts               Design, LibraryEntry, ThemeTemplate, CATEGORIES
  dsl.ts                 the authoring primitives (the only way to build a design)
  photos.ts              starter photos as stock references (from starter-photos.json)
  starter-photos.json    reviewed Unsplash photos: id, author, links, what each is used for
  template.ts            shared closing sections (booking, FAQ, branches, centred CTA) + themeTemplate()
  index.ts               collects every theme folder → DESIGNS, LIBRARY_ALL, THEME_TEMPLATES, PAGE_TEMPLATES
  <theme>/               atelier | clinical | warm | bold | noir
    index.ts             DESIGNS: Design[] (list your file here) and `home` (the theme's home template)
    hero.ts              reference design (one per file)
    services.ts          reference design
    doctors.ts           reference design
    home.ts              the theme's whole-site template
```

## Adding a design

1. Create `src/library/<theme>/<category>_<pattern>.ts` (e.g. `noir/offer_card.ts`) exporting one `Design`:
   ```ts
   export const offerCard: Design = {
     key: "noir_offer_card",          // `<theme>_<category>_<pattern>`, [a-z0-9_], ≤ 40 chars, unique
     theme: "noir", category: "offer", pattern: "card",   // pattern = the art-direction § 4 component it implements
     name: T("عرض بكارت فخم", "Luxury offer card"),
     tags: ["عرض", "سعر", "offer", "price"],               // Arabic and English search words
     vertical: null,                                       // or dental | derma | pediatrics | physio | eye | ivf | general
     section: sec({ anchor: "offer" }, d({ pad: "normal" }), [ … ]),
   };
   ```
2. Add it to `DESIGNS` in `src/library/<theme>/index.ts` (only your theme's index — no other file changes).
3. Regenerate and check: `deno run --allow-read build_sql.ts design` is the body of the seed migration (a new migration
   `supabase/migrations/2027MMDD…_design_language_<what>.sql` for later batches — never edit an applied one), then
   `deno test -A test/` (validity, unique ids, design rules, seed sync) and `node build_schema.mjs` (AI examples).
4. Look at it: `deno run -A tools/render_themes.ts <dir>/site` renders each theme's home; put your design into a page
   (or the home template) and run `node test/browser/design_shots.mjs <dir> <theme>` for 1440 / 390 screenshots.
5. Thumbnails: `test/browser/library_thumbs.mjs` renders each design in its theme at 1440 and 390 and uploads to
   R2 `platform/library/<key>.webp` (+ `-phone.webp`), served at `/_lib/<key>.webp`.

## Categories and patterns (art-direction § 4)

hero (`hero_editorial`, `hero_booking`, `hero_cinematic`, `hero_doctor`, `hero_offer`, `hero_statement`), services
(`list_ruled`, `bento`, `photo_cards`, `chips`, `tabs`), doctors (`grid`, `row`, `spotlight`, `carousel`), stats (`proof`,
`band`), offer (`card`, `band`, price table as `services` list_ruled), trust (testimonials `google_strip` /
`quote_large`, before / after `pairs` / `slider`, insurance `grid` / `marquee`), faq (`split`), contact (branches
`cards`), cta (statement band), content, header, footer. Target per theme: 12 designs (hero ×3, services ×2, doctors ×2,
proof ×1, offer ×1, testimonials ×1, branches ×1, CTA ×1).

## The primitives (dsl.ts)

| Need | Use | Never |
| --- | --- | --- |
| Label over a heading | `eyebrow(ar, en, num?)` — the theme draws a rule, «01 — الخدمات», caps or a sticker | a `badge` above a heading |
| Heading | `h("h1"|"h2"|"h3", ar, en)`; `{accent:word}` = the ONE accent word; ` \| ` = line break; `**…**` = second weight (noir) | colouring headings with `color` |
| Section header | `splitHead(eb, title, intro?, button?)` (7/5) or `stackHead(eb, title, intro?)` | centred eyebrow + title + intro |
| Buttons | `ctas(ar, en)` = one filled `@book` + WhatsApp (falls back) | three buttons, gradient buttons |
| Picture | `photo(starterId \| null, {ar, mask, treat, phoneAr, plate, cls})` — empty → the theme's art plate | cartoon samples, people as "our doctor" |
| Numbers | `proof()` (hero proof row) / `statBand()` — real clinic data only | invented "+10,000 patients" |
| Clinic data | widgets with a `variant`: `services`, `doctors`, `booking`, `form`, `offer`, `faq`, `stats`, `branches` | typing doctors / prices into text |
| Layout | rows `7-5`, `5-7`, `8-4`, `4-8`, `1-1` (comparisons), `1-1-1` (tappable cards only) | three 3-column card grids in a row |
| Rhythm | section style `pad: tight | normal | airy | bleed`, `rule: "top"`, section `surface: sunken | dark` | `pt`/`pb` everywhere, coloured fills |
| Overlap | one `callout` with `cls: ["overlap-corner"]` next to a photo | several floating chips |
| Cover hero | section prop `cover: true`: the first row's image becomes the full-bleed background | `bg.grad` |
| Composition classes | `hairline-list`, `cols-2`, `sticky-intro`, `grain`, `backdrop`, `hero-scale`, `vcap`, `split-head` | `glass`, `glow`, `dots`, `grid`, `split`, `carousel` (deprecated) |

## The ten design rules (check every design against them)

1. One specific thing per screen, said big — H1 ≤ 8 words, display size, one accent word; the hero carries what,
   who, where, how to act (WhatsApp / call / book) and one proof.
2. Neutral surfaces, one accent — the brand colour only on the primary button, one word, links, focus, small rules.
3. Start-aligned — at most ONE centred section per page (the closing CTA band); headers are split or stacked-start.
4. Lines before boxes — hairlines, numbers and whitespace first; cards only for doctors, offers, branches, photos.
5. Real photography or honest abstraction — starter photos (interiors, equipment, details; people sparingly and never
   as the clinic's doctor or patient) or art plates. Every starter photo must be in `starter-photos.json`.
6. Asymmetry, one overlap per section at most.
7. Rhythm changes — neighbouring sections never share a composition; alternate airy and dense.
8. Egyptian conversion designed in — WhatsApp, prices with «يبدأ من», instalments, branches, the doctor's name.
9. Quiet motion — at most `anim: "fade-up"` on a hero column; nothing hidden without JS; reduced motion = none.
10. Light and fast — no extra fonts, starter photos are hotlinked at the right size, a page stays < 200 KB before images.

Do: start from the reference designs of your theme; write Egyptian Arabic first with an English twin; use tokens
`{clinic}`, `{branch}`, `{phone}` for clinic facts; keep claims checkable (no «رقم ١», no invented numbers, ratings,
prices or dates). Don't: hex colours, gradients, shadows beyond `sm`, icon-in-a-circle grids, everything centred,
pill badges as eyebrows, stock people in doctor slots, copying one theme's design into another theme's folder.

## Starter photos

Search the official Unsplash API (key in Supabase Vault `unsplash_access_key`, header only, never committed; 50
requests/hour on the demo tier — cache results), prefer interiors, equipment, hands, details, architecture. Fire the
photo's `download_location` once when you adopt it (API terms). Add it to `starter-photos.json` (id, theme, used_for,
people, description, author, author_url, source_url, url = `urls.raw` without params, w, h) and an alt text in
`photos.ts`. The renderer hotlinks `images.unsplash.com` with `w` / `fit=crop` / `auto=format` (srcset 480/960/1600),
adds the host to that page's `img-src` only, and credits «Photos: Name / Unsplash» above the platform credit.
