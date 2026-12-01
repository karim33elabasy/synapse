// `gallery` (phase 2, T040): up to 12 uploaded pictures with a caption each. Only `/media/…` paths of the site.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { head, txt } from "./common.ts";
import { escAttr, escHtml, safeImage } from "../escape.ts";

export function gallery(s: Section, c: Ctx): string | null {
  const items = Array.isArray(s.content.images) ? s.content.images as Record<string, unknown>[] : [];
  const rows = items.map((it) => {
    const src = it && typeof it === "object" ? safeImage(it.src) : null;
    if (!src || !src.startsWith("/media/")) return "";
    const alt = txt(c, it.alt);
    return `<li><figure class="gal-it"><img src="${escAttr(src)}" alt="${escAttr(alt)}" width="480" height="360" loading="lazy" decoding="async">${
      alt ? `<figcaption>${escHtml(alt)}</figcaption>` : ""
    }</figure></li>`;
  }).join("");
  if (!rows) return null;
  return `<div class="wrap">${head(c, s, "")}<ul class="grid gal">${rows}</ul></div>`;
}
