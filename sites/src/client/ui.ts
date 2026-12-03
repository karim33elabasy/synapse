// `assets/ui.js` (builder v2, spec 025): small progressive enhancements. Every feature works without it: embeds stay a
// link to the provider, tabs show every panel with its heading, counters show the final number, countdowns show the
// end date, and animated blocks are visible. Reads only our own `data-*` attributes; writes with DOM APIs (no HTML
// strings); builds frame addresses from fixed templates after checking the id again.

import { wireMenu } from "./menu.ts";

const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
document.documentElement.classList.add("js");
wireMenu();

// Horizontal strips (snap rows, day / time chips): a strip that actually overflows takes the keyboard focus, so the
// arrow keys scroll it (a mouse gets a thin scrollbar from the stylesheet).
const strips = () => {
  for (const el of document.querySelectorAll<HTMLElement>(".snap, .snap-m, .snap-row, .e-slides .ss")) {
    const over = el.scrollWidth > el.clientWidth + 2;
    if (over && !el.hasAttribute("tabindex")) {
      el.tabIndex = 0;
      el.dataset.strip = "1";
    } else if (!over && el.dataset.strip) {
      el.removeAttribute("tabindex");
      delete el.dataset.strip;
    }
  }
};
strips();
let stripT = 0;
addEventListener("resize", () => {
  clearTimeout(stripT);
  stripT = setTimeout(strips, 200);
});

// Embeds: click to load, sandboxed, privacy-enhanced hosts only.
const EMB: Record<string, { re: RegExp; src: (id: string, z?: string) => string; allow: string }> = {
  yt: { re: /^[A-Za-z0-9_-]{11}$/, src: (id) => `https://www.youtube-nocookie.com/embed/${id}?autoplay=1&rel=0`, allow: "autoplay; encrypted-media; picture-in-picture; fullscreen" },
  vm: { re: /^[0-9]{6,12}$/, src: (id) => `https://player.vimeo.com/video/${id}?autoplay=1&dnt=1`, allow: "autoplay; fullscreen; picture-in-picture" },
  gm: { re: /^.{1,200}$/, src: (q, z) => `https://www.google.com/maps?q=${encodeURIComponent(q)}&z=${/^\d{1,2}$/.test(z ?? "") ? z : "15"}&output=embed`, allow: "" },
};
document.addEventListener("click", (ev) => {
  const a = (ev.target as Element | null)?.closest?.(".emb-f");
  const box = a?.parentElement;
  if (!a || !box || !box.dataset.emb) return;
  const [kind, id, z] = [box.dataset.emb.slice(0, 2), box.dataset.id ?? "", box.dataset.z];
  const e = EMB[kind];
  if (!e || !e.re.test(id)) return;
  ev.preventDefault();
  const f = document.createElement("iframe");
  f.src = e.src(id, z);
  f.title = box.dataset.title ?? "";
  f.loading = "lazy";
  f.referrerPolicy = "strict-origin-when-cross-origin";
  f.setAttribute("sandbox", "allow-scripts allow-same-origin allow-presentation allow-popups allow-popups-to-escape-sandbox");
  if (e.allow) f.setAttribute("allow", e.allow);
  f.setAttribute("allowfullscreen", "");
  box.replaceChildren(f);
});

// Tabs.
for (const t of document.querySelectorAll<HTMLElement>(".e-tabs")) {
  const btns = [...t.querySelectorAll<HTMLButtonElement>(".tl button")];
  const panels = [...t.querySelectorAll<HTMLElement>(".tp")];
  const show = (i: number) => {
    btns.forEach((b, k) => {
      b.setAttribute("aria-selected", String(k === i));
      b.tabIndex = k === i ? 0 : -1;
    });
    panels.forEach((p, k) => (p.hidden = k !== i));
  };
  btns.forEach((b, i) => {
    b.addEventListener("click", () => show(i));
    b.addEventListener("keydown", (e) => {
      const d = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
      if (!d) return;
      const rtl = getComputedStyle(t).direction === "rtl";
      const n = (i + (rtl ? -d : d) + btns.length) % btns.length;
      show(n);
      btns[n].focus();
    });
  });
  show(0);
}

// Countdowns: `data-until` is the clinic's local time `YYYY-MM-DDTHH:MM`, read as the visitor's local time.
for (const el of document.querySelectorAll<HTMLElement>("[data-until]")) {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/.exec(el.dataset.until ?? "");
  if (!m) continue;
  const end = new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]).getTime();
  const cells = [...el.querySelectorAll<HTMLElement>(".cd b")];
  const endEl = el.querySelector<HTMLElement>(".cd-end");
  const box = el.querySelector<HTMLElement>(".cd");
  const date = el.querySelector<HTMLElement>(".cd-date");
  if (date) date.hidden = true;
  const tick = () => {
    let s = Math.max(0, Math.floor((end - Date.now()) / 1000));
    if (s === 0) {
      if (box) box.hidden = true;
      if (endEl) endEl.hidden = false;
      return false;
    }
    const v = [Math.floor(s / 86400), Math.floor((s %= 86400) / 3600), Math.floor((s %= 3600) / 60), s % 60];
    cells.forEach((c, i) => (c.textContent = String(v[i] ?? 0).padStart(2, "0")));
    if (box) box.hidden = false;
    return true;
  };
  if (tick()) {
    const h = setInterval(() => {
      if (!tick()) clearInterval(h);
    }, 1000);
  }
}

// Entrance animations and counters, when they come into view.
const seen = (el: Element, f: () => void) => {
  if (!("IntersectionObserver" in window)) return f();
  const io = new IntersectionObserver((es) => {
    for (const e of es) if (e.isIntersecting) {
      io.disconnect();
      f();
    }
  }, { rootMargin: "0px 0px -8% 0px" });
  io.observe(el);
};
for (const el of document.querySelectorAll(".an")) {
  if (reduce) el.classList.add("in");
  else seen(el, () => el.classList.add("in"));
}
for (const el of document.querySelectorAll<HTMLElement>("[data-count]")) {
  const to = Number(el.dataset.count);
  if (!Number.isFinite(to) || reduce) continue;
  const fmt = (n: number) => String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  el.textContent = fmt(0);
  seen(el, () => {
    const t0 = performance.now();
    const step = (t: number) => {
      const k = Math.min(1, (t - t0) / 1200);
      el.textContent = fmt(to * (1 - Math.pow(1 - k, 3)));
      if (k < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  });
}

// Custom code frames (spec 025): the only message accepted is the height, from that frame's own window; clamped.
addEventListener("message", (e) => {
  const d = e.data as { syn?: unknown; h?: unknown } | null;
  if (!d || d.syn !== "h" || typeof d.h !== "number" || !Number.isFinite(d.h)) return;
  for (const f of document.querySelectorAll<HTMLIFrameElement>("iframe.code-f[data-code=auto]")) {
    if (f.contentWindow === e.source) f.style.height = Math.min(4000, Math.max(40, Math.ceil(d.h))) + "px";
  }
});

// Spec 026: carousel arrows (CSS scroll-snap does the rest) and the before / after slider (a range input; the
// picture is clipped through a CSS variable set with the CSSOM, never a style attribute in the markup).
for (const nav of document.querySelectorAll<HTMLElement>(".snap-nav[data-snap]")) {
  const list = document.getElementById(nav.dataset.snap ?? "");
  if (!list) continue;
  for (const b of nav.querySelectorAll<HTMLButtonElement>("button[data-dir]")) {
    b.addEventListener("click", () => {
      const card = list.querySelector<HTMLElement>(":scope > li");
      const step = (card?.offsetWidth ?? list.clientWidth) + 24;
      const rtl = getComputedStyle(list).direction === "rtl";
      list.scrollBy({ left: Number(b.dataset.dir) * step * (rtl ? -1 : 1), behavior: reduce ? "auto" : "smooth" });
    });
  }
}
for (const r of document.querySelectorAll<HTMLInputElement>("input[data-ba]")) {
  const box = r.closest<HTMLElement>(".ba-sl");
  const set = () => box?.style.setProperty("--pos", `${Math.min(100, Math.max(0, Number(r.value)))}%`);
  r.addEventListener("input", set);
  set();
}

// Spec 026 gaps: the next free slot of each doctor (and of the clinic, `data-next="any"`) from the booking API, which
// the Worker caches for a minute. Nothing shows until a real answer arrives; booking off or no free day → stays hidden
// (a callout keeps the value the owner wrote).
{
  const spots = [...document.querySelectorAll<HTMLElement>("[data-next]")];
  if (spots.length) {
    const html = document.documentElement;
    const ar = html.lang === "ar";
    const arab = ar && html.dataset.nums === "arab";
    const num = (s: string) => (arab ? s.replace(/[0-9]/g, (d) => "٠١٢٣٤٥٦٧٨٩"[Number(d)]) : s);
    const DAYS = ar ? ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"] : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    const hm = (t: string) => {
      const m = /^(\d{1,2}):(\d{2})/.exec(t);
      if (!m) return "";
      const h = Number(m[1]);
      return num(`${h % 12 === 0 ? 12 : h % 12}:${m[2]}`) + (ar ? (h < 12 ? " ص" : " م") : h < 12 ? " am" : " pm");
    };
    const iso = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
    const label = (x: { day?: unknown; time?: unknown }) => {
      if (typeof x.day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(x.day)) return "";
      const now = new Date();
      const tmr = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
      const d = new Date(x.day + "T12:00:00");
      const day = x.day === iso(now) ? (ar ? "النهارده" : "Today") : x.day === iso(tmr) ? (ar ? "بكرة" : "Tomorrow") : DAYS[d.getDay()];
      const at = typeof x.time === "string" ? hm(x.time) : "";
      return at ? `${day} ${at}` : day;
    };
    fetch("/_api/booking/next", { credentials: "same-origin", headers: { accept: "application/json" } })
      .then((r) => (r.ok ? r.json() : null))
      .then((res: { ok?: boolean; doctors?: Record<string, { day?: string; time?: string }>; any?: { day?: string; time?: string } } | null) => {
        if (!res || res.ok !== true) return;
        for (const el of spots) {
          const id = el.dataset.next ?? "";
          const x = id === "any" ? res.any : res.doctors?.[id];
          const t = x ? label(x) : "";
          if (!t) continue;
          const slot = el.querySelector<HTMLElement>(id === "any" ? ".nv" : "b");
          if (!slot) continue;
          slot.textContent = t;
          el.hidden = false;
          el.classList.add("live");
        }
      })
      .catch(() => {});
  }
}
