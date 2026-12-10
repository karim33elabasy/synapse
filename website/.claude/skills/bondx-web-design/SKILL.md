---
name: bondx-web-design
description: Design rules for the BondX marketing website (website/ folder). Use whenever a page, section or component of the BondX site is built, restyled or reviewed.
---

# BondX web design system: "Chain link"

BondX is a clinic growth platform built by dentists for dental clinics (legal entity Bondx LLC). The site is a
light, calm, exact instrument. It must look like a serious software company and never like a template.
The old red/navy discs identity is retired: no red anywhere.

## Character
- Light page (#FBFCFE), white cards, hairline borders first, soft shadows sparingly. One accent per view.
- Product is shown, not described: coded simulations, every number labelled "Illustrative data".
- Honest: no invented clients, logos, testimonials, statistics or prices. No exclamation marks, no emoji.
- Voice: calm, exact, doctor-to-doctor. Result first, then the feature.
- Use logical CSS properties (ms/me/ps/pe/start/end) so RTL stays possible.

## Tokens (src/app/globals.css `@theme`)
page #FBFCFE · surface #FFF · tint #EEF1FD · line #DFE3EE · ink #0B1235 · navy #14275A · deep #0A1030 (dark sections, footer) ·
muted #5E6B8C · blue #2D74F5 (the X, links, primary actions) · violet #6B4EEB · cyan #22B8D8 (glow on dark only) ·
gradient #5B45E8 > #7557F2 > #2377F8 (right link of the mark; one highlight per view) ·
success #1E8E5A / warn #B26A00 / danger #C8323C only inside simulations.

## Logo
`src/components/Logo.tsx` (`Logo`, `Mark`). Two interlocking rounded-diamond links: left navy, right gradient. Wordmark "Bond" ink + "X" blue,
Inter Tight 800. Variants: full, `variant="mark"`, `onDark` (navy link becomes white). Source SVG `public/brand/mark.svg` (also favicon).

## Type and shape
Inter Tight (display, `font-display`), Inter (body), JetBrains Mono (figures, eyebrows). Radius 10 controls / 16 cards / 24 panels / 999 pills.
Section padding 128 desktop / 88 mobile, container 1240 (`container-x`).

## Motion
Reveal = opacity + y16 + blur 6, 0.7s, ease [0.22,1,0.36,1] (`Reveal`). Ambient loops slow. Everything respects prefers-reduced-motion.

## Structure
`src/components/sections/*` one file per home section; `slots.tsx` holds placeholder/hand-off slots for the orb and simulations;
`src/lib/site.ts` holds company facts, emails (contact@ general, support@ subscribed clinics), nav, metadata helper.
Avoid: purple-pink gradient backgrounds, emoji icons, three identical cards, stock 3D blobs, fake logo walls, centred everything.
