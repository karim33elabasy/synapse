// The compatibility editor of a builder v2 section (spec 025 Phase A): every element and widget of the section with
// fields generated from the catalogue (sites/src/catalog.ts NODES[type].props), plus the custom code boxes with a live
// preview on the site's sandboxed code origin. Structure, styles and the visual builder UI come in Phase B; this keeps
// every page editable meanwhile (texts, links, pictures, lists, switches).

import { useState } from "react";
import { ICON_NAMES, NODES } from "../../src/index.ts";
import type { Field2, I18n, Node } from "../../src/index.ts";
import { api, ApiError } from "./api.ts";
import { STRINGS } from "./i18n.ts";
import { ImagePicker } from "./fields.tsx";
import { useStore } from "./store.ts";

type Set = (v: unknown) => void;

function I18nBox({ value, onChange, max, multi }: { value: unknown; onChange: Set; max: number; multi: boolean }) {
  const lang = useStore((s) => s.lang);
  const b = useStore((s) => s.bundle);
  const map = value && typeof value === "object" ? value as I18n : {};
  const dir = b?.languages.find((l) => l.code === lang)?.dir ?? (lang === "ar" ? "rtl" : "ltr");
  const props = {
    className: "ed-input", dir, lang, value: map[lang] ?? "", maxLength: max,
    placeholder: map[b?.site.default_lang ?? "ar"] ?? "",
    onChange: (e: { target: { value: string } }) => onChange({ ...map, [lang]: e.target.value }),
  };
  return multi ? <textarea rows={3} {...props} /> : <input type="text" {...props} />;
}

function FieldBox({ k, f, value, onChange }: { k: string; f: Field2; value: unknown; onChange: Set }) {
  const ui = useStore((s) => s.ui);
  const label = f.label?.[ui] ?? k;
  let input: JSX.Element | null = null;
  switch (f.k) {
    case "text": input = <I18nBox value={value} onChange={onChange} max={f.max} multi={!!f.multiline} />; break;
    case "rich": input = <I18nBox value={value} onChange={onChange} max={f.max} multi />; break;
    case "bool": input = <input type="checkbox" checked={value === true} onChange={(e) => onChange(e.target.checked)} />; break;
    case "enum": input = (
      <select className="ed-input" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)}>
        <option value="">—</option>{f.values.map((v) => <option key={v} value={v}>{v}</option>)}</select>); break;
    case "int": input = <input className="ed-input" type="number" min={f.min} max={f.max} value={typeof value === "number" ? value : ""}
      onChange={(e) => onChange(e.target.value === "" ? undefined : Math.round(Number(e.target.value)))} />; break;
    case "icon": input = (
      <select className="ed-input" value={typeof value === "string" ? value : ""} onChange={(e) => onChange(e.target.value || undefined)}>
        <option value="">—</option>{ICON_NAMES.map((v) => <option key={v} value={v}>{v}</option>)}</select>); break;
    case "link": case "color": case "anchor": case "datetime": case "date": case "code": case "vid": case "ref":
      input = <input className="ed-input" dir="ltr" type="text" value={typeof value === "string" ? value : ""}
        placeholder={f.k === "link" ? "@book · #anchor · /page · https://…" : f.k === "datetime" ? "2027-01-31T20:00" : ""}
        onChange={(e) => onChange(e.target.value || undefined)} />; break;
    case "image": input = <ImagePicker name={k} id={k} value={value as string | undefined} onChange={(v) => onChange(v || undefined)} />; break;
    case "items": input = (
      <select className="ed-input" value="all" onChange={() => onChange("all")}><option value="all">all</option></select>); break;
    case "plain": input = <textarea className="ed-input ed-code" dir="ltr" rows={k === "html" ? 8 : 5} spellCheck={false} value={typeof value === "string" ? value : ""}
      onChange={(e) => onChange(e.target.value)} />; break;
    case "list": {
      const rows = Array.isArray(value) ? value as Record<string, unknown>[] : [];
      input = (
        <div className="ed-list">
          {rows.map((row, i) => (
            <fieldset key={i} className="ed-list-row">
              {Object.entries(f.of).map(([sk, sf]) => (
                <FieldBox key={sk} k={sk} f={sf as Field2} value={row[sk]} onChange={(v) => {
                  const next = rows.map((r, j) => (j === i ? { ...r, [sk]: v } : r));
                  onChange(next);
                }} />
              ))}
              <button type="button" className="ed-btn ghost" onClick={() => onChange(rows.filter((_, j) => j !== i))}>×</button>
            </fieldset>
          ))}
          {rows.length < f.max ? <button type="button" className="ed-btn" onClick={() => onChange([...rows, {}])}>+</button> : null}
        </div>);
      break;
    }
    default: input = null;
  }
  if (!input) return null;
  return <label className="ed-field ed-v2-field"><span>{label}</span>{input}</label>;
}

/** Custom code: three boxes and a live preview in a sandboxed frame on the site's code origin (1 hour). */
function CodePreview({ props }: { props: Record<string, unknown> }) {
  const ui = useStore((s) => s.ui);
  const [url, setUrl] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const t = STRINGS[ui];
  const run = async () => {
    setErr(null);
    try {
      const r = await api<{ url: string }>("POST", "/_admin/code-preview", { html: props.html ?? "", css: props.css ?? "", js: props.js ?? "" });
      setUrl(r.url);
    } catch (e) {
      setErr(e instanceof ApiError ? `${t.failed} (${e.code})` : t.failed);
    }
  };
  return (
    <div className="ed-field">
      <button type="button" className="ed-btn" onClick={run}>{ui === "ar" ? "معاينة الكود" : "Preview the code"}</button>
      {err ? <div className="ed-err" role="alert">{err}</div> : null}
      {url ? <iframe className="ed-code-frame" title="code" src={url} sandbox="allow-scripts allow-forms allow-popups" referrerPolicy="no-referrer" /> : null}
    </div>
  );
}

function items(n: Node, out: { node: Node; path: number[] }[] = [], path: number[] = []): { node: Node; path: number[] }[] {
  const d = NODES[n.type];
  if (d && (d.kind === "element" || d.kind === "widget")) out.push({ node: n, path });
  (n.children ?? []).forEach((c, i) => items(c, out, [...path, i]));
  return out;
}

function setAt(n: Node, path: number[], props: Record<string, unknown>): Node {
  if (!path.length) return { ...n, props };
  const kids = [...(n.children ?? [])];
  kids[path[0]] = setAt(kids[path[0]], path.slice(1), props);
  return { ...n, children: kids };
}

/** The section's own settings and every element / widget in it. */
export function NodeEditor({ value, onChange }: { value: Node | undefined; onChange: (n: Node) => void }) {
  const ui = useStore((s) => s.ui);
  if (!value) return null;
  const sec = NODES.section;
  const sp = value.props ?? {};
  return (
    <div className="ed-v2">
      <details className="ed-v2-node" open>
        <summary>{sec.label[ui]}</summary>
        {Object.entries(sec.props).map(([k, f]) => (
          <FieldBox key={k} k={k} f={f} value={sp[k]} onChange={(v) => {
            const next = { ...sp, [k]: v };
            if (v === undefined) delete next[k];
            onChange({ ...value, props: next });
          }} />
        ))}
      </details>
      {items(value).map(({ node, path }) => {
        const d = NODES[node.type];
        const p = node.props ?? {};
        return (
          <details key={node.id} className="ed-v2-node">
            <summary>{d.label[ui]}</summary>
            {Object.entries(d.props).map(([k, f]) => (
              <FieldBox key={k} k={k} f={f} value={p[k]} onChange={(v) => {
                const next = { ...p, [k]: v };
                if (v === undefined) delete next[k];
                onChange(setAt(value, path, next));
              }} />
            ))}
            {node.type === "code" ? <CodePreview props={p} /> : null}
          </details>
        );
      })}
    </div>
  );
}
