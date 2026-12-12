/// <reference lib="dom" />
// The request form script, served from the site's own origin as `assets/form.js`
// (T022). No framework, no inline script: configuration comes from the form's
// `data-config` attribute. Bundled by `src/client/build.mjs` into `form_js.ts`.
//
// Sends JSON to `POST /_api/form`: fields of contracts/sql-functions.md plus
// `website` (honeypot, must stay empty), `elapsed_ms` (time since the page was
// loaded) and `turnstile` (token). The Worker and SQL decide; this script only helps.

import { wireMenu } from "./menu.ts";

wireMenu();

interface Config {
  page: string;
  consent: string;
  min: number;
  preview: boolean;
  msg: Record<string, string>;
}

interface Turnstile {
  render(el: HTMLElement, opts: Record<string, unknown>): string;
  reset(id?: string): void;
}

const STARTED = Date.now();
const TS_SRC = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
const PARAMS = ["utm_source", "utm_medium", "utm_campaign", "utm_content", "fbclid", "gclid"];

function source(): Record<string, string> {
  const out: Record<string, string> = {};
  const q = new URLSearchParams(location.search);
  for (const k of PARAMS) {
    const v = q.get(k);
    if (v) out[k] = v.slice(0, k.endsWith("clid") ? 300 : 100);
  }
  const ad = q.get("ad_id");
  if (ad && /^\d{1,30}$/.test(ad)) out.ad_id = ad;
  try {
    if (document.referrer) {
      const host = new URL(document.referrer).hostname;
      if (host && host !== location.hostname) out.ref_host = host.slice(0, 100);
    }
  } catch (_) { /* no referrer */ }
  return out;
}

/** A random UUID v4: the event id the pixel and our server share for one request (Meta counts it once, US6). */
function eventId(): string {
  const c = (window as unknown as { crypto?: Crypto }).crypto;
  if (c && typeof c.randomUUID === "function") return c.randomUUID();
  const b = new Uint8Array(16);
  if (c) c.getRandomValues(b);
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  const h = Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

function loadTurnstile(cb: (ts: Turnstile) => void): void {
  const w = window as unknown as { turnstile?: Turnstile };
  if (w.turnstile) return cb(w.turnstile);
  const s = document.createElement("script");
  s.src = TS_SRC;
  s.async = true;
  s.onload = () => w.turnstile && cb(w.turnstile);
  document.head.appendChild(s);
}

function setup(form: HTMLFormElement): void {
  let cfg: Config;
  try {
    cfg = JSON.parse(form.getAttribute("data-config") || "{}");
  } catch (_) {
    return;
  }
  const msg = form.querySelector<HTMLElement>(".f-msg");
  const btn = form.querySelector<HTMLButtonElement>("button[type=submit]");
  const closed = form.parentElement?.querySelector<HTMLElement>(".f-closed") ?? null;
  const tsBox = form.querySelector<HTMLElement>(".ts-box");
  let token = "";
  let widget: string | undefined;
  let ts: Turnstile | null = null;
  let busy = false;

  const say = (text: string, kind: "ok" | "err" | "") => {
    if (!msg) return;
    msg.textContent = text;
    msg.className = "f-msg" + (kind ? " " + kind : "");
  };
  const close = () => {
    form.hidden = true;
    if (closed) closed.hidden = false;
  };

  // Day field: today … today + 60 (local time).
  const day = form.querySelector<HTMLInputElement>("input[name=day]");
  if (day) {
    const iso = (d: Date) =>
      `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
    const now = new Date();
    day.min = iso(now);
    day.max = iso(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 60));
  }

  const other = form.querySelector<HTMLInputElement>("input[name=for_other]");
  const otherBox = form.querySelector<HTMLElement>(".f-other");
  if (other && otherBox) other.addEventListener("change", () => (otherBox.hidden = !other.checked));

  if (cfg.preview) {
    if (btn) btn.disabled = true;
    say(cfg.msg.preview, "");
    return;
  }

  // Form state and the Turnstile site key come from the edge, not from the page.
  fetch("/_api/state", { credentials: "same-origin", headers: { accept: "application/json" } })
    .then((r) => (r.ok ? r.json() : null))
    .then((st: { form?: string; turnstile?: string } | null) => {
      if (!st) return;
      if (st.form === "closed") return close();
      if (st.turnstile && tsBox) {
        loadTurnstile((t) => {
          ts = t;
          widget = t.render(tsBox, {
            sitekey: st.turnstile,
            action: "form",
            language: document.documentElement.lang || "auto",
            callback: (v: string) => (token = v),
            "expired-callback": () => (token = ""),
            "error-callback": () => (token = ""),
          });
        });
      }
    })
    .catch(() => {});

  form.addEventListener("submit", (e) => {
    e.preventDefault();
    if (busy) return;
    const data = new FormData(form);
    const val = (k: string) => String(data.get(k) ?? "").trim();
    const name = form.elements.namedItem("name") as HTMLInputElement | null;
    const phone = form.elements.namedItem("phone") as HTMLInputElement | null;
    name?.removeAttribute("aria-invalid");
    phone?.removeAttribute("aria-invalid");
    if (val("name").length < 2) {
      name?.setAttribute("aria-invalid", "true");
      name?.focus();
      return say(cfg.msg.name, "err");
    }
    const digits = val("phone").replace(/[^\d٠-٩۰-۹]/g, "");
    if (digits.length < 8 || digits.length > 15) {
      phone?.setAttribute("aria-invalid", "true");
      phone?.focus();
      return say(cfg.msg.phone, "err");
    }
    const fields: Record<string, unknown> = {
      page: cfg.page,
      name: val("name").slice(0, 80),
      phone: val("phone").slice(0, 20),
      note: val("note").slice(0, 500),
      consent: cfg.consent,
      website: val("website"),
      event_id: eventId(),
      ...source(),
    };
    for (const k of ["doctor_id", "item_id", "day"]) if (val(k)) fields[k] = val(k);
    if (val("for_other") === "1") {
      fields.for_other = "1";
      if (val("relation")) fields.relation = val("relation");
      if (val("booker").length >= 2) fields.booker = val("booker").slice(0, 80);
    }

    busy = true;
    if (btn) btn.disabled = true;
    say(cfg.msg.sending, "");
    // A person who is faster than the minimum time waits a moment instead of being refused.
    const wait = Math.max(0, (cfg.min || 0) * 1000 - (Date.now() - STARTED) + 50);
    setTimeout(() => send({ ...fields, elapsed_ms: Date.now() - STARTED, turnstile: token }), wait);
  });

  const send = (body: Record<string, unknown>) =>
    fetch("/_api/form", {
      method: "POST",
      credentials: "same-origin",
      headers: { "content-type": "application/json", accept: "application/json" },
      body: JSON.stringify(body),
    })
      .then((r) => r.json().catch(() => ({ ok: false, code: r.status === 429 ? "limited" : "error" })))
      .then((res: { ok?: boolean; code?: string }) => {
        if (res.ok) {
          form.reset();
          say(cfg.msg.sent, "ok");
          // The site's pixel (assets/px.js), when there is one, sends the generic event with the same id.
          const px = (window as unknown as { synapsePx?: (id: string) => void }).synapsePx;
          if (typeof px === "function") px(String(body.event_id ?? ""));
        } else if (res.code === "closed") close();
        else say(res.code === "limited" ? cfg.msg.limited : cfg.msg.error, "err");
      })
      .catch(() => say(cfg.msg.error, "err"))
      .finally(() => {
        busy = false;
        if (btn) btn.disabled = false;
        token = "";
        if (ts) ts.reset(widget);
      });
}

document.querySelectorAll<HTMLFormElement>("form[data-syn-form]").forEach(setup);

/**
 * US6 (T043): a visitor who came with a campaign gets the WhatsApp code of this page for that campaign, so a chat
 * that starts from the button joins the campaign. The page's own code stays when anything fails.
 */
(function waCampaign(): void {
  const campaign = new URLSearchParams(location.search).get("utm_campaign") ?? "";
  const links = Array.from(document.querySelectorAll<HTMLAnchorElement>('a[href^="https://wa.me/"]'));
  const form = document.querySelector<HTMLElement>("[data-syn-form]");
  if (!/^[A-Za-z0-9._-]{1,60}$/.test(campaign) || !links.length || !form) return;
  let page = "";
  try {
    const c = JSON.parse(form.getAttribute("data-config") || "{}");
    if (c.preview) return;
    page = typeof c.page === "string" ? c.page : "";
  } catch (_) {
    return;
  }
  fetch(`/_api/wa-code?page=${encodeURIComponent(page)}&c=${encodeURIComponent(campaign)}`, {
    credentials: "same-origin",
    headers: { accept: "application/json" },
  })
    .then((r) => (r.ok ? r.json() : null))
    .then((d: { wa?: string } | null) => {
      const code = d && typeof d.wa === "string" && /^SP-[A-Z0-9]{6}$/.test(d.wa) ? d.wa : null;
      if (code) for (const a of links) a.href = a.href.replace(/SP-[A-Z0-9]{6}/, code);
    })
    .catch(() => {});
})();
