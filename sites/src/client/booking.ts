/// <reference lib="dom" />
// The online booking script (spec 024 US9, T060), served from the site's own origin as `assets/booking.js`. No
// framework and no inline script: configuration comes from the container's `data-config`. Every text from the server
// goes into the page as a text node (never as HTML). When anything is missing (booking closed, no doctor offered,
// a network or script error) the request form next to it stays: the page always has a way to ask for a visit.
//
// Steps: doctor → branch (when more than one) → service (optional) → day → period or time (as the doctor's effective
// pick says) → name, phone with country code, consent → confirmation. Reads `GET /_api/booking/options` and
// `GET /_api/booking/slots`; writes `POST /_api/booking/book` with the honeypot, the time since load, the Turnstile
// token and an idempotency key (a retry after a lost answer books once).

interface Config {
  page: string;
  consent: string;
  consentText: string;
  privacy: string | null;
  privacyLabel: string;
  lang: string;
  def: string;
  min: number;
  preview: boolean;
  items: string[] | "all";
  tel: string | null;
  phone: string | null;
  wa: string | null;
  /** The site's own word for WhatsApp (never the Latin name on an Arabic page). */
  waLabel?: string;
  days: string[];
  daysShort?: string[];
  months: string[];
  am: string;
  pm: string;
  currency: Record<string, string>;
  ui: Record<string, string>;
  /** Spec 026 gaps: "arab" writes day and time labels in Arabic-Indic digits (the site's numerals setting). */
  nums?: "arab" | "latn";
  /** Spec 026 gaps: the hero card — doctor / branch / service as selects, the first doctor chosen, a strip of days. */
  compact?: boolean;
}
type I18n = Record<string, string>;
/** US10: an urgent visit offered today (fee from the clinic's catalog, places left, until when). */
interface Urgent { fee: number; left: number; until: string }
interface Branch { id: string; name: I18n; address?: I18n; mode: string; pick: string; confirm: string; ahead: number; urgent?: Urgent | null }
interface Service { id: string; name: I18n; minutes?: number; price?: number }
interface Doctor { id: string; name: I18n; title?: I18n; specialty?: I18n; branches: Branch[]; services: Service[] }
interface Options { ok?: boolean; open?: boolean; currency?: string; doctors?: Doctor[] }
interface Day { date: string; periods?: { id: string; starts: string; ends: string }[]; times?: string[] }
interface Slots { ok?: boolean; code?: string; pick?: string; mode?: string; days?: Day[]; urgent?: Urgent | null }
interface Booked {
  ok?: boolean; code?: string; kind?: string; confirm?: string; code_fallback?: boolean; day?: string; time?: string;
  period?: { starts: string; ends: string }; number?: number; est?: string; urgent?: boolean; fee?: number;
}
interface Turnstile { render(el: HTMLElement, opts: Record<string, unknown>): string; reset(id?: string): void }

const STARTED = Date.now();
const TS_SRC = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
const PARAMS = ["utm_source", "utm_medium", "utm_campaign", "utm_content", "fbclid", "gclid"];
const CODES = [["20", "+20 مصر / Egypt"], ["966", "+966 KSA"], ["971", "+971 UAE"], ["965", "+965 Kuwait"],
  ["974", "+974 Qatar"], ["973", "+973 Bahrain"], ["968", "+968 Oman"]];
let seq = 0;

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

function key(): string {
  const a = new Uint8Array(16);
  crypto.getRandomValues(a);
  return Array.from(a, (x) => x.toString(16).padStart(2, "0")).join("");
}

/** Arabic-Indic and Persian digits to Latin ones. */
function latin(s: string): string {
  return s.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660)).replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x6f0));
}

function el<K extends keyof HTMLElementTagNameMap>(tag: K, cls?: string, text?: string): HTMLElementTagNameMap[K] {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text !== undefined) e.textContent = text;
  return e;
}

function getJson<T>(url: string): Promise<T | null> {
  return fetch(url, { credentials: "same-origin", headers: { accept: "application/json" } })
    .then((r) => (r.ok ? r.json() : null))
    .catch(() => null);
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

function setup(app: HTMLElement): void {
  let cfg: Config;
  try {
    cfg = JSON.parse(app.getAttribute("data-config") || "{}");
  } catch (_) {
    return;
  }
  const card = app.parentElement;
  const fallback = card?.querySelector<HTMLElement>(".bk-fallback") ?? null;
  const u = cfg.ui;
  const num = (s: string) => (cfg.nums === "arab" ? s.replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]) : s);
  const tr = (m: I18n | undefined) => (m ? m[cfg.lang] || m[cfg.def] || Object.values(m).find((x) => x) || "" : "");
  const hm = (t: string) => {
    const [h, m] = t.split(":").map(Number);
    if (cfg.lang === "en" || cfg.lang === "ar") {
      const h12 = h % 12 === 0 ? 12 : h % 12;
      return num(`${h12}:${String(m).padStart(2, "0")}`) + ` ${h < 12 ? cfg.am : cfg.pm}`;
    }
    return num(t);
  };
  const dayLabel = (iso: string) => {
    const d = new Date(iso + "T12:00:00");
    return `${cfg.days[d.getDay()]} ${num(String(d.getDate()))} ${cfg.months[d.getMonth()]}`;
  };
  const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

  if (cfg.preview) return; // the preview keeps the request form (it does not send)

  const showFallback = () => {
    app.hidden = true;
    if (fallback) fallback.hidden = false;
  };

  getJson<Options>("/_api/booking/options").then((opt) => {
    if (!opt || opt.ok !== true || opt.open !== true || !Array.isArray(opt.doctors)) return; // the form stays
    const wanted = cfg.items === "all" ? null : new Set(cfg.items);
    const doctors = opt.doctors.filter((d) => d.branches?.length && (!wanted || wanted.has(d.id)));
    if (!doctors.length) return;
    try {
      start(doctors, opt.currency ?? "");
    } catch (_) {
      showFallback();
    }
  });

  function start(doctors: Doctor[], currency: string): void {
    const state: {
      doctor?: Doctor; branch?: Branch; service?: string; day?: Day; period?: string; time?: string; idem: string;
      urgent?: Urgent;
    } = { idem: key() };
    const sym = cfg.currency[currency] ?? currency;
    let token = "";
    let widget: string | undefined;
    let ts: Turnstile | null = null;
    let busy = false;

    app.textContent = "";
    app.hidden = false;
    if (fallback) fallback.hidden = true;
    const steps = el("div", "bk-steps");
    const msg = el("p", "f-msg");
    msg.setAttribute("role", "status");
    msg.setAttribute("aria-live", "polite");
    const other = el("button", "bk-link", u.request);
    other.type = "button";
    other.addEventListener("click", showFallback);
    // Compact card (fix round P0-7): one full-width «تأكيد الحجز», disabled until a time is picked; it then opens the
    // details step. The request form stays a quiet secondary link under it.
    const go = el("button", "btn btn-p btn-lg btn-block bk-go", u.book);
    go.type = "button";
    go.disabled = true;
    let goMode = "";
    go.addEventListener("click", () => {
      if (go.disabled) return;
      go.hidden = true;
      details(goMode);
    });
    // Fix round 4 (CRITIQUE4): the full card opens on a designed resting state — a three-step rail (doctor · time ·
    // your details) that follows the visitor, and one line saying what the first choice unlocks.
    const rail = el("ol", "bk-rail");
    const railSteps = [u.doctorIs, u.when, u.details].map((t, i) => {
      const li = el("li", undefined);
      li.append(el("b", undefined, num(String(i + 1))), el("span", undefined, t));
      rail.append(li);
      return li;
    });
    const mark = (at: number) => railSteps.forEach((li, i) => {
      li.className = i < at ? "done" : i === at ? "now" : "";
      if (i === at) li.setAttribute("aria-current", "step");
      else li.removeAttribute("aria-current");
    });
    const hint = el("p", "bk-hint", u.pickHint ?? "");
    app.append(...(cfg.compact ? [] : [rail]), steps, ...(cfg.compact || !u.pickHint ? [] : [hint]), msg, ...(cfg.compact ? [go] : []), other);
    mark(0);
    const ready = (mode: string | null) => {
      if (!cfg.compact) return;
      goMode = mode ?? "";
      go.disabled = mode === null;
      go.hidden = false;
      go.textContent = mode === "instant" || mode === null ? u.book : u.send;
    };
    const say = (text: string, kind: "ok" | "err" | "" = "") => {
      msg.textContent = text;
      msg.className = "f-msg" + (kind ? " " + kind : "");
    };

    /** A fieldset of radio chips; `onPick` runs with the chosen value. */
    const group = (step: string, legend: string, rows: { value: string; label: string; sub?: string }[],
      onPick: (v: string) => void, chosen?: string, boxCls = ""): HTMLFieldSetElement => {
      const fs = el("fieldset", "bk-step");
      fs.dataset.step = step;
      fs.append(el("legend", undefined, legend));
      const box = el("div", "chips" + (boxCls ? " " + boxCls : ""));
      const name = `bk${++seq}`;
      for (const r of rows) {
        const lab = el("label", "chip");
        const inp = el("input");
        inp.type = "radio";
        inp.name = name;
        inp.value = r.value;
        if (chosen === r.value) inp.checked = true;
        inp.addEventListener("change", () => onPick(r.value));
        const t = el("span", "chip-t", r.label);
        lab.append(inp, t);
        if (r.sub) lab.append(el("small", undefined, r.sub));
        box.append(lab);
      }
      fs.append(box);
      return fs;
    };
    /** Compact layout: a labelled select instead of a row of chips (doctor, branch, service). */
    const select = (step: string, legend: string, rows: { value: string; label: string }[], onPick: (v: string) => void,
      chosen?: string): HTMLElement => {
      const f = el("div", "bk-step bk-sel fld");
      f.dataset.step = step;
      const id = `bks${++seq}`;
      const l = el("label", undefined, legend);
      l.htmlFor = id;
      const sel = el("select");
      sel.id = id;
      for (const r of rows) {
        const o = el("option", undefined, r.label);
        o.value = r.value;
        if (chosen === r.value) o.selected = true;
        sel.append(o);
      }
      sel.addEventListener("change", () => onPick(sel.value));
      f.append(l, sel);
      return f;
    };
    const pickOne = cfg.compact
      ? (step: string, legend: string, rows: { value: string; label: string; sub?: string }[], onPick: (v: string) => void, chosen?: string) =>
        // Fix round P0-7: the option is the name alone (no «— specialty», which left a trailing dash when empty).
        select(step, legend, rows.map((r) => ({ value: r.value, label: r.label.trim() })), onPick, chosen)
      : group;
    /** Removes the steps after `step` (a new choice resets what depends on it). */
    const cut = (step: string) => {
      const order = ["doctor", "branch", "service", "day", "slot", "details"];
      const at = order.indexOf(step);
      steps.querySelectorAll<HTMLElement>(".bk-step").forEach((f) => {
        if (order.indexOf(f.dataset.step ?? "") > at) f.remove();
      });
      if (at < order.indexOf("details")) ready(null);
      say("");
    };

    let wanted: string | undefined;
    try {
      wanted = new URLSearchParams(location.search).get("service") ?? undefined;
    } catch (_) { /* no address */ }
    const onDoctor = (id: string) => {
      state.doctor = doctors.find((d) => d.id === id);
      state.branch = state.doctor?.branches[0];
      state.service = wanted && state.doctor?.services.some((v) => v.id === wanted) ? wanted : undefined;
      cut("doctor");
      afterDoctor();
    };
    /** Picks the service `id`: on the chosen doctor when they offer it, else on the first doctor who does. */
    const wantService = (id: string) => {
      wanted = id;
      if (state.doctor?.services.some((v) => v.id === id)) {
        state.service = id;
        cut("branch");
        afterBranch();
        return;
      }
      const d = doctors.find((x) => x.services.some((v) => v.id === id));
      if (d) onDoctor(d.id);
    };
    // Fix round 2 (thin data): a clinic with one doctor shows no doctor step — that doctor is chosen. Two or more
    // (full card) are rows with name and specialty, not a wall of chips.
    if (doctors.length > 1) {
      steps.append(pickOne("doctor", u.doctor, doctors.map((d) => ({
        value: d.id,
        label: tr(d.name),
        sub: (cfg.compact ? tr(d.specialty) || tr(d.title) : [tr(d.title), tr(d.specialty)].filter(Boolean).join(" · ")) || undefined,
      })), onDoctor, cfg.compact ? doctors[0].id : undefined, cfg.compact ? "" : "rows"));
    }
    // The hero card opens on the first doctor's days at once: the visitor sees real free times without a click.
    if (cfg.compact || doctors.length === 1) onDoctor(doctors[0].id);
    // A «احجز <service>» link elsewhere on the page (data-svc) or ?service= in the address preselects that service.
    document.addEventListener("click", (e) => {
      const a = (e.target as HTMLElement | null)?.closest?.("[data-svc]") as HTMLElement | null;
      const id = a?.getAttribute("data-svc");
      if (id) wantService(id);
    });

    /** Compact card: five day chips at a time, a ‹ › pager, the month of the first shown day at the legend's end. */
    function pager(fs: HTMLElement, values: string[]): void {
      const per = 5;
      const labels = Array.from(fs.querySelectorAll<HTMLElement>(".chips .chip"));
      if (!labels.length) return;
      const legend = fs.querySelector("legend")!;
      const head = el("div", "bk-dh");
      const month = el("span", "bk-month");
      // The arrows point the way the strip moves: in Arabic (right to left) later days are to the left.
      const rtl = cfg.lang === "ar";
      const prev = el("button", "bk-pg", rtl ? "›" : "‹");
      const next = el("button", "bk-pg", rtl ? "‹" : "›");
      prev.type = next.type = "button";
      prev.setAttribute("aria-label", cfg.lang === "ar" ? "الأيام السابقة" : "Earlier days");
      next.setAttribute("aria-label", cfg.lang === "ar" ? "الأيام التالية" : "Later days");
      const nav = el("span", "bk-pgs");
      if (labels.length > per) nav.append(prev, next);
      legend.after(head); // the legend stays the fieldset's first child (its accessible name)
      head.append(month, nav);
      // Fix round 5 (CRITIQUE5 P2): a closed day inside the shown five («الجمعة») is named under the strip, so the gap
      // never reads as a broken calendar.
      const gap = el("p", "bk-gap");
      fs.append(gap);
      let page = 0;
      const show = () => {
        labels.forEach((l, i) => (l.hidden = i < page * per || i >= (page + 1) * per));
        const vis = values.slice(page * per, (page + 1) * per).filter((v) => v && v !== "urgent");
        const shut = new Set<string>();
        for (let i = 1; i < vis.length; i++) {
          const a = new Date(vis[i - 1] + "T12:00:00"), b = new Date(vis[i] + "T12:00:00");
          for (let t = new Date(a.getTime() + 864e5); t < b; t = new Date(t.getTime() + 864e5)) shut.add(cfg.days[t.getDay()] ?? "");
        }
        shut.delete("");
        gap.textContent = shut.size ? (cfg.lang === "ar" ? "مقفول: " : "Closed: ") + [...shut].join(cfg.lang === "ar" ? "، " : ", ") : "";
        gap.hidden = !shut.size;
        prev.disabled = page === 0;
        next.disabled = (page + 1) * per >= labels.length;
        const v = values[page * per];
        const d = v && v !== "urgent" ? new Date(v + "T12:00:00") : null;
        month.textContent = d ? cfg.months[d.getMonth()] : "";
      };
      prev.addEventListener("click", () => { page = Math.max(0, page - 1); show(); });
      next.addEventListener("click", () => { page++; show(); });
      show();
    }
    /** Compact card: the first eight times, the rest behind «مواعيد أكتر». */
    function moreTimes(fs: HTMLElement): void {
      const labels = Array.from(fs.querySelectorAll<HTMLElement>(".chips .chip"));
      if (labels.length <= 8) return;
      labels.slice(8).forEach((l) => (l.hidden = true));
      const b = el("button", "bk-more", cfg.lang === "ar" ? "مواعيد أكتر" : "More times");
      b.type = "button";
      b.addEventListener("click", () => { labels.forEach((l) => (l.hidden = false)); b.remove(); });
      fs.append(b);
    }

    function afterDoctor(): void {
      const d = state.doctor;
      if (!d) return;
      if (d.branches.length > 1) {
        steps.append(pickOne("branch", u.branch, d.branches.map((b) => ({ value: b.id, label: tr(b.name) })), (id) => {
          state.branch = d.branches.find((b) => b.id === id);
          cut("branch");
          afterBranch();
        }, state.branch?.id));
      }
      afterBranch();
    }

    function afterBranch(): void {
      const d = state.doctor;
      if (!d) return;
      if (d.services.length) {
        steps.append(pickOne("service", u.service, [{ value: "", label: u.anyService }, ...d.services.map((v) => ({
          value: v.id,
          label: tr(v.name),
          sub: [v.minutes ? `${num(String(v.minutes))} ${u.minutes}` : "", typeof v.price === "number" ? `${num(v.price.toLocaleString("en-US"))} ${sym}` : ""]
            .filter(Boolean).join(" · ") || undefined,
        }))], (id) => {
          state.service = id || undefined;
          wanted = undefined;
          cut("service");
          loadDays();
        }, state.service ?? ""));
      }
      loadDays();
    }

    function loadDays(): void {
      const d = state.doctor;
      const b = state.branch;
      if (!d || !b) return;
      hint.remove();
      mark(1);
      state.day = undefined;
      state.period = undefined;
      state.time = undefined;
      const now = new Date();
      const to = new Date(now.getFullYear(), now.getMonth(), now.getDate() + Math.min(Math.max(b.ahead || 14, 1), 30));
      const q = new URLSearchParams({ doctor: d.id, branch: b.id, from: iso(now), to: iso(to) });
      if (state.service) q.set("service", state.service);
      say(u.loading);
      const want = `${d.id}|${b.id}|${state.service ?? ""}`;
      getJson<Slots>("/_api/booking/slots?" + q.toString()).then((sl) => {
        if (want !== `${state.doctor?.id}|${state.branch?.id}|${state.service ?? ""}`) return; // a newer choice
        cut(d.services.length ? "service" : d.branches.length > 1 ? "branch" : "doctor");
        if (!sl || sl.ok !== true || !sl.days) {
          if (sl && sl.code === "closed") return showFallback();
          return say(u.error, "err");
        }
        // US10: "urgent visit today" comes first when the clinic offers it (the server re-checks when booking).
        const urgent = sl.urgent ?? null;
        if (!sl.days.length && !urgent) return say(u.noDays, "err");
        const pick = sl.pick ?? b.pick;
        const strip = (iso: string) => {
          const dd = new Date(iso + "T12:00:00");
          // Fix round 2 (Clinical 1024 clip): the day name is shortened to its first word, never wrapped or cut.
          return { value: iso, label: num(String(dd.getDate())), sub: ((cfg.daysShort ?? cfg.days)[dd.getDay()] ?? "").split(" ")[0] };
        };
        // Fix round 4 (CRITIQUE4): every layout shows the day strip five days at a time with a pager — never a wall of
        // eleven day chips on a phone.
        const rows: { value: string; label: string; sub?: string }[] = sl.days.slice(0, 14).map((x) => strip(x.date));
        if (urgent) rows.unshift({ value: "urgent", label: u.urgent, sub: `${num(String(urgent.fee))} ${sym} · ${u.urgentUntil} ${hm(urgent.until)}` });
        // Compact card (booking-first hero): the first open day is chosen, so its times show at once (one tap less).
        const first = cfg.compact && !urgent ? sl.days[0]?.date : undefined;
        const dayFs = group("day", u.day, rows, (date) => {
          state.period = undefined;
          state.time = undefined;
          cut("day");
          if (date === "urgent" && urgent) {
            state.urgent = urgent;
            state.day = { date: iso(new Date()) };
            return details("instant");
          }
          state.urgent = undefined;
          state.day = sl.days!.find((x) => x.date === date);
          afterDay(pick, sl.mode ?? b.mode);
        }, first, "days");
        steps.append(dayFs);
        pager(dayFs, rows.map((x) => x.value));
        if (first) {
          state.day = sl.days.find((x) => x.date === first);
          afterDay(pick, sl.mode ?? b.mode);
        }
      });
    }

    function afterDay(pick: string, mode: string): void {
      const day = state.day;
      if (!day) return;
      const rows: { value: string; label: string }[] = [];
      for (const t of day.times ?? []) rows.push({ value: "t:" + t, label: hm(t) });
      if (pick !== "day") {
        for (const p of day.periods ?? []) rows.push({ value: "p:" + p.id, label: `${hm(p.starts)} – ${hm(p.ends)}` });
      }
      if (rows.length) {
        steps.append(group("slot", day.times?.length ? u.time : u.period, rows, (v) => {
          state.time = v.startsWith("t:") ? v.slice(2) : undefined;
          state.period = v.startsWith("p:") ? v.slice(2) : undefined;
          cut("slot");
          if (cfg.compact) ready(mode);
          else details(mode);
        }, undefined, "times"));
        moreTimes(steps.lastElementChild as HTMLElement);
      } else if (cfg.compact) {
        ready(mode);
      } else {
        details(mode);
      }
    }

    function details(mode: string): void {
      mark(2);
      const fs = el("fieldset", "bk-step");
      fs.dataset.step = "details";
      fs.append(el("legend", undefined, u.details));
      const grid = el("div", "f-grid");
      const field = (label: string, input: HTMLElement, wide = false) => {
        const id = `bkf${++seq}`;
        input.id = id;
        const f = el("div", "fld" + (wide ? " wide" : ""));
        const l = el("label", undefined, label);
        l.htmlFor = id;
        f.append(l, input);
        grid.append(f);
      };
      const name = el("input");
      name.type = "text";
      name.name = "name";
      name.required = true;
      name.minLength = 2;
      name.maxLength = 80;
      name.autocomplete = "name";
      field(u.name, name, true);
      const cc = el("select");
      cc.name = "cc";
      cc.autocomplete = "tel-country-code";
      for (const [v, label] of CODES) {
        const o = el("option", undefined, label);
        o.value = v;
        cc.append(o);
      }
      field(u.country, cc);
      const phone = el("input");
      phone.type = "tel";
      phone.name = "phone";
      phone.inputMode = "tel";
      phone.required = true;
      phone.maxLength = 20;
      phone.autocomplete = "tel-national";
      phone.dir = "ltr";
      field(u.phone, phone);
      // "Booking for someone else": the visit is another person's on this phone (a child, a husband / wife, a parent).
      // The visitor's own name is optional; the clinic keeps the phone's owner and the person apart.
      const forBox = el("input");
      forBox.type = "checkbox";
      forBox.name = "for_other";
      const forLbl = el("label", "chk");
      forLbl.append(forBox, " " + u.forOther);
      const forRow = el("div", "fld wide");
      forRow.append(forLbl);
      grid.append(forRow);
      const rel = el("select");
      rel.name = "relation";
      for (const [v, k] of [["son", "relSon"], ["daughter", "relDaughter"], ["husband", "relHusband"], ["wife", "relWife"], ["father", "relFather"], ["mother", "relMother"], ["brother", "relBrother"], ["sister", "relSister"], ["relative", "relRelative"], ["other", "relOther"]]) {
        const o = el("option", undefined, u[k] ?? v);
        o.value = v;
        rel.append(o);
      }
      const booker = el("input");
      booker.type = "text";
      booker.name = "booker";
      booker.maxLength = 80;
      booker.autocomplete = "off";
      const forWrap = el("div", "f-grid wide");
      forWrap.hidden = true;
      const addIn = (label: string, input: HTMLElement) => {
        const id = `bkf${++seq}`;
        input.id = id;
        const f = el("div", "fld");
        const l = el("label", undefined, label);
        l.htmlFor = id;
        f.append(l, input);
        forWrap.append(f);
      };
      addIn(u.relation, rel);
      addIn(u.yourName, booker);
      grid.append(forWrap);
      forBox.addEventListener("change", () => {
        forWrap.hidden = !forBox.checked;
      });
      const hp = el("div", "hp");
      hp.setAttribute("aria-hidden", "true");
      const hpi = el("input");
      hpi.type = "text";
      hpi.name = "website";
      hpi.tabIndex = -1;
      hpi.autocomplete = "off";
      hp.append(hpi);
      const tsBox = el("div", "ts-box");
      const consent = el("p", "consent", cfg.consentText);
      if (cfg.privacy) {
        const a = el("a", undefined, cfg.privacyLabel);
        a.href = cfg.privacy;
        consent.append(" ", a);
      }
      const btn = el("button", "btn btn-p btn-lg btn-block", state.urgent ? u.bookUrgent : mode === "instant" ? u.book : u.send);
      const fee = state.urgent ? el("p", "bk-fee", `${u.urgentFee}: ${num(String(state.urgent.fee))} ${sym}. ${u.urgentNote}`) : null;
      btn.type = "submit";
      const form = el("form", "bk-form");
      form.noValidate = true;
      form.append(grid, hp, tsBox, consent, ...(fee ? [fee] : []), btn);
      fs.append(form);
      steps.append(fs);
      if (!cfg.compact) name.focus();
      else fs.scrollIntoView?.({ block: "nearest", behavior: "smooth" });

      fetch("/_api/state", { credentials: "same-origin", headers: { accept: "application/json" } })
        .then((r) => (r.ok ? r.json() : null))
        .then((st: { form?: string; turnstile?: string } | null) => {
          if (!st) return;
          if (st.form === "closed") return showFallback();
          if (st.turnstile) {
            loadTurnstile((t) => {
              ts = t;
              widget = t.render(tsBox, {
                sitekey: st.turnstile,
                action: "booking",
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
        name.removeAttribute("aria-invalid");
        phone.removeAttribute("aria-invalid");
        if (name.value.trim().length < 2) {
          name.setAttribute("aria-invalid", "true");
          name.focus();
          return say(u.invalidName, "err");
        }
        const digits = latin(phone.value).replace(/\D/g, "").replace(/^0+/, "");
        if (digits.length < 7 || digits.length > 12) {
          phone.setAttribute("aria-invalid", "true");
          phone.focus();
          return say(u.invalidPhone, "err");
        }
        if (!state.doctor || !state.day || (!state.time && !state.period && (state.day.times?.length ?? 0) > 0)) {
          return say(u.pickFirst, "err");
        }
        const body: Record<string, unknown> = {
          page: cfg.page,
          idem: state.idem,
          name: name.value.trim().replace(/\s+/g, " ").slice(0, 80),
          phone: "+" + cc.value + digits,
          consent: cfg.consent,
          doctor_id: state.doctor.id,
          branch_id: state.branch?.id,
          item_id: state.service,
          day: state.day.date,
          time: state.time,
          period_id: state.period,
          urgent: state.urgent ? "1" : undefined,
          for_other: forBox.checked ? "1" : undefined,
          relation: forBox.checked ? rel.value : undefined,
          booker: forBox.checked && booker.value.trim().length >= 2 ? booker.value.trim().replace(/\s+/g, " ").slice(0, 80) : undefined,
          website: hpi.value,
          ...source(),
        };
        busy = true;
        btn.disabled = true;
        say(u.sending);
        const wait = Math.max(0, (cfg.min || 0) * 1000 - (Date.now() - STARTED) + 50);
        setTimeout(() => send({ ...body, elapsed_ms: Date.now() - STARTED, turnstile: token }), wait);
      });

      const send = (body: Record<string, unknown>) =>
        fetch("/_api/booking/book", {
          method: "POST",
          credentials: "same-origin",
          headers: { "content-type": "application/json", accept: "application/json" },
          body: JSON.stringify(body),
        })
          .then((r) => r.json().catch(() => ({ ok: false, code: r.status === 429 ? "limited" : "error" })))
          .then((res: Booked) => {
            if (res.ok) return done(res);
            state.idem = key(); // a definitive answer: the next try is a new booking
            if (res.code === "closed") return showFallback();
            if (res.code === "taken") {
              say(u.taken, "err");
              return loadDays();
            }
            say(res.code === "limited" ? u.limited : u.error, "err");
          })
          .catch(() => say(u.error, "err")) // the same key is kept: a retry cannot book twice
          .finally(() => {
            busy = false;
            btn.disabled = false;
            token = "";
            if (ts) ts.reset(widget);
          });
    }

    function done(res: Booked): void {
      const d = state.doctor!;
      const b = state.branch;
      app.textContent = "";
      const box = el("div", "bk-done");
      // Fix round: one message per mode — booked and confirmed at once: «تم الحجز»; anything the clinic still confirms:
      // «وصل طلبك» + when they will call. Never «confirmed» next to «we will call to confirm».
      const sure = res.kind === "booked" && (res.confirm === undefined || res.confirm === "instant");
      const h = el("h3", undefined, res.urgent && sure ? u.urgentBooked : sure ? u.booked : u.requested);
      h.tabIndex = -1;
      box.append(h);
      const dl = el("dl", "bk-sum");
      const row = (k: string, v: string) => {
        if (!v) return;
        const w = el("div");
        w.append(el("dt", undefined, k), el("dd", undefined, v));
        dl.append(w);
      };
      row(u.doctorIs, tr(d.name));
      if (b) row(u.branch, [tr(b.name), tr(b.address)].filter(Boolean).join(" — "));
      const when = res.day ? dayLabel(res.day) : "";
      const at = res.time ? hm(res.time) : res.period ? `${hm(res.period.starts)} – ${hm(res.period.ends)}` : "";
      row(u.when, [when, at].filter(Boolean).join(" · "));
      if (res.number) row(u.number, num(String(res.number)));
      if (res.est) row(u.est, hm(res.est));
      if (res.urgent && typeof res.fee === "number") row(u.urgentFee, `${num(String(res.fee))} ${sym}`);
      box.append(dl);
      if (b && tr(b.address)) {
        const a = el("a", undefined, u.map);
        a.href = "https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(tr(b.address));
        a.rel = "noopener";
        a.target = "_blank";
        const p = el("p");
        p.append(a);
        box.append(p);
      }
      if (!sure) box.append(el("p", undefined, u.callBack));
      box.append(el("p", "consent", u.change));
      const acts = el("div", "actions");
      if (cfg.tel) {
        const a = el("a", "btn btn-o", cfg.phone ?? cfg.tel.replace(/^tel:/, ""));
        a.href = cfg.tel;
        a.dir = "ltr";
        acts.append(a);
      }
      if (cfg.wa) {
        const a = el("a", "btn btn-wa", cfg.waLabel ?? "WhatsApp");
        a.href = cfg.wa;
        a.rel = "noopener";
        a.target = "_blank";
        acts.append(a);
      }
      if (acts.childNodes.length) box.append(acts);
      app.append(box);
      // Booked: the floating WhatsApp prompt steps aside (the confirmation carries its own contact actions).
      document.documentElement.classList.add("bk-booked");
      h.focus();
    }
  }
}

document.querySelectorAll<HTMLElement>("[data-syn-booking]").forEach((app) => {
  try {
    setup(app);
  } catch (_) {
    app.hidden = true;
  }
});

export {};
