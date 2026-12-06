---
name: bondx-web-design
description: Design rules for the BondX marketing website (website/ folder). Use whenever a page, section or component of the BondX site is built, restyled or reviewed.
---

# BondX web design system — "Obsidian Growth"

BondX is a clinic growth platform built by dentists for dentists. The site must feel like a precise
instrument on dark glass: calm, expensive, exact. It must never look like a template.

## Character
- Dark canvas, light comes from the content (glows, lit strokes), never from flat colour blocks.
- Colours come from the logo: red for brand and actions; navy (lifted to a bright blue on dark) for
  "live" and focus; green only for money recovered; amber only for leaks. Colour means something, never decoration.
- Product is shown, not described: every claim sits next to a small working UI (animated, coded, no
  stock images, no illustrations of people).
- Arabic is designed, not translated. Every layout uses logical properties (ms/me/ps/pe/start/end).

## Tokens (tailwind.config.ts is the source)
| Token | Value | Use |
| --- | --- | --- |
| ink-950 canvas | #04060E | page background (near-black with a navy tint) |
| ink-900 surface | #0A0D19 | solid cards |
| ink-800 raised | #12172A | raised cards, menus |
| line | rgba(255,255,255,.07) / .12 strong | hairlines, card edges |
| fg | #F4F5FB / #ABB0C6 / #7C829C | primary / secondary / muted text |
| brand (logo red) | #EE1B2E (500), #FF4D5E (400) | primary button, key highlight, the logo disc |
| navy (logo navy, lifted for dark) | #06215F (900), #4F74FF (500), #7393FF (400) | live dot, focus ring, active stroke, flows |
| mint | #34E39A | recovered revenue only |
| amber | #FFC857 | "leak", at-risk |

## Logo
- Two discs: a navy crescent bonded to a red disc with a thin gap, wordmark BONDX in wide caps
  (Montserrat 600, tracking 0.14em). On dark the crescent and wordmark turn near-white; the red stays.
- Never recolour the red disc, never add effects to the mark.

## Type
- English is the default locale (/), Arabic at /ar/.
- Arabic: IBM Plex Sans Arabic. Latin: Inter Tight (display) / Inter (body). Numbers: JetBrains Mono
  with tabular figures.
- Scale (px): 12, 14, 16, 18, 20, 24, 32, 44, 60, 76. Display headings use tight tracking (-0.02em
  Latin, 0 Arabic) and line-height 1.1 Latin / 1.25 Arabic.
- Body max width 60ch. Never centre paragraphs longer than two lines except in the hero.

## Spacing and shape
- 8 px grid. Section padding 128 px desktop / 88 px mobile. Container 1200 px.
- Radius: 10 (controls), 16 (cards), 24 (feature panels), 999 (pills).
- Cards: surface + 1 px line + inner top highlight (inset 0 1px 0 rgba(255,255,255,.05)). No drop
  shadows on dark except a coloured glow behind the single hero object.

## Motion (Framer Motion)
- Scroll reveals: opacity 0 -> 1, y 16 -> 0, blur 6 -> 0, 0.7 s, ease [0.22, 1, 0.36, 1], stagger 0.08.
- Hover: 150-200 ms. Cards get a pointer-following spotlight, never a bounce.
- Ambient loops (pulses, flows) are slow (4-12 s) and pause for prefers-reduced-motion.
- One hero moment per page. Nothing moves just to move.

## Components
- Button: primary (red fill, inner highlight, soft red glow), secondary (glass with
  line), ghost (text + arrow). Heights 40 / 48. Arrows flip in RTL.
- Eyebrow: pill with live navy-blue dot + 13 px text.
- Section header: eyebrow, h2 (44/32), lead (18, secondary).

## Content rules (from the BondX marketing brief)
- Egyptian Arabic, respectful, doctor-to-doctor. English is natural, not literal.
- Results before features, money before technology, proof before promises.
- No invented numbers, testimonials, logos or case studies. Demo numbers are labelled "illustrative".
- Never promise a fixed growth rate. The offer: no upfront payment; the subscription is due only once
  BondX recovers its value in collected revenue within 90 days; WhatsApp message costs are separate.
- Never attack a competitor by name. No patient data or photos.

## Avoid (the "AI site" tells)
Purple-to-pink gradients everywhere, emoji icons, three identical feature cards, stock 3D blobs,
"Unlock the power of", lorem-like copy, fake logo walls, fake star ratings, centered everything.
