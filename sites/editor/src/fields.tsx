// Custom Puck fields for our schema: text by language (with the default language as placeholder), clinic data
// pickers, date, image picker and the per-screen layout settings. Every field shows its validation errors.

import { createUsePuck } from "@measured/puck";
import { useRef, useState } from "react";
import { CONSENTS } from "../../src/index.ts";
import type { I18n } from "../../src/index.ts";
import { ApiError, uploadImage } from "./api.ts";
import { ENUM_LABELS, STRINGS } from "./i18n.ts";
import { prepareImage } from "./media.ts";
import { addMedia, useStore } from "./store.ts";

const usePuckSel = createUsePuck();

/** Errors of one field of the selected section (`name` is Puck's path: `title`, `items[0].question`). */
function useFieldErrors(name: string): string[] {
  const index = usePuckSel((s) => s.appState.ui.itemSelector?.index ?? -1);
  const errors = useStore((s) => s.errors);
  const ui = useStore((s) => s.ui);
  const base = `sections[${index}].content.${name}`;
  return errors.filter((e) => e.path === base || e.path.startsWith(base + ".") || e.path.startsWith(base + "["))
    .map((e) => STRINGS[ui].errCodes[e.code] ?? e.code);
}

function Errors({ list }: { list: string[] }) {
  if (!list.length) return null;
  return <div className="ed-err" role="alert">{[...new Set(list)].join(" · ")}</div>;
}

interface FieldProps<T> {
  name: string;
  id: string;
  value: T;
  onChange: (v: T) => void;
  readOnly?: boolean;
}

export function I18nInput({ name, id, value, onChange, readOnly, max, multiline }: FieldProps<I18n | undefined> & { max: number; multiline?: boolean }) {
  const lang = useStore((s) => s.lang);
  const b = useStore((s) => s.bundle);
  const ui = useStore((s) => s.ui);
  const def = b?.site.default_lang ?? "ar";
  const dir = b?.languages.find((l) => l.code === lang)?.dir ?? (lang === "ar" ? "rtl" : "ltr");
  const errs = useFieldErrors(name);
  const map = value && typeof value === "object" ? value : {};
  const own = typeof map[lang] === "string" ? map[lang] : "";
  const fb = lang !== def && typeof map[def] === "string" ? map[def] : "";
  const set = (t: string) => onChange({ ...map, [lang]: t });
  const len = [...own].length;
  const props = {
    id, value: own, dir, lang, readOnly, placeholder: fb, "aria-invalid": errs.length > 0 || undefined,
    className: "ed-input" + (errs.length ? " is-bad" : ""),
    onChange: (e: { target: { value: string } }) => set(e.target.value),
  };
  return (
    <div className="ed-field">
      {multiline ? <textarea rows={4} {...props} /> : <input type="text" {...props} />}
      <div className="ed-meta">
        <span className={len > max ? "ed-over" : ""}>{len} / {max}</span>
        {fb && !own ? <span>{STRINGS[ui].fallback} {b?.languages.find((l) => l.code === def)?.name ?? def}</span> : null}
      </div>
      <Errors list={errs} />
    </div>
  );
}

export function ItemsPicker({ name, value, onChange, source }: FieldProps<unknown> & { source: "services" | "doctors" }) {
  const b = useStore((s) => s.bundle);
  const ui = useStore((s) => s.ui);
  const lang = useStore((s) => s.lang);
  const errs = useFieldErrors(name);
  const t = STRINGS[ui];
  const rows = (b?.data[source] ?? []) as { id: string; name: I18n }[];
  const all = value === "all" || value === undefined;
  const chosen = Array.isArray(value) ? (value as string[]) : [];
  const label = (n: I18n) => n[lang] || n[b?.site.default_lang ?? "ar"] || Object.values(n)[0] || "";
  return (
    <div className="ed-field">
      <div className="ed-seg">
        <button type="button" className={all ? "on" : ""} onClick={() => onChange("all")}>{t.all}</button>
        <button type="button" className={!all ? "on" : ""} onClick={() => onChange(rows.slice(0, 3).map((r) => String(r.id)))}>{t.choose}</button>
      </div>
      {!all && (
        <ul className="ed-checks">
          {rows.slice(0, 60).map((r) => (
            <li key={r.id}>
              <label>
                <input type="checkbox" checked={chosen.includes(String(r.id))}
                  onChange={(e) => onChange(e.target.checked ? [...chosen, String(r.id)] : chosen.filter((x) => x !== String(r.id)))} />
                {label(r.name)}
              </label>
            </li>
          ))}
        </ul>
      )}
      <Errors list={errs} />
    </div>
  );
}

export function DateInput({ name, id, value, onChange }: FieldProps<string | undefined>) {
  const errs = useFieldErrors(name);
  return (
    <div className="ed-field">
      <input id={id} type="date" className="ed-input" value={value ?? ""} onChange={(e) => onChange(e.target.value || undefined)} />
      <Errors list={errs} />
    </div>
  );
}

export function ConsentSelect({ name, id, value, onChange }: FieldProps<string | undefined>) {
  const ui = useStore((s) => s.ui);
  const errs = useFieldErrors(name);
  return (
    <div className="ed-field">
      <select id={id} className="ed-input" value={value ?? ""} onChange={(e) => onChange(e.target.value)}>
        {Object.entries(CONSENTS).map(([k, v]) => <option key={k} value={k}>{(v[ui] ?? v.ar ?? k).slice(0, 60)}…</option>)}
      </select>
      <Errors list={errs} />
    </div>
  );
}

export function EnumSelect({ name, id, value, onChange, values }: FieldProps<string | undefined> & { values: readonly string[] }) {
  const ui = useStore((s) => s.ui);
  const errs = useFieldErrors(name);
  return (
    <div className="ed-field">
      <select id={id} className="ed-input" value={value ?? values[0]} onChange={(e) => onChange(e.target.value)}>
        {values.map((v) => <option key={v} value={v}>{ENUM_LABELS[v]?.[ui] ?? v}</option>)}
      </select>
      <Errors list={errs} />
    </div>
  );
}

export function BoolToggle({ name, id, value, onChange }: FieldProps<boolean | undefined>) {
  const ui = useStore((s) => s.ui);
  const errs = useFieldErrors(name);
  const t = STRINGS[ui];
  return (
    <div className="ed-field">
      <div className="ed-seg" id={id}>
        <button type="button" className={value === true ? "on" : ""} onClick={() => onChange(true)}>{t.yes}</button>
        <button type="button" className={value !== true ? "on" : ""} onClick={() => onChange(false)}>{t.no}</button>
      </div>
      <Errors list={errs} />
    </div>
  );
}

export function ImagePicker({ name, value, onChange }: FieldProps<string | undefined>) {
  const ui = useStore((s) => s.ui);
  const media = useStore((s) => s.bundle?.media ?? []);
  const errs = useFieldErrors(name);
  const t = STRINGS[ui];
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const input = useRef<HTMLInputElement>(null);
  const pick = async (f: File | undefined) => {
    if (!f) return;
    setBusy(true);
    setMsg(null);
    try {
      const blob = await prepareImage(f);
      const m = await uploadImage(blob);
      addMedia(m);
      onChange(m.url);
      setOpen(false);
    } catch (e) {
      setMsg(e instanceof ApiError ? `${t.failed} (${e.code})` : t.imageHint);
    } finally {
      setBusy(false);
      if (input.current) input.current.value = "";
    }
  };
  return (
    <div className="ed-field">
      {value ? <img className="ed-thumb" src={value} alt="" /> : null}
      <div className="ed-row">
        <button type="button" className="ed-btn" onClick={() => setOpen(!open)}>{t.chooseImage}</button>
        {value ? <button type="button" className="ed-btn ghost" onClick={() => onChange(undefined)}>{t.remove}</button> : null}
      </div>
      {open && (
        <div className="ed-media">
          <label className="ed-btn primary">
            {busy ? t.uploading : t.upload}
            <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" hidden disabled={busy}
              onChange={(e) => pick(e.target.files?.[0])} />
          </label>
          <p className="ed-hint">{msg ?? t.imageHint}</p>
          <div className="ed-grid">
            {media.map((m) => (
              <button type="button" key={m.file} className={value === m.url ? "on" : ""} onClick={() => { onChange(m.url); setOpen(false); }}>
                <img src={m.url} alt="" loading="lazy" />
              </button>
            ))}
          </div>
        </div>
      )}
      <Errors list={errs} />
    </div>
  );
}

type Bp = "desktop" | "tablet" | "mobile";
type Layout = Partial<Record<Bp, Record<string, unknown>>>;

export function LayoutSettings({ id, value, onChange }: FieldProps<Layout | undefined>) {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const index = usePuckSel((s) => s.appState.ui.itemSelector?.index ?? -1);
  const errors = useStore((s) => s.errors).filter((e) => e.path.startsWith(`sections[${index}].settings`));
  const viewport = usePuckSel((s) => s.appState.ui.viewports.current.width);
  const [bp, setBp] = useState<Bp>(viewport < 640 ? "mobile" : viewport < 1024 ? "tablet" : "desktop");
  const v = value ?? {};
  const cur = v[bp] ?? {};
  const set = (k: string, x: unknown) => {
    const next = { ...cur, [k]: x };
    if (x === undefined || x === "" || x === false) delete next[k];
    onChange({ ...v, [bp]: next });
  };
  const sel = (k: string, opts: [string, string][], num = false) => (
    <label className="ed-inline">
      <span>{(t as unknown as Record<string, string>)[k === "text" ? "textSize" : k]}</span>
      <select className="ed-input" value={cur[k] === undefined ? "" : String(cur[k])}
        onChange={(e) => set(k, e.target.value === "" ? undefined : num ? Number(e.target.value) : e.target.value)}>
        <option value="">{t.byDefault}</option>
        {opts.map(([val, lab]) => <option key={val} value={val}>{lab}</option>)}
      </select>
    </label>
  );
  const sizes: [string, string][] = [["s", t.small], ["m", t.medium], ["l", t.large]];
  return (
    <div className="ed-field" id={id}>
      <div className="ed-seg">
        {(["desktop", "tablet", "mobile"] as Bp[]).map((b) => (
          <button type="button" key={b} className={bp === b ? "on" : ""} onClick={() => setBp(b)}>
            {b === "desktop" ? t.desktop : b === "tablet" ? t.tablet : t.phone}{v[b]?.hidden ? " ⦸" : ""}
          </button>
        ))}
      </div>
      <label className="ed-inline">
        <input type="checkbox" checked={cur.hidden === true} onChange={(e) => set("hidden", e.target.checked)} />
        <span>{t.hidden}</span>
      </label>
      {sel("space", sizes)}
      {sel("text", sizes)}
      {sel("cols", [["1", "1"], ["2", "2"], ["3", "3"], ["4", "4"]], true)}
      {sel("align", [["start", t.start], ["center", t.center]])}
      <Errors list={errors.map((e) => STRINGS[ui].errCodes[e.code] ?? e.code)} />
    </div>
  );
}
