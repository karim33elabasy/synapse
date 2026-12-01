// `doctors`: chosen or all shown doctors with title and specialty (no photos in phase 1).

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { chosen, dataHtml, dataTxt, head } from "./common.ts";
import { escHtml } from "../escape.ts";

/** First letter of a name after a doctor prefix, for the avatar. */
export function initial(name: string): string {
  const n = name.replace(/^\s*(د\s*\.|دكتورة?|الدكتورة?|Dr\.?|Prof\.?)\s*/i, "").trim();
  const first = [...n][0] ?? "";
  return first.toUpperCase();
}

export function doctors(s: Section, c: Ctx): string | null {
  const list = chosen(c.data.doctors, s.content.items);
  const cards = list.map((d) => {
    const name = dataHtml(c, d.name);
    if (!name) return "";
    const meta = [dataHtml(c, d.title), dataHtml(c, d.specialty)].filter(Boolean).join(" · ");
    return `<li class="doc"><span class="av" aria-hidden="true">${escHtml(initial(dataTxt(c, d.name)))}</span><div class="doc-t"><h3>${name}</h3>${
      meta ? `<p>${meta}</p>` : ""
    }</div></li>`;
  }).join("");
  if (!cards) return null;
  return `<div class="wrap">${head(c, s, c.ui.doctorsLabel)}<ul class="grid docs">${cards}</ul></div>`;
}
