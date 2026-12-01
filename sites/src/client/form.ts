/// <reference lib="dom" />
// The request form script, served from the site's own origin as `assets/form.js`
// (T022). No framework, no inline script: configuration comes from the form's
// `data-config` attribute. Bundled by `src/client/build.mjs` into `form_js.ts`.
//
// Sends JSON to `POST /_api/form`: fields of contracts/sql-functions.md plus
// `website` (honeypot, must stay empty), `elapsed_ms` (time since the page was
// loaded) and `turnstile` (token). The Worker and SQL decide; this script only helps.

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
      ...source(),
    };
    for (const k of ["doctor_id", "item_id", "day"]) if (val(k)) fields[k] = val(k);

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
