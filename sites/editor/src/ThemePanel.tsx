// Theme tab (spec 025 US6, T205): the clinic's brand palette with pickers, tonal scales, contrast warnings with an
// automatic fix, light / dark, colours pulled from the logo (sampled in the browser), self-hosted fonts, corners,
// buttons and the design feel. Every change restyles the canvas at once and is saved after a pause; a palette the
// platform locked is read-only.

import { useMemo, useState } from "react";
import { BUTTON_STYLES, CORNERS, FONT_KEYS, MAX_SWATCHES, PALETTES, STYLES, THEME_KEYS, THEMES, contrast, paletteReport, rolesOf, themeKeyOf, tonalScale } from "../../src/index.ts";
import type { Theme } from "../../src/index.ts";
import { fontFaces } from "../../src/css2.ts";
import { resolveTheme } from "../../src/theme.ts";
import { WEB_FONTS } from "../../src/catalog.ts";
import { valueLabel } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { setTheme } from "./save.ts";
import { applyTheme, BrandColor, THEME_NOTES, ThemePicker } from "./ThemePicker.tsx";
import { openMedia, useStore, useT } from "./state.ts";

type Colors = Record<string, string>;
const DARK: Colors = { bg: "#0b1220", surface: "#131c2e", text: "#e5edf7", muted: "#9fb0c6", soft: "#16213a" };

export default function ThemePanel() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const saveState = useStore((s) => s.themeSave);
  const theme = (b.site.theme ?? {}) as Theme & { swatches?: { name: string; hex: string }[] };
  const locked = (b.site.settings as { palette_locked?: unknown } | undefined)?.palette_locked === true || saveState === "locked";
  const th = useMemo(() => resolveTheme(theme, b.data), [theme, b.data]);
  const colors: Colors = { primary: th.palette.primary, accent: th.palette.accent, bg: th.colors.bg, surface: th.colors.surface, text: th.colors.text,
    soft: th.colors.soft, ...(th.colors.muted ? { muted: th.colors.muted } : {}) };
  const set = (patch: Partial<Theme> & Record<string, unknown>) => !locked && setTheme({ ...theme, ...patch } as Theme);
  const setColor = (k: string, v: string | undefined) => {
    const c = { ...(theme.colors ?? {}) };
    if (v) c[k] = v.toLowerCase();
    else delete c[k];
    set({ colors: c });
  };
  const report = paletteReport(colors);
  const dark = contrast(colors.bg, "#000000") < contrast(colors.bg, "#ffffff");
  const swatches = theme.swatches ?? [];
  const faces = useMemo(() => fontFaces(Object.keys(WEB_FONTS)), []);
  const [picker, setPicker] = useState(false);
  return (
    <div className="ed-panel">
      <style>{faces}</style>
      <div className="ed-left-head"><h2>{t.tabTheme}</h2>
        <span className={"ed-pill " + saveState}>{saveState === "saving" ? t.saving : saveState === "failed" ? t.failed : saveState === "locked" ? t.locked : t.themeSaved}</span></div>
      {locked ? <p className="ed-note warn"><Icon n="lock" size={14} />{t.locked}</p> : null}
      <fieldset disabled={locked} className="ed-fs">
        {/* Spec 026: the design-language theme (restyles every page, content untouched), then the numerals. */}
        <h3>{ui === "ar" ? "الثيم" : "Theme"}</h3>
        <button type="button" className="ed-btn block primary ed-tp-open" onClick={() => setPicker(true)}>
          <Icon n="eye" size={15} />{ui === "ar" ? "شوف صفحتك في الخمس ثيمات" : "See your page in all five themes"}</button>
        {picker ? <ThemePicker onClose={() => setPicker(false)} /> : null}
        <div className="ed-themes" role="radiogroup" aria-label={ui === "ar" ? "الثيم" : "Theme"}>
          {THEME_KEYS.map((k) => {
            const d = THEMES[k];
            const r = rolesOf(d, theme.colors?.primary ?? b.data.clinic.brand?.primary ?? null, null);
            const on = themeKeyOf(theme as { pack?: unknown; style?: unknown }) === k;
            return (
              <button type="button" role="radio" aria-checked={on} key={k} className={on ? "on" : ""} data-theme={k} onClick={() => !locked && applyTheme(k, ui)}>
                <span className="sw" style={{ background: r.bg, color: r.ink, borderColor: r.line }}>
                  <b style={{ color: r.ink }}>Aa أ</b><i style={{ background: r["btn-bg"] }} /><i style={{ background: r.brand }} />
                </span>
                <strong>{d.name[ui] ?? d.name.ar}</strong>
                <small>{d.tagline[ui] ?? d.tagline.ar}</small>
                {THEME_NOTES[k] ? <small className="ed-tp-best-s">{(ui === "ar" ? "مناسب لـ: " : "Best for: ") + THEME_NOTES[k].best[ui]}</small> : null}
              </button>
            );
          })}
        </div>
        <h3>{ui === "ar" ? "لون البراند في الثيم" : "Brand colour in the theme"}</h3>
        <BrandColor value={colors.primary} onChange={(v) => setColor("primary", v)} onReset={theme.colors?.primary ? () => setColor("primary", undefined) : undefined} />
        <h3>{ui === "ar" ? "الأرقام" : "Numerals"}</h3>
        <div className="ed-seg ed-nums">
          {(["latn", "arab"] as const).map((k) => (
            <button type="button" key={k} className={((theme as { numerals?: string }).numerals ?? "latn") === k ? "on" : ""} onClick={() => set({ numerals: k })}>
              {k === "latn" ? (ui === "ar" ? "أرقام 300" : "Western 300") : (ui === "ar" ? "أرقام عربية ٣٠٠" : "Arabic-Indic ٣٠٠")}
            </button>
          ))}
        </div>
        <h3>{t.presets}</h3>
        <div className="ed-presets">
          {Object.entries(PALETTES).map(([k, p]) => (
            <button type="button" key={k} className={theme.colors?.primary === p.primary || ((theme.palette ?? "teal") === k && !theme.colors?.primary) ? "on" : ""} title={valueLabel(k, ui)}
              onClick={() => {
                // Spec 026: a preset is a quick brand colour; the theme fits it into its roles.
                const c = { ...(theme.colors ?? {}), primary: p.primary, accent: p.accent };
                set({ palette: k, colors: c });
              }}>
              <span style={{ background: p.primary }} /><span style={{ background: p.accent }} /><em>{valueLabel(k, ui)}</em>
            </button>
          ))}
        </div>
        <h3>{t.brand}</h3>
        <div className="ed-brand">
          {(["primary", "accent", "bg", "surface", "text", "muted", "soft"] as const).map((k) => (
            <label key={k} className="ed-brand-row">
              <input type="color" value={colors[k] ?? "#64748b"} onChange={(e) => setColor(k, e.target.value)} aria-label={(t as Record<string, unknown>)["colors_" + k] as string} />
              <span>{(t as Record<string, unknown>)["colors_" + k] as string}</span>
              <code dir="ltr">{colors[k] ?? "—"}</code>
              {theme.colors?.[k] ? <button type="button" className="ed-link xs" onClick={() => setColor(k, undefined)}>{t.reset}</button> : null}
            </label>
          ))}
        </div>
        <h3>{t.mode}</h3>
        <div className="ed-seg">
          <button type="button" className={!dark ? "on" : ""} onClick={() => {
            const c = { ...(theme.colors ?? {}) };
            for (const k of Object.keys(DARK)) delete c[k];
            set({ colors: c });
          }}><Icon n="sun" size={15} />{t.light}</button>
          <button type="button" className={dark ? "on" : ""} onClick={() => set({ colors: { ...(theme.colors ?? {}), ...DARK } })}><Icon n="moon" size={15} />{t.dark}</button>
        </div>
        <h3>{t.scale}</h3>
        {(["primary", "accent"] as const).map((k) => {
          const sc = tonalScale(colors[k]);
          return (
            <div key={k} className="ed-scale" aria-label={(t as Record<string, unknown>)["colors_" + k] as string}>
              {["50", "100", "200", "300", "400", "500", "600", "700", "800", "900"].map((s) => <span key={s} title={`${s} ${sc[s]}`} style={{ background: sc[s] }} />)}
            </div>
          );
        })}
        <h3>{t.contrast}</h3>
        {report.every((r) => r.ok) ? <p className="ed-ok"><Icon n="check" size={15} />{t.contrastOk}</p> : (
          <ul className="ed-contrast">
            {report.filter((r) => !r.ok).map((r) => (
              <li key={r.pair}>
                <span className="ed-sample" style={{ color: r.fg, background: r.bg }}>Aa</span>
                <span>{r.pair} · {r.ratio}</span>
                {r.fix ? <button type="button" className="ed-btn sm" onClick={() => {
                  const key = Object.entries(colors).find(([, v]) => v === r.fg)?.[0];
                  if (key && key !== "bg" && key !== "surface") setColor(key, r.fix);
                  else if (r.pair.startsWith("on-")) setColor(r.pair.includes("accent") ? "accent" : "primary", tonalScale(r.bg)["700"]);
                }}><Icon n="wand" size={14} />{t.autoFix}</button> : null}
              </li>
            ))}
          </ul>
        )}
        <LogoColors onPick={(k, v) => setColor(k, v)} />
        <h3>{t.swatches}</h3>
        <div className="ed-swatch-list">
          {swatches.map((sw, i) => (
            <span key={i} className="ed-swatch-edit">
              <input type="color" value={sw.hex} aria-label={sw.name} onChange={(e) => set({ swatches: swatches.map((x, j) => (j === i ? { ...x, hex: e.target.value.toLowerCase() } : x)) })} />
              <code dir="ltr">sw-{sw.name}</code>
              <button type="button" className="ed-iconbtn" aria-label={t.remove} onClick={() => set({ swatches: swatches.filter((_, j) => j !== i) })}><Icon n="close" size={13} /></button>
            </span>
          ))}
          {swatches.length < MAX_SWATCHES ? (
            <button type="button" className="ed-btn sm" onClick={() => set({ swatches: [...swatches, { name: "c" + (swatches.length + 1), hex: tonalScale(colors.primary)["300"] }] })}>
              <Icon n="plus" size={14} />{t.addSwatch}</button>
          ) : null}
        </div>
        <h3>{t.fonts}</h3>
        <FontPick label={t.bodyFont} value={theme.font ?? "sans"} onChange={(v) => set({ font: v })} />
        <FontPick label={t.headingFont} value={(theme as { font_heading?: string }).font_heading ?? theme.font ?? "sans"} onChange={(v) => set({ font_heading: v })} heading />
        <h3>{t.corners}</h3>
        <div className="ed-seg">{Object.keys(CORNERS).map((k) => <button type="button" key={k} className={(theme.corners ?? "soft") === k ? "on" : ""} onClick={() => set({ corners: k })}>{valueLabel(k, ui)}</button>)}</div>
        <h3>{t.buttons}</h3>
        <div className="ed-btnstyles">
          {BUTTON_STYLES.map((k) => (
            <button type="button" key={k} className={((theme as { buttons?: string }).buttons ?? "solid") === k ? "on" : ""} onClick={() => set({ buttons: k })}>
              <span className={"bs-demo " + k} style={{ ["--p" as string]: colors.primary, borderRadius: CORNERS[theme.corners ?? "soft"][2] }}>{ui === "ar" ? "احجز" : "Book"}</span>
              <em>{valueLabel(k, ui)}</em>
            </button>
          ))}
        </div>
        <h3>{t.design}</h3>
        <div className="ed-seg">{STYLES.map((k) => <button type="button" key={k} className={(theme.style ?? "classic") === k ? "on" : ""} onClick={() => set({ style: k })}>{valueLabel(k, ui)}</button>)}</div>
      </fieldset>
    </div>
  );
}

function FontPick({ label, value, onChange, heading }: { label: string; value: string; onChange: (v: string) => void; heading?: boolean }) {
  const ui = useStore((s) => s.ui);
  const fam = (k: string) => (WEB_FONTS[k] ? `"${WEB_FONTS[k].family}", system-ui` : k === "serif" ? "Georgia, serif" : k === "rounded" ? "ui-rounded, system-ui" : "system-ui");
  return (
    <div className="ed-fonts" role="radiogroup" aria-label={label}>
      <span className="ed-f-l">{label}</span>
      {FONT_KEYS.map((k) => (
        <button type="button" key={k} role="radio" aria-checked={value === k} className={value === k ? "on" : ""} onClick={() => onChange(k)}
          style={{ fontFamily: fam(k), fontWeight: heading ? 700 : 400 }}>
          <span>{ui === "ar" ? "أهلًا بيك في العيادة" : "Welcome to the clinic"}</span><em>{WEB_FONTS[k]?.label ?? valueLabel(k, ui)}</em>
        </button>
      ))}
    </div>
  );
}

/** Dominant colours of a picture, sampled on a small canvas (vivid colours first; near-white / near-black / grey left out). */
export async function logoPalette(url: string): Promise<string[]> {
  const img = new Image();
  img.src = url;
  await img.decode();
  const c = document.createElement("canvas");
  const k = Math.min(1, 96 / Math.max(img.naturalWidth, img.naturalHeight));
  c.width = Math.max(1, Math.round(img.naturalWidth * k));
  c.height = Math.max(1, Math.round(img.naturalHeight * k));
  const g = c.getContext("2d", { willReadFrequently: true })!;
  g.drawImage(img, 0, 0, c.width, c.height);
  const d = g.getImageData(0, 0, c.width, c.height).data;
  const buckets = new Map<number, { n: number; r: number; g: number; b: number }>();
  for (let i = 0; i < d.length; i += 4) {
    if (d[i + 3] < 128) continue;
    const r = d[i], gg = d[i + 1], bb = d[i + 2];
    const max = Math.max(r, gg, bb), min = Math.min(r, gg, bb);
    if (max > 240 && min > 225) continue; // white
    if (max < 25) continue; // black
    if (max - min < 24) continue; // grey
    const key = ((r >> 4) << 8) | ((gg >> 4) << 4) | (bb >> 4);
    const x = buckets.get(key) ?? { n: 0, r: 0, g: 0, b: 0 };
    x.n++;
    x.r += r;
    x.g += gg;
    x.b += bb;
    buckets.set(key, x);
  }
  const hex = (x: { n: number; r: number; g: number; b: number }) =>
    "#" + [x.r, x.g, x.b].map((v) => Math.round(v / x.n).toString(16).padStart(2, "0")).join("");
  const out: string[] = [];
  for (const x of [...buckets.values()].sort((a, b) => b.n - a.n)) {
    const h = hex(x);
    // Distinct enough from the colours already kept.
    if (out.every((o) => Math.abs(parseInt(o.slice(1), 16) - parseInt(h.slice(1), 16)) > 0x202020)) out.push(h);
    if (out.length >= 6) break;
  }
  return out;
}

function LogoColors({ onPick }: { onPick: (k: "primary" | "accent", v: string) => void }) {
  const t = useT();
  const [list, setList] = useState<string[] | null>(null);
  const [src, setSrc] = useState<string | null>(null);
  const pull = () => openMedia(async (m) => {
    setSrc(m.url);
    setList(await logoPalette(m.url).catch(() => []));
  });
  return (
    <div className="ed-logo">
      <button type="button" className="ed-btn block" onClick={pull}><Icon n="wand" size={15} />{t.fromLogo}</button>
      {list ? (
        <div className="ed-logo-out">
          {src ? <img src={src} alt="" /> : null}
          <p className="ed-hint small">{t.logoColors}</p>
          {list.map((c) => {
            const ok = contrast(c, "#ffffff") >= 3;
            const fixed = ok ? c : tonalScale(c)["700"];
            return (
              <div key={c} className="ed-logo-row">
                <span className="ed-chip" style={{ background: c }} /><code dir="ltr">{c}</code>
                {!ok ? <span className="ed-hint small" title={t.contrast}>→ <span className="ed-chip sm" style={{ background: fixed }} /></span> : null}
                <button type="button" className="ed-btn sm" onClick={() => onPick("primary", fixed)}>{t.useAsPrimary}</button>
                <button type="button" className="ed-btn sm ghost" onClick={() => onPick("accent", fixed)}>{t.useAsAccent}</button>
              </div>
            );
          })}
        </div>
      ) : <p className="ed-hint small">{t.fromLogoHint}</p>}
    </div>
  );
}
