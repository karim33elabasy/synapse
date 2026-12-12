# BondX brand kit

Everything here is generated from the website mark (`website/public/brand/mark.svg`) by
`python3 tool/brand_icons.py` (Chrome + Pillow). Do not edit the PNGs by hand: change the script and run it again.

## The logo
- The mark: two interlocking rounded-diamond links. Left link navy `#14275A`, right link a gradient
  `#5B45E8` to `#7557F2` to `#2377F8`. On dark surfaces the navy link turns white.
- The wordmark: "Bond" in ink `#0B1235` (white on dark) and "X" in blue `#2D74F5`; heavy Inter, tight tracking.
- Never stretch, rotate, recolour, shadow or outline the mark; scale it by height only.

## Files
- `BondX-horizontal-light.png`: mark + wordmark for light surfaces (transparent).
- `BondX-horizontal-dark.png`: the same for dark surfaces.
- `BondX-wordmark-light.png`, `BondX-wordmark-dark.png`: wordmark only (`-dark` = lettering for dark surfaces).
- `BondX-symbol.svg`, `BondX-symbol-transparent.png`: the mark for light surfaces; `BondX-symbol-on-dark.*` for dark ones.
- `BondX-app-icon-*.png`: square app icon, white interlocking links on deep navy (`#0B1235` to `#14275A`).
  1024 px is the master; platform masks are not baked in. `BondX-app-icon.svg` is the rounded vector.
- `BondX-android-adaptive-foreground-432.png`: transparent adaptive foreground (links inside the safe zone);
  the adaptive background is the flat navy `#0B1235`.
- `BondX-favicon-*.png`: small web favicons (rounded).

The app draws its in-app logo from `assets/images/brand/` (`symbol_on_light|dark.png`, `wordmark_on_light|dark.png`,
1x/2x/3x) through `lib/core/widgets/brand_logo.dart`.
