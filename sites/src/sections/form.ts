// `form`: the request form (FR-023). Fixed fields, honeypot, consent line with the
// privacy link (SEC-023). Configuration for the script is JSON in a data attribute.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { dataHtml, head, txt } from "./common.ts";
import { button } from "./hero.ts";
import { CONSENTS, DEFAULT_CONSENT, pick } from "../i18n.ts";
import { escAttr, escHtml, jsonAttr } from "../escape.ts";

function options(c: Ctx, rows: { id: string; html: string }[], sel?: string): string {
  return `<option value="">${escHtml(c.ui.any)}</option>` +
    rows.filter((r) => r.html).map((r) => `<option value="${escAttr(r.id)}"${r.id === sel ? " selected" : ""}>${r.html}</option>`).join("");
}

/** The visitor's relation to the person the visit is for: core's words (`person_touch.relation`) and the interface strings. */
export const REL_KEYS: [string, "relSon" | "relDaughter" | "relHusband" | "relWife" | "relFather" | "relMother" | "relBrother" | "relSister" | "relRelative" | "relOther"][] = [
  ["son", "relSon"], ["daughter", "relDaughter"], ["husband", "relHusband"], ["wife", "relWife"], ["father", "relFather"],
  ["mother", "relMother"], ["brother", "relBrother"], ["sister", "relSister"], ["relative", "relRelative"], ["other", "relOther"],
];

export function form(s: Section, c: Ctx, anchor: string): string | null {
  return `<div class="fm wide">${head(c, s, c.ui.book)}${requestForm(s, c, anchor)}</div>`;
}

/** The request form itself (fields, honeypot, consent, button, the "closed" block); also the booking fallback. */
export function requestForm(s: Section, c: Ctx, anchor: string, opts: { note?: boolean } = {}): string {
  const id = (k: string) => `${anchor}-${k}`;
  const field = (k: string, label: string, input: string, wide = false, optional = false) =>
    `<div class="fld${wide ? " wide" : ""}"><label for="${id(k)}">${escHtml(label)}${
      optional ? ` <small>(${escHtml(c.ui.optional)})</small>` : ""
    }</label>${input}</div>`;

  const fields: string[] = [
    field("name", c.ui.name, `<input id="${id("name")}" name="name" type="text" required minlength="2" maxlength="80" autocomplete="name">`),
    field(
      "phone",
      c.ui.phone,
      `<input id="${id("phone")}" name="phone" type="tel" inputmode="tel" required maxlength="20" autocomplete="tel" dir="ltr">`,
    ),
  ];
  // Spec 030: a request for someone else on this phone (a child, a spouse, a parent) is a different person.
  fields.push(
    `<div class="fld wide"><label class="chk"><input type="checkbox" name="for_other" value="1"> ${escHtml(c.ui.forOther)}</label></div>`,
    `<div class="f-grid wide f-other" hidden>${
      field("relation", c.ui.relation,
        `<select id="${id("relation")}" name="relation">${REL_KEYS.map((k) => `<option value="${k[0]}">${escHtml(c.ui[k[1]])}</option>`).join("")}</select>`)
    }${field("booker", c.ui.yourName, `<input id="${id("booker")}" name="booker" type="text" maxlength="80" autocomplete="off">`)}</div>`,
  );
  if (s.content.ask_doctor === true && c.data.doctors.length) {
    const rows = c.data.doctors.map((d) => ({ id: d.id, html: dataHtml(c, d.name) }));
    fields.push(field("doctor", c.ui.doctor, `<select id="${id("doctor")}" name="doctor_id">${options(c, rows)}</select>`, false, true));
  }
  if (s.content.ask_service === true && c.data.services.length) {
    // Fix round 3 (CRITIQUE3 #7): on a landing that sells a service the form opens on it, and lists only that
    // service's kind (`sellKin`: the same vertical words or none) — never kids' services under an internal-medicine ad.
    const pg = c.page as unknown as { sold?: { id: string } | null; sellKin?: string[] | null };
    const kin = pg.sold && Array.isArray(pg.sellKin) ? new Set(pg.sellKin) : null;
    const rows = c.data.services.filter((v) => !kin || kin.has(v.id)).map((v) => ({ id: v.id, html: dataHtml(c, v.name) }));
    fields.push(field("service", c.ui.service, `<select id="${id("service")}" name="item_id">${options(c, rows, pg.sold?.id)}</select>`, false, true));
  }
  if (s.content.ask_day === true) {
    fields.push(field("day", c.ui.day, `<input id="${id("day")}" name="day" type="date">`, false, true));
  }
  if (opts.note !== false) fields.push(field("note", c.ui.note, `<textarea id="${id("note")}" name="note" rows="3" maxlength="500"></textarea>`, true, true));

  const consentId = typeof s.content.consent === "string" && CONSENTS[s.content.consent] ? s.content.consent : DEFAULT_CONSENT;
  const consent = pick(CONSENTS[consentId], c.lang, c.def).text;
  const privacy = c.pages.some((p) => p.slug === "privacy")
    ? ` <a href="${escAttr(c.href("privacy"))}">${escHtml(c.ui.privacy)}</a>`
    : "";
  const label = txt(c, s.content.button) || c.ui.send;
  const config = {
    page: c.page.slug,
    consent: consentId,
    min: c.minSeconds,
    preview: c.preview,
    msg: {
      sending: c.ui.sending,
      sent: c.ui.sent,
      error: c.ui.error,
      name: c.ui.invalidName,
      phone: c.ui.invalidPhone,
      limited: c.ui.limited,
      preview: c.ui.preview,
    },
  };
  const closedBtns = [button(c, "call", "", "btn btn-p"), button(c, "whatsapp", "", "btn btn-wa")].filter(Boolean).join("");

  return `<form class="rq" data-syn-form data-config="${
    jsonAttr(config)
  }" novalidate><div class="f-grid">${fields.join("")}</div><div class="hp" aria-hidden="true"><label for="${id("website")}">Website</label><input id="${
    id("website")
  }" name="website" type="text" tabindex="-1" autocomplete="off"></div><div class="ts-box"></div><p class="consent">${
    escHtml(consent)
  }${privacy}</p><button class="btn btn-p btn-lg btn-block" type="submit">${escHtml(label)}</button><p class="f-msg" role="status" aria-live="polite"></p></form><div class="f-closed" hidden><p>${
    escHtml(closedLine(c.ui.closed, !!c.tel, !!c.whatsapp))
  }</p>${closedBtns ? `<div class="actions">${closedBtns}</div>` : ""}</div>`;
}

/**
 * The "requests are paused" line names only the ways to reach the clinic that exist (QA2 F40): no "Call us" without a
 * phone, no WhatsApp without a number; with neither it just says the requests are paused.
 */
export function closedLine(closed: string, phone: boolean, whatsapp: boolean): string {
  const ar = /[\u0600-\u06FF]/.test(closed);
  const head = ar ? "الطلبات من الموقع متوقفة الآن." : "Online requests are paused.";
  if (phone && whatsapp) return closed;
  if (phone) return `${head} ${ar ? "اتصل بنا." : "Call us."}`;
  if (whatsapp) return `${head} ${ar ? "راسلنا على واتساب." : "Write to us on WhatsApp."}`;
  return head;
}
