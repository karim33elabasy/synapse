// Inspector controls (spec 025 T106): one control per field kind of the catalogue (`Field2`) and per style key, all in
// the editor's language, with the default language as placeholder when editing another language.

import { lazy, Suspense, useEffect, useMemo, useRef, useState } from "react";
import { CONSENTS, COLOR_TOKENS, embedHost, embedUrl, ICON_NAMES, parseLink } from "../../src/index.ts";
import type { Field2, I18n, Stock } from "../../src/index.ts";
import { resolveTheme } from "../../src/theme.ts";
import { addConsent, listConsents } from "./api.ts";
import { fill, valueLabel } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { forestOf, getState, openMedia, setState, useStore, useT } from "./state.ts";
import { clamp, normaliseLink } from "./util.ts";

type On<T> = (v: T) => void;

export function Row({ label, children, dot, onReset, hint, err }: { label: string; children: React.ReactNode; dot?: string | null; onReset?: () => void; hint?: string | null; err?: string | null }) {
  const t = useT();
  return (
    <div className={"ed-f" + (err ? " bad" : "")}>
      <div className="ed-f-l">
        <span>{label}</span>
        {dot ? <span className="ed-dot" title={dot} aria-label={dot} /> : null}
        {onReset ? <button type="button" className="ed-link xs" onClick={onReset}>{t.reset}</button> : null}
      </div>
      {children}
      {hint ? <p className="ed-hint small">{hint}</p> : null}
      {err ? <p className="ed-err small" role="alert">{err}</p> : null}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ text
export function I18nInput({ value, onChange, max, multiline, rich, label }: { value: unknown; onChange: On<I18n | undefined>; max: number; multiline?: boolean; rich?: boolean; label?: string }) {
  const lang = useStore((s) => s.lang);
  const b = useStore((s) => s.bundle)!;
  const t = useT();
  const def = b.site.default_lang;
  const map = value && typeof value === "object" ? value as I18n : {};
  const own = typeof map[lang] === "string" ? map[lang] : "";
  const fb = lang !== def ? map[def] ?? "" : "";
  const dir = b.languages.find((l) => l.code === lang)?.dir ?? (lang === "ar" ? "rtl" : "ltr");
  const set = (v: string) => {
    const next = { ...map };
    if (v) next[lang] = v;
    else delete next[lang];
    onChange(Object.keys(next).length ? next : undefined);
  };
  const len = [...own].length;
  const props = {
    value: own, dir, lang, "aria-label": label, placeholder: fb ? fill(t.defaultLangPh, { lang: b.languages.find((l) => l.code === def)?.name ?? def, t: fb.slice(0, 60) }) : "",
    className: "ed-input" + (len > max ? " bad" : ""), onChange: (e: { target: { value: string } }) => set(e.target.value),
  };
  return (
    <div className="ed-i18n">
      {multiline || rich ? <textarea rows={rich ? 5 : 3} {...props} /> : <input type="text" {...props} />}
      <span className={"ed-count" + (len > max ? " over" : "")}>{len}/{max}</span>
      {rich ? <p className="ed-hint small">**عريض** · *مائل* · __خط__ · [نص](@book) · - بند</p> : null}
    </div>
  );
}

export function Toggle({ value, onChange, label }: { value: boolean; onChange: On<boolean>; label: string }) {
  return (
    <label className="ed-toggle">
      <input type="checkbox" role="switch" checked={value} onChange={(e) => onChange(e.target.checked)} />
      <span className="ed-toggle-ui" aria-hidden="true" />
      <span>{label}</span>
    </label>
  );
}

export function Seg<T extends string | number>({ value, values, onChange, label, labels }: { value: T | undefined; values: readonly T[]; onChange: On<T | undefined>; label: string; labels?: (v: T) => React.ReactNode }) {
  const ui = useStore((s) => s.ui);
  if (values.length > 5) {
    return (
      <select className="ed-input" aria-label={label} value={value === undefined ? "" : String(value)}
        onChange={(e) => onChange(e.target.value === "" ? undefined : (typeof values[0] === "number" ? Number(e.target.value) : e.target.value) as T)}>
        <option value="">—</option>
        {values.map((v) => <option key={String(v)} value={String(v)}>{valueLabel(v, ui)}</option>)}
      </select>
    );
  }
  return (
    <div className="ed-seg" role="radiogroup" aria-label={label}>
      {values.map((v) => (
        <button type="button" key={String(v)} role="radio" aria-checked={value === v} className={value === v ? "on" : ""}
          onClick={() => onChange(value === v ? undefined : v)}>{labels ? labels(v) : valueLabel(v, ui)}</button>
      ))}
    </div>
  );
}

export function Slider({ value, min, max, step = 1, onChange, label, unit = "" }: { value: number | undefined; min: number; max: number; step?: number; onChange: On<number | undefined>; label: string; unit?: string }) {
  const v = value ?? min;
  return (
    <div className="ed-slider">
      <input type="range" min={min} max={max} step={step} value={v} aria-label={label} className={value === undefined ? "unset" : ""}
        onChange={(e) => onChange(Number(e.target.value))} />
      <input type="number" className="ed-input xs" min={min} max={max} value={value ?? ""} aria-label={label}
        onChange={(e) => onChange(e.target.value === "" ? undefined : clamp(Math.round(Number(e.target.value)), min, max))} />
      {unit ? <span className="ed-unit">{unit}</span> : null}
    </div>
  );
}

/** A spacing step (index into SPACE) with − / + and the pixel value. */
export function Stepper({ value, onChange, label, steps }: { value: number | undefined; onChange: On<number | undefined>; label: string; steps: readonly number[] }) {
  return (
    <div className={"ed-step" + (value === undefined ? " unset" : "")} role="group" aria-label={label} title={label}>
      <button type="button" aria-label="−" onClick={() => onChange(value === undefined ? 0 : value > 0 ? value - 1 : undefined)}>−</button>
      <span>{value === undefined ? "–" : steps[value]}</span>
      <button type="button" aria-label="+" onClick={() => onChange(Math.min(steps.length - 1, (value ?? -1) + 1))}>+</button>
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ colour
export function useTokens(): { key: string; hex: string; label: string }[] {
  const b = useStore((s) => s.bundle)!;
  const ui = useStore((s) => s.ui);
  return useMemo(() => {
    const th = resolveTheme(b.site.theme, b.data);
    const map: Record<string, string> = { primary: th.palette.primary, accent: th.palette.accent, text: th.colors.text, muted: th.colors.muted ?? "#64748b",
      bg: th.colors.bg, surface: th.colors.surface, soft: th.colors.soft, line: "#e2e8f0", "on-primary": th.onPrimary, success: th.colors.success,
      danger: th.colors.danger, white: "#ffffff", black: "#000000" };
    const names: Record<string, [string, string]> = { primary: ["أساسي", "Primary"], accent: ["ثانوي", "Accent"], text: ["النص", "Text"], muted: ["خفيف", "Muted"],
      bg: ["الخلفية", "Background"], surface: ["الكروت", "Cards"], soft: ["هادي", "Soft"], line: ["خطوط", "Lines"], "on-primary": ["على الأساسي", "On primary"],
      success: ["نجاح", "Success"], danger: ["خطأ", "Danger"], white: ["أبيض", "White"], black: ["أسود", "Black"] };
    return [...COLOR_TOKENS.map((k) => ({ key: k, hex: map[k], label: names[k][ui === "ar" ? 0 : 1] })),
      ...th.swatches.map((s) => ({ key: "sw-" + s.name, hex: s.hex, label: s.name }))];
  }, [b.site.theme, b.data, ui]);
}

export function ColorPick({ value, onChange, label, allowNone = true }: { value: string | undefined; onChange: On<string | undefined>; label: string; allowNone?: boolean }) {
  const tokens = useTokens();
  const t = useT();
  const [open, setOpen] = useState(false);
  const cur = tokens.find((x) => x.key === value);
  const hex = cur?.hex ?? (value && /^#[0-9a-f]{6}$/i.test(value) ? value : undefined);
  return (
    <div className="ed-color">
      <button type="button" className="ed-color-btn" aria-label={label} aria-expanded={open} onClick={() => setOpen(!open)}>
        <span className={"ed-chip" + (hex ? "" : " none")} style={hex ? { background: hex } : undefined} />
        <span>{cur?.label ?? value ?? t.none}</span>
      </button>
      {open ? (
        <div className="ed-color-pop">
          <div className="ed-swatches">
            {allowNone ? <button type="button" className="ed-chip none" title={t.none} aria-label={t.none} onClick={() => { onChange(undefined); setOpen(false); }} /> : null}
            {tokens.map((x) => (
              <button type="button" key={x.key} className={"ed-chip" + (value === x.key ? " on" : "")} title={x.label} aria-label={x.label}
                style={{ background: x.hex }} onClick={() => { onChange(x.key); setOpen(false); }} />
            ))}
          </div>
          <label className="ed-inline"><span>{t.custom}</span>
            <input type="color" value={hex ?? "#0f766e"} onChange={(e) => onChange(e.target.value.toLowerCase())} />
            <input className="ed-input xs" dir="ltr" value={value && value.startsWith("#") ? value : ""} placeholder="#0f766e"
              onChange={(e) => /^#[0-9a-f]{6}$/i.test(e.target.value) && onChange(e.target.value.toLowerCase())} />
          </label>
        </div>
      ) : null}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ pictures
export function ImagePick({ value, onChange, focal, onFocal, onStock }: { value: string | undefined; onChange: On<string | undefined>; focal?: { x?: number; y?: number }; onFocal?: (x: number, y: number) => void; onStock?: (s: Stock) => void }) {
  const t = useT();
  const box = useRef<HTMLDivElement>(null);
  return (
    <div className="ed-imgpick">
      {value ? (
        <div className="ed-imgpick-view" ref={box} title={onFocal ? t.focalHint : undefined}
          onClick={(e) => {
            if (!onFocal) return;
            const r = box.current!.getBoundingClientRect();
            onFocal(Math.round(clamp((e.clientX - r.left) / r.width, 0, 1) * 100), Math.round(clamp((e.clientY - r.top) / r.height, 0, 1) * 100));
          }}>
          <img src={value} alt="" />
          {onFocal ? <span className="ed-focal" style={{ left: `${focal?.x ?? 50}%`, top: `${focal?.y ?? 50}%` }} /> : null}
        </div>
      ) : <div className="ed-imgpick-empty"><Icon n="image" size={28} /></div>}
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm primary" onClick={() => openMedia((m) => onChange(m.url), onStock ?? null)}><Icon n="upload" size={15} />{value ? t.replace : t.chooseImage}</button>
        {value ? <button type="button" className="ed-btn sm ghost" onClick={() => onChange(undefined)}>{t.remove}</button> : null}
      </div>
      {value && onFocal ? <p className="ed-hint small">{t.focalHint}</p> : null}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ links
const ACTIONS = ["@book", "@call", "@whatsapp", "@map"] as const;
export function LinkPick({ value, onChange }: { value: string | undefined; onChange: On<string | undefined> }) {
  const t = useT();
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const l = value ? parseLink(value) : null;
  const kind = !value ? "action" : l?.kind === "action" ? "action" : l?.kind === "page" ? "page" : l?.kind === "anchor" ? "anchor" :
    value.startsWith("tel:") ? "tel" : value.startsWith("mailto:") ? "mail" : "url";
  const [k, setK] = useState(kind);
  useEffect(() => setK(kind), [kind]);
  const anchors = forestOf().sections.map((s) => s.props?.anchor).filter((a): a is string => typeof a === "string");
  const kinds: [string, string][] = [["action", t.linkAction], ["page", t.linkPage], ["anchor", t.linkAnchor], ["url", t.linkUrl], ["tel", t.linkTel], ["mail", t.linkMail]];
  return (
    <div className="ed-link-pick">
      <select className="ed-input" aria-label={t.link} value={k} onChange={(e) => { setK(e.target.value); if (e.target.value === "action") onChange("@book"); }}>
        {kinds.map(([v, n]) => <option key={v} value={v}>{n}</option>)}
      </select>
      {k === "action" ? (
        <div className="ed-seg">
          {ACTIONS.map((a) => <button type="button" key={a} className={value === a ? "on" : ""} onClick={() => onChange(a)}>{(t as Record<string, unknown>)["act_" + a.slice(1)] as string}</button>)}
        </div>
      ) : k === "page" ? (
        <select className="ed-input" value={l?.kind === "page" ? "/" + l.slug : ""} onChange={(e) => onChange(e.target.value || undefined)}>
          <option value="">—</option>
          {b.pages.map((p) => <option key={p.id} value={"/" + p.slug}>{p.slug === "" ? t.home : p.title[lang] ?? p.slug}</option>)}
        </select>
      ) : k === "anchor" ? (
        <select className="ed-input" value={l?.kind === "anchor" ? "#" + l.anchor : ""} onChange={(e) => onChange(e.target.value || undefined)}>
          <option value="">—</option>
          {anchors.map((a) => <option key={a} value={"#" + a}>#{a}</option>)}
        </select>
      ) : (
        <FreeLink value={value} kind={k} onChange={onChange} />
      )}
    </div>
  );
}

/**
 * Spec 030: a typed link never enters the page half-written (a bad link used to stop the whole page from saving).
 * The text lives here while it is typed; it is stored once it reads as a link — `www.x.com` gets https, a phone number
 * becomes tel:, an e-mail mailto: — and a line under the field says what is missing otherwise.
 */
function FreeLink({ value, kind, onChange }: { value: string | undefined; kind: string; onChange: On<string | undefined> }) {
  const ui = useStore((s) => s.ui);
  const [text, setText] = useState(value ?? "");
  useEffect(() => { if ((value ?? "") !== normaliseLink(text)) setText(value ?? ""); }, [value]);
  const norm = normaliseLink(text);
  const bad = text.trim() !== "" && !parseLink(norm);
  return (
    <>
      <input className={"ed-input" + (bad ? " bad" : "")} dir="ltr" value={text} placeholder={kind === "tel" ? "0100 123 4567" : kind === "mail" ? "name@example.com" : "https://…"}
        onChange={(e) => {
          setText(e.target.value);
          const n = normaliseLink(e.target.value);
          if (!e.target.value.trim()) onChange(undefined);
          else if (parseLink(n)) onChange(n);
        }}
        onBlur={() => { if (!bad && norm !== text) setText(norm); }} />
      {bad ? <p className="ed-err small">{ui === "ar" ? "الرابط لسه مش كامل — اكتب عنوان زي example.com أو رقم تليفون أو إيميل. مش هيتحفظ غير لما يبقى صح." : "Not a link yet — type an address like example.com, a phone number or an e-mail. It is kept once it is valid."}</p> : null}
    </>
  );
}

/** Spec 030: the embed address — a share link or the whole <iframe> snippet is turned into the address to frame. */
function EmbedInput({ value, onChange }: { value: string | undefined; onChange: On<string | undefined> }) {
  const ui = useStore((s) => s.ui);
  const [text, setText] = useState(value ?? "");
  useEffect(() => { if (value !== undefined && embedUrl(text) !== value) setText(value); }, [value]);
  const out = text.trim() ? embedUrl(text) : null;
  const bad = text.trim() !== "" && !out;
  return (
    <>
      <textarea className={"ed-input" + (bad ? " bad" : "")} dir="ltr" rows={3} value={text} placeholder="https://… / <iframe src=…>"
        onChange={(e) => {
          setText(e.target.value);
          const u = e.target.value.trim() ? embedUrl(e.target.value) : null;
          if (!e.target.value.trim()) onChange(undefined);
          else if (u) onChange(u);
        }} />
      {bad ? <p className="ed-err small">{ui === "ar" ? "الصق رابط https أو كود التضمين (iframe) من الموقع التاني." : "Paste an https link or the embed (iframe) code of the other site."}</p>
        : out ? <p className="ed-hint small" dir="ltr">{embedHost(out)}</p>
        : <p className="ed-hint small">{ui === "ar" ? "ينفع: Google Forms، Calendly، إنستجرام، تيك توك، فيسبوك، يوتيوب، Spotify، Google Drive… الصق الرابط وبس. بيشتغل على الموقع بعد النشر (وفي معاينة التطبيق)؛ هنا بيبان ككارت." : "Works with Google Forms, Calendly, Instagram, TikTok, Facebook, YouTube, Spotify, Google Drive… just paste the link. It runs on the site once published (and in the app preview); here it shows as a card."}</p>}
    </>
  );
}

// ------------------------------------------------------------------------------------------------ icons
export function IconPick({ value, onChange }: { value: string | undefined; onChange: On<string | undefined> }) {
  const t = useT();
  const [open, setOpen] = useState(false);
  return (
    <div className="ed-iconpick">
      <button type="button" className="ed-btn sm" onClick={() => setOpen(!open)} aria-expanded={open}>{value ?? t.pickIcon}</button>
      {value ? <button type="button" className="ed-link xs" onClick={() => onChange(undefined)}>{t.remove}</button> : null}
      {open ? (
        <div className="ed-iconpick-grid">
          {ICON_NAMES.map((n) => <button type="button" key={n} className={value === n ? "on" : ""} title={n} onClick={() => { onChange(n); setOpen(false); }}>{n}</button>)}
        </div>
      ) : null}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ clinic data
export function ItemsPick({ value, onChange, source }: { value: unknown; onChange: On<unknown>; source: "services" | "doctors" | "branches" }) {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const t = useT();
  const rows = (b.data[source] ?? []) as { id: string; name: I18n }[];
  const all = value === "all" || value === undefined;
  const chosen = Array.isArray(value) ? value.map(String) : [];
  const name = (n: I18n) => n[lang] || n[b.site.default_lang] || Object.values(n)[0] || "";
  return (
    <div>
      <div className="ed-seg">
        <button type="button" className={all ? "on" : ""} onClick={() => onChange("all")}>{t.allItems} ({rows.length})</button>
        <button type="button" className={!all ? "on" : ""} onClick={() => onChange(rows.slice(0, 3).map((r) => String(r.id)))}>{t.chooseItems}</button>
      </div>
      {!all ? (
        <ul className="ed-checks">
          {rows.slice(0, 60).map((r) => (
            <li key={r.id}><label><input type="checkbox" checked={chosen.includes(String(r.id))}
              onChange={(e) => onChange(e.target.checked ? [...chosen, String(r.id)] : chosen.filter((x) => x !== String(r.id)))} />{name(r.name)}</label></li>
          ))}
        </ul>
      ) : null}
    </div>
  );
}

export function RefPick({ value, onChange, of }: { value: string | undefined; onChange: On<string | undefined>; of: "doctors" | "services" | "branches" }) {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const rows = (b.data[of] ?? []) as { id: string; name: I18n }[];
  return (
    <select className="ed-input" value={value ?? ""} onChange={(e) => onChange(e.target.value || undefined)}>
      <option value="">—</option>
      {rows.map((r) => <option key={r.id} value={r.id}>{r.name[lang] ?? r.name[b.site.default_lang] ?? r.id}</option>)}
    </select>
  );
}

// ------------------------------------------------------------------------------------------------ consents
let consentLoad: Promise<void> | null = null;
function loadConsents(): void {
  if (getState().consents || consentLoad) return;
  consentLoad = listConsents().then((r) => setState({ consents: r.consents })).catch(() => setState({ consents: [] })).finally(() => { consentLoad = null; });
}
export function ConsentRef({ value, onChange }: { value: string | undefined; onChange: On<string | undefined> }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const consents = useStore((s) => s.consents);
  const [who, setWho] = useState("");
  const [what, setWhat] = useState("");
  const [adding, setAdding] = useState(false);
  useEffect(loadConsents, []);
  const rows = (consents ?? []).filter((c) => c.kind === "before_after" && !c.withdrawn_at);
  const save = async () => {
    if (!who.trim() || /[0-9@٠-٩]/.test(who) || !what.trim()) return;
    const row = await addConsent({ kind: "before_after", subject_label: who.trim(), what: what.trim().slice(0, 200), how: "paper" }).catch(() => null);
    if (!row) return;
    setState((s) => ({ consents: [row, ...(s.consents ?? [])] }));
    onChange(row.id);
    setAdding(false);
  };
  return (
    <div>
      <select className={"ed-input" + (!value ? " bad" : "")} value={value ?? ""} onChange={(e) => onChange(e.target.value || undefined)}>
        <option value="">{ui === "ar" ? "اختار موافقة مسجلة…" : "Choose a recorded consent…"}</option>
        {rows.map((c) => <option key={c.id} value={c.id}>{c.subject_label} · {(c.scope.what ?? "").slice(0, 40)}</option>)}
      </select>
      {adding ? (
        <div className="ed-box">
          <input className="ed-input" placeholder={ui === "ar" ? "الاسم الأول أو الحروف" : "First name or initials"} value={who} maxLength={40} onChange={(e) => setWho(e.target.value)} />
          <input className="ed-input" placeholder={ui === "ar" ? "وافق على إيه" : "What they agreed to"} value={what} maxLength={200} onChange={(e) => setWhat(e.target.value)} />
          <div className="ed-row"><button type="button" className="ed-btn sm primary" onClick={save}>{t.save}</button>
            <button type="button" className="ed-btn sm ghost" onClick={() => setAdding(false)}>{t.cancel}</button></div>
        </div>
      ) : <button type="button" className="ed-link xs" onClick={() => setAdding(true)}>+ {ui === "ar" ? "سجّل موافقة" : "Record a consent"}</button>}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ the generic field
const CodeField = lazy(() => import("./CodeEditor.tsx"));

export function FieldControl({ k, f, value, onChange, type }: { k: string; f: Field2; value: unknown; onChange: On<unknown>; type?: string }) {
  const ui = useStore((s) => s.ui);
  const t = useT();
  const label = f.label?.[ui] ?? k;
  switch (f.k) {
    case "text": return <I18nInput label={label} value={value} onChange={onChange} max={f.max} multiline={f.multiline} />;
    case "rich": return <I18nInput label={label} value={value} onChange={onChange} max={f.max} rich />;
    case "bool": return <Toggle label={label} value={value === true} onChange={onChange} />;
    case "enum": return <Seg label={label} value={value as string | undefined} values={f.values} onChange={onChange} />;
    case "int": return <Slider label={label} value={typeof value === "number" ? value : undefined} min={f.min} max={Math.min(f.max, f.max > 100000 ? 100000 : f.max)} onChange={onChange} />;
    case "image": return <ImagePick value={value as string | undefined} onChange={onChange} />;
    case "link": return <LinkPick value={value as string | undefined} onChange={onChange} />;
    case "color": return <ColorPick label={label} value={value as string | undefined} onChange={onChange} />;
    case "icon": return <IconPick value={value as string | undefined} onChange={onChange} />;
    case "ref": return <RefPick of={f.of} value={value as string | undefined} onChange={onChange} />;
    case "items": return <ItemsPick value={value} onChange={onChange} source={type === "services" ? "services" : "doctors"} />;
    case "embed": return <EmbedInput value={value as string | undefined} onChange={onChange} />;
    case "datetime": return <input className="ed-input" type="datetime-local" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)} />;
    case "date": return <input className="ed-input" type="date" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)} />;
    case "vid": return (
      <input className="ed-input" dir="ltr" placeholder={t.videoUrl} value={typeof value === "string" ? value : ""}
        onChange={(e) => {
          const v = e.target.value.trim();
          const m = /(?:youtu\.be\/|v=|embed\/|shorts\/)([A-Za-z0-9_-]{11})/.exec(v) ?? /vimeo\.com\/(\d{6,12})/.exec(v);
          onChange(m ? m[1] : v || undefined);
        }} />
    );
    case "anchor": case "code": return (
      <input className="ed-input" dir="ltr" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value.toLowerCase().replace(/[^a-z0-9-]/g, "") || undefined)} />
    );
    case "plain": return <Suspense fallback={<p className="ed-hint">{t.codeLoading}</p>}><CodeField lang={k} value={typeof value === "string" ? value : ""} onChange={onChange} /></Suspense>;
    case "person": return <input className="ed-input" maxLength={f.max + 4} value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)} />;
    case "consent": return (
      <select className="ed-input" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)}>
        {Object.entries(CONSENTS).map(([key, v]) => <option key={key} value={key}>{((v as Record<string, string>)[ui] ?? (v as Record<string, string>).ar ?? key).slice(0, 60)}…</option>)}
      </select>
    );
    case "consent_ref": return <ConsentRef value={value as string | undefined} onChange={onChange} />;
    case "list": return <ListField f={f} value={value} onChange={onChange} />;
    default: return null;
  }
}

function ListField({ f, value, onChange }: { f: Extract<Field2, { k: "list" }>; value: unknown; onChange: On<unknown> }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const lang = useStore((s) => s.lang);
  const rows = Array.isArray(value) ? value as Record<string, unknown>[] : [];
  const [open, setOpen] = useState<number | null>(rows.length ? 0 : null);
  const set = (next: Record<string, unknown>[]) => onChange(next);
  const title = (r: Record<string, unknown>, i: number) => {
    for (const v of Object.values(r)) if (v && typeof v === "object" && !Array.isArray(v)) {
      const s = (v as I18n)[lang] ?? Object.values(v as I18n)[0];
      if (s) return String(s).slice(0, 40);
    }
    return `#${i + 1}`;
  };
  return (
    <div className="ed-list">
      {rows.map((r, i) => (
        <div key={i} className={"ed-list-item" + (open === i ? " open" : "")}>
          <div className="ed-list-head">
            <button type="button" className="ed-list-title" onClick={() => setOpen(open === i ? null : i)} aria-expanded={open === i}>
              <Icon n="chevron" size={12} className={open === i ? "rot" : ""} />{title(r, i)}</button>
            <button type="button" className="ed-iconbtn" aria-label={t.up} disabled={i === 0} onClick={() => { const n = [...rows]; [n[i - 1], n[i]] = [n[i], n[i - 1]]; set(n); setOpen(i - 1); }}><Icon n="up" size={13} /></button>
            <button type="button" className="ed-iconbtn" aria-label={t.down} disabled={i === rows.length - 1} onClick={() => { const n = [...rows]; [n[i + 1], n[i]] = [n[i], n[i + 1]]; set(n); setOpen(i + 1); }}><Icon n="down" size={13} /></button>
            <button type="button" className="ed-iconbtn" aria-label={t.removeItem} onClick={() => set(rows.filter((_, j) => j !== i))}><Icon n="close" size={13} /></button>
          </div>
          {open === i ? (
            <div className="ed-list-body">
              {Object.entries(f.of).map(([sk, sf]) => (
                <Row key={sk} label={(sf as Field2).label?.[ui] ?? sk}>
                  <FieldControl k={sk} f={sf as Field2} value={r[sk]} onChange={(v) => set(rows.map((x, j) => {
                    if (j !== i) return x;
                    const n = { ...x };
                    if (v === undefined || v === "") delete n[sk];
                    else n[sk] = v;
                    return n;
                  }))} />
                </Row>
              ))}
            </div>
          ) : null}
        </div>
      ))}
      {rows.length < f.max ? <button type="button" className="ed-btn sm" onClick={() => { set([...rows, {}]); setOpen(rows.length); }}><Icon n="plus" size={14} />{t.addItem}</button> : null}
    </div>
  );
}
