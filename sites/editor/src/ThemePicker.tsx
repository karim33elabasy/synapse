// The theme picker (spec 026 gaps): the clinic's own home page drawn live in each of the five themes, side by side,
// with the theme's name, its character in one line and what it suits best; «طبّق» switches the whole site (content
// untouched) and the toast offers «تراجع». Plus the brand-colour control that says, per theme, where the colour goes,
// with a small live sample of those places.

import { useEffect, useMemo, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { THEME_KEYS, THEMES, rolesOf, themeKeyOf } from "../../src/index.ts";
import type { Theme } from "../../src/index.ts";
import { previewDoc } from "./Dialogs.tsx";
import { Icon } from "./icons.tsx";
import { setTheme } from "./save.ts";
import { getState, toast, useStore } from "./state.ts";

type Lang = "ar" | "en";
const L = (ui: string, ar: string, en: string) => (ui === "ar" ? ar : en);

/** One line of character and what each theme suits best (shown on the cards). */
export const THEME_NOTES: Record<string, { char: { ar: string; en: string }; best: { ar: string; en: string } }> = {
  clinical: { char: { ar: "منظّم وواضح، الحجز أول حاجة تشوفها", en: "Orderly and clear, booking comes first" },
    best: { ar: "المراكز متعددة التخصصات والعيادات اللي بتعتمد على الحجز أونلاين", en: "Polyclinics and practices that live on online booking" } },
  atelier: { char: { ar: "تحريري هادي، ورق عاجي وأقواس وأرقام سيريف", en: "Quiet editorial: ivory, arches, serif numerals" },
    best: { ar: "دكتور باسمه، أسنان وتجميل راقي", en: "A named doctor, premium dental and aesthetics" } },
  warm: { char: { ar: "ناعم ودافي ومطمّن", en: "Soft, warm and reassuring" },
    best: { ar: "أطفال، نسا وولادة، علاج طبيعي ونفسي", en: "Paediatrics, women's health, physio and therapy" } },
  bold: { char: { ar: "جريء وتسويقي، الأسعار والعروض قدام", en: "Bold and promotional, prices and offers up front" },
    best: { ar: "عروض وحملات إعلانات، ليزر وتبييض وتجميل", en: "Offers and ad campaigns, laser, whitening, aesthetics" } },
  noir: { char: { ar: "سينمائي فاخر، أسود دافي ولمسة شامبين", en: "Cinematic luxury, warm black and champagne" },
    best: { ar: "تجميل فاخر وعيادات VIP", en: "Luxury aesthetics and VIP clinics" } },
};

/** The home page in a given theme, as a self-contained document. */
function useHomeDoc(pack: string | null): string {
  const b = useStore((s) => s.bundle)!;
  const working = useStore((s) => s.working);
  const lang = useStore((s) => s.lang);
  return useMemo(() => {
    if (!pack) return "";
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: working[p.id] ?? p.draft }));
    const theme = { ...(b.site.theme ?? {}), pack } as Theme;
    return previewDoc({ ...b, site: { ...b.site, theme } }, pages, "", lang)
      .replace("</head>", "<style>html,body{overflow:hidden!important}.wa-fab{display:none!important}</style></head>");
  }, [pack, b.site.theme, b.data, working, lang]);
}

function Shot({ pack, width, height }: { pack: string; width: number; height: number }) {
  const box = useRef<HTMLDivElement>(null);
  const [seen, setSeen] = useState(false);
  useEffect(() => {
    const io = new IntersectionObserver((e) => e.some((x) => x.isIntersecting) && setSeen(true), { rootMargin: "200px" });
    io.observe(box.current!);
    return () => io.disconnect();
  }, []);
  const doc = useHomeDoc(seen ? pack : null);
  const scale = width / 1280;
  return (
    <div className="ed-tp-shot" ref={box} style={{ width, height }}>
      {doc ? <iframe title="" tabIndex={-1} aria-hidden="true" sandbox="allow-same-origin" srcDoc={doc} style={{ width: 1280, height: height / scale, transform: `scale(${scale})` }} /> : <span className="ed-spin" />}
    </div>
  );
}

/** Applies a theme with an undo in the toast. */
export function applyTheme(pack: string, ui: string): void {
  const prev = (getState().bundle?.site.theme ?? {}) as Theme;
  const from = themeKeyOf(prev as { pack?: unknown; style?: unknown });
  if (from === pack) return;
  setTheme({ ...prev, pack } as Theme);
  const name = THEMES[pack as keyof typeof THEMES]?.name[ui as Lang] ?? pack;
  toast(L(ui, `الموقع بقى بثيم «${name}» — الكلام والصور زي ما هي`, `The site now uses «${name}» — your content is unchanged`), "ok",
    { label: L(ui, "تراجع", "Undo"), run: () => setTheme(prev) });
}

export function ThemePicker({ onClose }: { onClose: () => void }) {
  const ui = useStore((s) => s.ui) as Lang;
  const theme = useStore((s) => s.bundle!.site.theme) as Theme;
  const cur = themeKeyOf(theme as { pack?: unknown; style?: unknown });
  const [w, setW] = useState(Math.min(420, Math.floor((window.innerWidth - 160) / 3)));
  useEffect(() => {
    const on = () => setW(Math.min(420, Math.floor((window.innerWidth - 160) / 3)));
    addEventListener("resize", on);
    const esc = (e: KeyboardEvent) => e.key === "Escape" && onClose();
    addEventListener("keydown", esc);
    return () => { removeEventListener("resize", on); removeEventListener("keydown", esc); };
  }, []);
  return createPortal(
    <div className="ed-dialog ed-tp" role="dialog" aria-modal="true" aria-label={L(ui, "اختار ثيم الموقع", "Choose the site's theme")}>
      <div className="ed-dialog-card ed-tp-card">
        <div className="ed-dialog-head">
          <h2><Icon n="palette" />{L(ui, "اختار ثيم الموقع", "Choose the site's theme")}</h2>
          <span className="ed-hint small">{L(ui, "دي صفحتك الرئيسية نفسها في كل ثيم. الكلام والصور والحجز زي ما هم.", "This is your own home page in each theme. Text, photos and booking stay as they are.")}</span>
          <button type="button" className="ed-iconbtn" aria-label={L(ui, "اقفل", "Close")} onClick={onClose}><Icon n="close" /></button>
        </div>
        <div className="ed-tp-grid" role="radiogroup" aria-label={L(ui, "الثيمات", "Themes")}>
          {THEME_KEYS.map((k) => {
            const d = THEMES[k];
            const n = THEME_NOTES[k];
            const on = cur === k;
            return (
              <article key={k} className={"ed-tp-item" + (on ? " on" : "")} data-theme={k}>
                <button type="button" role="radio" aria-checked={on} className="ed-tp-prev" onClick={() => applyTheme(k, ui)} aria-label={`${d.name[ui]} — ${n?.char[ui] ?? ""}`}>
                  <Shot pack={k} width={w} height={Math.round(w * 0.78)} />
                  {on ? <span className="ed-tp-cur"><Icon n="check" size={14} />{L(ui, "الثيم الحالي", "Current theme")}</span> : null}
                </button>
                <div className="ed-tp-meta">
                  <h3>{d.name[ui] ?? d.name.ar}</h3>
                  <p className="ed-tp-char">{n?.char[ui] ?? d.tagline[ui]}</p>
                  {n ? <p className="ed-tp-best"><b>{L(ui, "مناسب لـ: ", "Best for: ")}</b>{n.best[ui]}</p> : null}
                  <button type="button" className={"ed-btn sm" + (on ? " ghost" : " primary")} disabled={on} onClick={() => applyTheme(k, ui)}>
                    {on ? L(ui, "مستخدم دلوقتي", "In use") : L(ui, "طبّق الثيم ده", "Apply this theme")}</button>
                </div>
              </article>
            );
          })}
        </div>
      </div>
    </div>,
    document.body,
  );
}

/** How the theme uses the brand colour, with a live sample of each place. */
const BRAND_USE: Record<string, { ar: string; en: string }> = {
  clinical: { ar: "الثيم ده بيلوّن بيه زرار الحجز واللينكات ونقطة «متاح» — والباقي أبيض ورمادي بارد.", en: "Colours the booking button, links and the «available» dot — the rest stays white and cool grey." },
  atelier: { ar: "الثيم ده بيستخدمه بهدوء: أرقام الأقسام والخطوط الرفيعة واللينكات. الزراير بلون الحبر.", en: "Used quietly: section numbers, hairlines and links. Buttons stay ink-coloured." },
  warm: { ar: "الثيم ده بيلوّن بيه الزراير والخط اللي تحت الكلمة المهمة والخلفيات الناعمة.", en: "Colours buttons, the underline under the key word and soft backgrounds." },
  bold: { ar: "الثيم ده بيخليه اللون القوي الوحيد: الأسعار والستيكرات والزراير.", en: "Makes it the one loud colour: prices, stickers and buttons." },
  noir: { ar: "الثيم ده بيحوّله للمسة شامبين على الأسود: الأرقام والنجوم والتفاصيل الصغيرة.", en: "Turns it into a champagne touch on black: numbers, stars and small details." },
};

export function BrandColor({ value, onChange, onReset }: { value: string; onChange: (v: string) => void; onReset?: () => void }) {
  const ui = useStore((s) => s.ui) as Lang;
  const theme = useStore((s) => s.bundle!.site.theme) as Theme;
  const k = themeKeyOf(theme as { pack?: unknown; style?: unknown });
  const r = rolesOf(THEMES[k], value, null);
  return (
    <div className="ed-brandc">
      <label className="ed-brand-row">
        <input type="color" value={value} onChange={(e) => onChange(e.target.value.toLowerCase())} aria-label={L(ui, "لون البراند", "Brand colour")} />
        <span>{L(ui, "لون البراند", "Brand colour")}</span><code dir="ltr">{value}</code>
        {onReset ? <button type="button" className="ed-link xs" onClick={onReset}>{L(ui, "رجّع لون الثيم", "Theme default")}</button> : null}
      </label>
      <p className="ed-hint small">{BRAND_USE[k]?.[ui]}</p>
      <div className="ed-brandc-demo" style={{ background: r.bg, color: r.ink, borderColor: r.line }} aria-hidden="true">
        <span className="d-btn" style={{ background: r["btn-bg"], color: r["btn-ink"] }}>{L(ui, "احجز", "Book")}</span>
        <span className="d-link" style={{ color: r["brand-text"] }}>{L(ui, "شوف الخدمات", "See services")}</span>
        <span className="d-num" style={{ color: r["brand-text"] }}>01</span>
        <span className="d-star" style={{ color: r.star }}>★ 4.9</span>
        <span className="d-band" style={{ background: r.band, color: r["brand-on-dark"] }}>{L(ui, "عرض", "Offer")}</span>
      </div>
      <p className="ed-hint small">{L(ui, "الثيم بيظبط درجة اللون عشان الكلام يتقري — لو اللون فاتح أوي بيغمّقه في الكلام.", "The theme tunes the shade so text stays readable — a very light colour is deepened for text.")}</p>
    </div>
  );
}
