#!/usr/bin/env python3
"""Regenerates every BondX logo and app icon from the website mark (website/public/brand/mark.svg).

Run from the repo root:  python3 tool/brand_icons.py   (needs google-chrome and Pillow; the Inter fonts for the wordmark).
It is deterministic: the same inputs give the same files. Sizes follow the old kit exactly.

Look of the app icon: white interlocking links on a deep navy (#0B1235 -> #14275A) rounded square.
Look of the in-app logo: the website mark (navy link + blue/violet gradient link; the navy link turns
white on dark surfaces) and the wordmark "Bond" (ink #0B1235, white on dark) + "X" (#2D74F5).
"""
from __future__ import annotations

import io
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CHROME = os.environ.get("CHROME", shutil.which("google-chrome") or "google-chrome")

NAVY_LINK = "#14275A"
INK = "#0B1235"
BLUE = "#2D74F5"
BG_A, BG_B = "#0B1235", "#14275A"

# The two links of website/public/brand/mark.svg (1024 x 1024 box; the pair spans x 148..876, y 278..746).
GRAD = (
    '<linearGradient id="bx-g" x1="644" y1="280" x2="644" y2="744" gradientUnits="userSpaceOnUse" '
    'gradientTransform="rotate(-45 644 512)"><stop offset="0" stop-color="#5B45E8"/>'
    '<stop offset=".55" stop-color="#7557F2"/><stop offset="1" stop-color="#2377F8"/></linearGradient>'
)
LEFT = '<rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" fill="none" stroke="{c}" stroke-width="68"{m}/>'
RIGHT = '<rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" fill="none" stroke="{c}" stroke-width="68"{m}/>'


def mark_body(left: str = NAVY_LINK) -> str:
    """The website mark: navy (or white) link + gradient link."""
    return f"<defs>{GRAD}</defs>" + LEFT.format(c=left, m="") + RIGHT.format(c="url(#bx-g)", m="")


def weave_body(color: str = "#FFFFFF", gap: int = 20) -> str:
    """Two single-colour links that interlock (right over left on top, left over right below)."""
    wide = 68 + 2 * gap
    return (
        "<defs>"
        f'<mask id="mL" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024"><rect width="1024" height="1024" fill="#fff"/>'
        f'<g clip-path="url(#top)">{RIGHT.format(c="#000", m="").replace("68", str(wide), 1)}</g></mask>'
        f'<mask id="mR" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024"><rect width="1024" height="1024" fill="#fff"/>'
        f'<g clip-path="url(#bot)">{LEFT.format(c="#000", m="").replace("68", str(wide), 1)}</g></mask>'
        '<clipPath id="top"><circle cx="512" cy="355" r="78"/></clipPath>'
        '<clipPath id="bot"><circle cx="512" cy="669" r="78"/></clipPath>'
        "</defs>"
        + '<g mask="url(#mL)">' + LEFT.format(c=color, m="") + "</g>"
        + '<g mask="url(#mR)">' + RIGHT.format(c=color, m="") + "</g>"
    )


def svg(w: int, h: int, view: str, body: str) -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{view}">{body}</svg>'


def icon_svg(rounded: bool, inset: float = 0.0, links_scale: float = 1.0, bg: bool = True) -> str:
    """The app icon in a 1024 box. inset: transparent margin (macOS); rounded: squircle-ish corners."""
    s = 1024 - 2 * inset
    r = (s * 0.2237) if rounded else 0
    defs = f'<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{BG_A}"/><stop offset="1" stop-color="{BG_B}"/></linearGradient>'
    rect = f'<rect x="{inset}" y="{inset}" width="{s}" height="{s}" rx="{r}" fill="url(#bg)"/>' if bg else ""
    k = links_scale * s / 1024
    return svg(
        1024, 1024, "0 0 1024 1024",
        f"<defs>{defs}</defs>{rect}"
        f'<g transform="translate(512 512) scale({k}) translate(-512 -512)">{weave_body()}</g>',
    )


def render(svg_or_html: str, w: int, h: int, tmp: Path, transparent: bool = True) -> Image.Image:
    """Chrome screenshot of an svg/html snippet at exactly w x h, with an alpha channel."""
    html = (
        "<!doctype html><meta charset=utf-8><style>html,body{margin:0;padding:0;background:transparent}"
        "body{width:%dpx;height:%dpx;overflow:hidden}svg{display:block}</style><body>%s</body>" % (w, h, svg_or_html)
    )
    f = tmp / "r.html"
    f.write_text(html, encoding="utf-8")
    out = tmp / "r.png"
    if out.exists():
        out.unlink()
    subprocess.run(
        [CHROME, "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars",
         "--force-device-scale-factor=1", "--default-background-color=00000000",
         f"--window-size={w},{h}", f"--screenshot={out}", f.as_uri()],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    im = Image.open(out).convert("RGBA")
    if im.size != (w, h):
        im = im.crop((0, 0, w, h))
    return im


def down(im: Image.Image, n: int, opaque: bool = False) -> Image.Image:
    r = im.resize((n, n), Image.LANCZOS)
    return r.convert("RGB") if opaque else r


def save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, optimize=True)


def word_html(on_dark: bool, px: int) -> str:
    bond = "#FFFFFF" if on_dark else INK
    return (
        f'<div style="font-family:\'Inter Display\',\'Inter\',sans-serif;font-weight:800;font-size:{px}px;'
        f'letter-spacing:-0.035em;line-height:1;white-space:nowrap;display:inline-block;padding:{px//3}px {px//3}px;'
        f'color:{bond}" id="w">Bond<span style="color:{BLUE}">X</span></div>'
    )


def trim(im: Image.Image, pad: int = 0) -> Image.Image:
    bb = im.getchannel("A").getbbox()
    im = im.crop(bb)
    if pad:
        c = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad), (0, 0, 0, 0))
        c.paste(im, (pad, pad))
        im = c
    return im


def main() -> None:
    tmp = Path(tempfile.mkdtemp(prefix="bondx-icons-"))
    try:
        build(tmp)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def build(tmp: Path) -> None:
    # ---- masters (1024) ----
    square = render(icon_svg(False), 1024, 1024, tmp)          # opaque full-bleed square (stores, iOS, maskable)
    round_ = render(icon_svg(True), 1024, 1024, tmp)           # rounded, transparent corners
    mac = render(icon_svg(True, inset=81), 1024, 1024, tmp)    # macOS: rounded with the system margin
    maskable = render(icon_svg(False, links_scale=0.8), 1024, 1024, tmp)  # safe zone for maskable icons

    kit = ROOT / "assets/images/brandkit"
    # ---- brand kit ----
    for n in (1024, 512, 256, 192, 180, 167, 152, 144, 128, 120, 114, 96, 80, 76, 64, 60, 58, 48, 40, 32):
        save(down(square, n, opaque=True), kit / f"BondX-app-icon-{n}.png")
    for n in (16, 32, 48):
        save(down(round_, n), kit / f"BondX-favicon-{n}.png")
    (kit / "BondX-app-icon.svg").write_text(icon_svg(True), encoding="utf-8")
    (kit / "BondX-symbol.svg").write_text(
        svg(724, 464, "150 280 724 464", mark_body()), encoding="utf-8")
    (kit / "BondX-symbol-on-dark.svg").write_text(
        svg(724, 464, "150 280 724 464", mark_body("#FFFFFF")), encoding="utf-8")

    # ---- android adaptive layers (432 canvas, links inside the 66dp safe zone) ----
    fg_scale = 0.60  # the pair is ~250 px wide on 432
    fg_svg = svg(1024, 1024, "0 0 1024 1024",
                 f'<g transform="translate(512 512) scale({fg_scale}) translate(-512 -512)">{weave_body()}</g>')
    fg = render(fg_svg, 1024, 1024, tmp)
    save(fg.resize((432, 432), Image.LANCZOS), kit / "BondX-android-adaptive-foreground-432.png")
    res = ROOT / "android/app/src/main/res"
    for d, ic, fgn in (("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216), ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432)):
        save(down(round_, ic), res / f"mipmap-{d}/ic_launcher.png")
        f = fg.resize((fgn, fgn), Image.LANCZOS)
        save(f, res / f"mipmap-{d}/ic_launcher_foreground.png")
        save(f, res / f"mipmap-{d}/ic_launcher_monochrome.png")  # white single-colour layer: themed icons tint it

    # ---- symbol / wordmark / lockups ----
    sym_l = trim(render(svg(1448, 928, "150 280 724 464", mark_body()).replace('width="1448" height="928"', 'width="1448" height="928"'), 1448, 928, tmp))
    sym_d = trim(render(svg(1448, 928, "150 280 724 464", mark_body("#FFFFFF")), 1448, 928, tmp))
    save(sym_l, kit / "BondX-symbol-transparent.png")
    save(sym_d, kit / "BondX-symbol-on-dark.png")
    wm = {}
    for dark in (False, True):
        big = render(word_html(dark, 400), 1500, 700, tmp)
        wm[dark] = trim(big)
        save(wm[dark], kit / f"BondX-wordmark-{'dark' if dark else 'light'}.png")  # '-dark' = for dark surfaces
    # horizontal lockups: mark 100% height, wordmark cap height ~67% of it (as on the website)
    for dark in (False, True):
        sym = sym_d if dark else sym_l
        h = 600
        sh = int(h * 0.52)
        s = sym.resize((int(sym.width * sh / sym.height), sh), Image.LANCZOS)
        w_ = wm[dark]
        wh = int(sh * 0.70)
        w2 = w_.resize((int(w_.width * wh / w_.height), wh), Image.LANCZOS)
        gap = int(sh * 0.30)
        W = s.width + gap + w2.width + 2 * 100
        c = Image.new("RGBA", (W, h), (0, 0, 0, 0))
        c.paste(s, (100, (h - sh) // 2), s)
        c.paste(w2, (100 + s.width + gap, (h - wh) // 2), w2)
        save(c, kit / f"BondX-horizontal-{'dark' if dark else 'light'}.png")
    # in-app images (1x/2x/3x): symbol 96/192/288 px high, wordmark 24/48/72 px high
    brand = ROOT / "assets/images/brand"
    for folder, k in (("", 1), ("2.0x", 2), ("3.0x", 3)):
        d = brand / folder if folder else brand
        for dark in (False, True):
            sy = sym_d if dark else sym_l
            hh = 96 * k
            save(sy.resize((round(sy.width * hh / sy.height), hh), Image.LANCZOS), d / f"symbol_on_{'dark' if dark else 'light'}.png")
            w_ = wm[dark]
            hh = 24 * k
            save(w_.resize((round(w_.width * hh / w_.height), hh), Image.LANCZOS), d / f"wordmark_on_{'dark' if dark else 'light'}.png")
    save(down(round_, 256), brand / "app_icon.png")

    # ---- web ----
    web = ROOT / "web"
    save(down(round_, 32), web / "favicon.png")
    save(down(round_, 192), web / "icons/Icon-192.png")
    save(down(round_, 512), web / "icons/Icon-512.png")
    save(down(maskable, 192), web / "icons/Icon-maskable-192.png")
    save(down(maskable, 512), web / "icons/Icon-maskable-512.png")

    # ---- admin console ----
    save(down(square, 180, opaque=True), ROOT / "admin/brand/apple-touch-icon.png")
    save(down(square, 32, opaque=True), ROOT / "admin/brand/favicon-32.png")
    # the console is dark by default (and its rail always): symbol.png has the white link; symbol-light.png is for the light theme
    save(sym_d.resize((round(sym_d.width * 288 / sym_d.height), 288), Image.LANCZOS), ROOT / "admin/brand/symbol.png")
    save(sym_l.resize((round(sym_l.width * 288 / sym_l.height), 288), Image.LANCZOS), ROOT / "admin/brand/symbol-light.png")

    # ---- macOS ----
    mset = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    for n in (16, 32, 64, 128, 256, 512, 1024):
        save(down(mac, n), mset / f"app_icon_{n}.png")

    # ---- iOS ----
    iset = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for f in sorted(iset.glob("Icon-App-*.png")):
        n = Image.open(f).size[0]
        save(down(square, n, opaque=True), f)

    # ---- Linux ----
    for d in (48, 64, 128, 256, 512):
        p = ROOT / f"linux/packaging/icons/hicolor/{d}x{d}/apps/com.karimelabasy.synapse.png"  # file id stays: it is the app id
        save(down(square, d), p)

    # ---- Windows .ico (multi-size) ----
    ico = ROOT / "windows/runner/resources/app_icon.ico"
    sizes = [(16, 16), (20, 20), (24, 24), (32, 32), (40, 40), (48, 48), (64, 64), (128, 128), (256, 256)]
    round_.save(ico, format="ICO", sizes=sizes)

    print("BondX icons regenerated")


if __name__ == "__main__":
    sys.exit(main())
