// The context inspector (spec 025 T106/T108): shown for the selected node only. Content (its props from the catalogue),
// Style (every STYLE_KEY of its kind, per breakpoint: the device switch picks which breakpoint is edited, overridden
// values carry a dot and a reset) and Advanced (animation, ready touches, sticky, id, block, AI). Without a selection the
// column shows the checks before publish.

import { lazy, Suspense, useMemo, useState } from "react";

const CodePanel = lazy(() => import("./CodeEditor.tsx").then((m) => ({ default: m.CodePanel })));
import { isStock, ANIMATIONS, BG_SIZES, CLASSES, FONT_SIZES, FONT_WEIGHTS, LAYOUTS, NODES, RADII, SHADOWS, SPACE, STYLE_KEYS } from "../../src/index.ts";
import type { Background, Bp, Node, StyleProps } from "../../src/index.ts";
import {
  addNode, duplicateSelected, removeSelected, resetNodeBp, setNodeProps, setNodeStyle, setRowLayout, toggleHidden,
} from "./actions.ts";
import { LayoutIcon } from "./Canvas.tsx";
import { errorsByNode, runChecks } from "./checks.ts";
import { ColorPick, FieldControl, ImagePick, Row, Seg, Slider, Stepper, Toggle } from "./controls.tsx";
import { PhotoSlot } from "./PhotoSlot.tsx";
import { fill, valueLabel } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { currentPage, edit, forestOf, getState, homePage, select, setState, useStore, useT } from "./state.ts";
import { effective, find, kindOf, mintId, forestIds, sourceOf } from "./tree.ts";
import { canvasBp, nodeName, rovingKeys, typeLabel, INLINE_TYPES } from "./util.ts";
const RestylePanel = lazy(() => import("./ai.tsx").then((m) => ({ default: m.RestylePanel })));

type Tab = "content" | "style" | "advanced";

export function Inspector() {
  const t = useT();
  const s = useStore((x) => x);
  const [tab, setTab] = useState<Tab>("content");
  if (!s.bundle) return null;
  const f = forestOf(s);
  const id = s.selected[0];
  const r = id ? find(f, id) : null;
  if (!r) return <aside className="ed-right" aria-label={t.checks}><Checks /></aside>;
  const n = r.node;
  const ui = s.ui;
  if (s.selected.length > 1) {
    return (
      <aside className="ed-right" aria-label={t.settings}>
        <div className="ed-insp-head"><h2>{fill(t.multi, { n: s.selected.length })}</h2>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={() => select(null)}><Icon n="close" /></button></div>
        <div className="ed-pad ed-row wrap">
          <button type="button" className="ed-btn" onClick={() => toggleHidden()}><Icon n="eyeOff" />{fill(t.hide, { bp: t[canvasBp()] })}</button>
          <button type="button" className="ed-btn danger" onClick={removeSelected}><Icon n="trash" />{t.delete}</button>
        </div>
      </aside>
    );
  }
  const crumbs = [...r.path, n];
  const page = currentPage(s)!;
  const home = homePage(s);
  const draftOf = r.where === "sections" ? s.working[page.id] : home ? s.working[home.id] : undefined;
  const errs = errorsByNode(draftOf, r.where === "sections" ? s.errors[page.id] : home ? s.errors[home.id] : []).get(n.id) ?? [];
  return (
    <aside className="ed-right" aria-label={typeLabel(n.type, ui)}>
      <div className="ed-insp-head">
        <Icon n={n.type} size={18} />
        <h2>{nodeName(n, ui, s.lang, s.bundle.site.default_lang)}</h2>
        <button type="button" className="ed-iconbtn" aria-label={t.close} title={t.close} onClick={() => select(null)}><Icon n="close" /></button>
      </div>
      <nav className="ed-crumbs" aria-label={t.selectParent}>
        {crumbs.map((c, i) => (
          <button type="button" key={c.id} className={c.id === n.id ? "on" : ""} onClick={() => select(c.id)}>
            {typeLabel(c.type, ui)}{i < crumbs.length - 1 ? <Icon n="chevron" size={10} className="flip" /> : null}
          </button>
        ))}
      </nav>
      {r.where !== "sections" ? <p className="ed-note g"><Icon n="info" size={14} />{r.where === "header" ? t.globalHeader : t.globalFooter}</p> : null}
      <div className="ed-tabs" role="tablist" aria-label={t.settings} onKeyDown={(e) => {
        rovingKeys(e);
        const k = (e.target as HTMLElement).dataset.tab as Tab | undefined;
        if (k && ["ArrowLeft", "ArrowRight", "Home", "End"].includes(e.key)) setTab(((document.activeElement as HTMLElement)?.dataset.tab as Tab) ?? k);
      }}>
        {(["content", "style", "advanced"] as Tab[]).map((k) => (
          <button type="button" role="tab" key={k} id={`ed-tab-${k}`} data-tab={k} aria-controls="ed-insp-body" aria-selected={tab === k} tabIndex={tab === k ? 0 : -1}
            className={tab === k ? "on" : ""} onClick={() => setTab(k)}>{t[k]}</button>
        ))}
      </div>
      <div className="ed-insp-body" id="ed-insp-body" role="tabpanel" aria-labelledby={`ed-tab-${tab}`}>
        {errs.length ? (
          <div className="ed-errbox" role="alert">{errs.map((e, i) => <p key={i}><Icon n="warn" size={14} />{t.errCodes[e.code] ?? e.code} <code>{e.path.split(".").slice(-1)[0]}</code></p>)}</div>
        ) : null}
        {tab === "content" ? <Content n={n} /> : tab === "style" ? <StyleTab n={n} /> : <Advanced n={n} />}
      </div>
    </aside>
  );
}

// ------------------------------------------------------------------------------------------------ content
function Content({ n }: { n: Node }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const d = NODES[n.type];
  const p = n.props ?? {};
  const k = kindOf(n.type);
  const set = (key: string) => (v: unknown) => setNodeProps(n.id, { [key]: v });
  const altMissing = n.type === "image" && p.src && p.decorative !== true && !(p.alt && Object.values(p.alt as Record<string, string>).some((x) => x.trim()));
  const skip = new Set(n.type === "image" ? ["fx", "fy", "w", "h"] : n.type === "code" ? ["h_desktop", "h_tablet", "h_phone", "height", "html", "css", "js"] : n.type === "row" ? ["layout"] : n.type === "table" ? ["rows", "cols"] : []);
  return (
    <>
      {k === "row" ? <RowControls n={n} /> : null}
      {k === "column" ? <ColumnControls n={n} /> : null}
      {k === "section" ? (
        <Row label={t.background}>
          <button type="button" className="ed-btn sm primary" onClick={() => import("./state.ts").then((m) => m.openMedia((x) => setNodeStyle(n.id, "bg", { ...(n.style?.desktop?.bg ?? {}), img: x.url, size: "cover" }, "desktop")))}>
            <Icon n="upload" size={15} />{t.uploadBg}</button>
        </Row>
      ) : null}
      {n.type === "image" ? (
        <Row label={d.props.src.label?.[ui] ?? "src"} err={altMissing ? t.altMissing : null}>
          {isStock(p.stock) && !p.src ? (
            <PhotoSlot label="" src={null} stock={p.stock} fx={(p.fx as number) ?? 50} fy={(p.fy as number) ?? 50} ratio={p.stock.w && p.stock.h ? `${p.stock.w}/${p.stock.h}` : "4/3"}
              onPick={(src, st) => {
                const m = src ? getState().bundle?.media.find((x) => x.url === src) : undefined;
                setNodeProps(n.id, src ? { src, w: m?.width, h: m?.height, stock: undefined } : { stock: st ?? undefined, src: undefined, w: st?.w, h: st?.h });
              }}
              onFocal={(x, y) => setNodeProps(n.id, { fx: x, fy: y }, "focal")} onClear={() => setNodeProps(n.id, { stock: undefined })} />
          ) : (
          <ImagePick value={p.src as string | undefined} onChange={(v) => {
            const m = v ? getState().bundle?.media.find((x) => x.url === v) : undefined;
            setNodeProps(n.id, { src: v, w: m?.width, h: m?.height });
          }} onStock={(st) => setNodeProps(n.id, { stock: st, src: undefined, w: st.w, h: st.h })}
            focal={{ x: p.fx as number, y: p.fy as number }} onFocal={(x, y) => setNodeProps(n.id, { fx: x, fy: y }, "focal")} />
          )}
        </Row>
      ) : null}
      {Object.entries(d.props).filter(([key]) => !skip.has(key) && !(n.type === "image" && key === "src")).map(([key, f]) => (
        <Row key={key} label={f.k === "bool" ? "" : f.label?.[ui] ?? key} err={n.type === "image" && key === "alt" && altMissing ? t.altMissing : null}>
          <FieldControl k={key} f={f} value={p[key]} onChange={set(key)} type={n.type} />
        </Row>
      ))}
      {n.type === "table" ? <TableGrid n={n} /> : null}
      {n.type === "code" ? <Suspense fallback={<p className="ed-hint">{t.codeLoading}</p>}><CodePanel n={n} /></Suspense> : null}
      {n.type === "code" ? <CodeHeights n={n} /> : null}
      {n.type === "booking" || n.type === "form" ? <p className="ed-note"><Icon n="info" size={14} />{t.safeMode}</p> : null}
      {INLINE_TYPES.has(n.type) || k === "section" ? (
        <button type="button" className="ed-btn ai block" onClick={() => import("./ai.tsx").then((m) => m.improve(n.id))}><Icon n="spark" />{t.improve}</button>
      ) : null}
      {k === "section" ? <Suspense fallback={null}><RestylePanel id={n.id} /></Suspense> : null}
    </>
  );
}

/** Spec 030: the table's cells as a grid of inputs (the open site language), with rows and columns added or removed. */
function TableGrid({ n }: { n: Node }) {
  const ui = useStore((s) => s.ui);
  const lang = useStore((s) => s.lang);
  const L = (ar: string, en: string) => (ui === "ar" ? ar : en);
  const p = n.props ?? {};
  const cols = Math.min(6, Math.max(1, typeof p.cols === "number" ? p.cols : 3));
  const rows = Array.isArray(p.rows) ? p.rows as Record<string, Record<string, string> | undefined>[] : [];
  const put = (next: typeof rows, c = cols) => setNodeProps(n.id, { rows: next, cols: c }, "table");
  const cell = (r: number, c: number, v: string) => put(rows.map((row, i) => {
    if (i !== r) return row;
    const out = { ...row };
    const map = { ...(out[`c${c + 1}`] ?? {}) };
    if (v) map[lang] = v;
    else delete map[lang];
    if (Object.keys(map).length) out[`c${c + 1}`] = map;
    else delete out[`c${c + 1}`];
    return out;
  }));
  return (
    <div className="ed-f">
      <div className="ed-f-l"><span>{L("خانات الجدول", "Table cells")}</span></div>
      <div className="ed-tgrid" style={{ gridTemplateColumns: `repeat(${cols}, minmax(0,1fr)) 26px` }}>
        {rows.map((row, r) => (
          <div className="ed-tgrid-row" key={r} style={{ display: "contents" }}>
            {Array.from({ length: cols }, (_, c) => (
              <input key={c} className={"ed-input" + (r === 0 && p.header === true ? " head" : "")} value={row[`c${c + 1}`]?.[lang] ?? ""} maxLength={200}
                aria-label={`${r + 1} × ${c + 1}`} onChange={(e) => cell(r, c, e.target.value)} />
            ))}
            <button type="button" className="ed-iconbtn" aria-label={L("احذف الصف", "Remove row")} title={L("احذف الصف", "Remove row")} disabled={rows.length <= 1} onClick={() => put(rows.filter((_, i) => i !== r))}><Icon n="close" size={12} /></button>
          </div>
        ))}
      </div>
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm" disabled={rows.length >= 40} onClick={() => put([...rows, {}])}><Icon n="plus" size={14} />{L("صف", "Row")}</button>
        <button type="button" className="ed-btn sm" disabled={cols >= 6} onClick={() => put(rows, cols + 1)}><Icon n="plus" size={14} />{L("عمود", "Column")}</button>
        <button type="button" className="ed-btn sm ghost" disabled={cols <= 1} onClick={() => put(rows.map((row) => { const o = { ...row }; delete o[`c${cols}`]; return o; }), cols - 1)}>{L("احذف آخر عمود", "Remove last column")}</button>
      </div>
      <p className="ed-hint small">{L("ممكن كمان تدوس مرتين على أي خانة في الصفحة وتكتب فيها.", "You can also double-click any cell on the page and type in it.")}</p>
    </div>
  );
}

function CodeHeights({ n }: { n: Node }) {
  const t = useT();
  const p = n.props ?? {};
  return (
    <Row label={t.codeHeight}>
      <Seg label={t.codeHeight} value={(p.height as string) ?? "auto"} values={["auto", "fixed"]} onChange={(v) => setNodeProps(n.id, { height: v ?? "auto" })}
        labels={(v) => (v === "auto" ? t.codeAuto : t.codeFixed)} />
      {p.height === "fixed" ? (["desktop", "tablet", "phone"] as Bp[]).map((bp) => (
        <label key={bp} className="ed-inline"><Icon n={bp} size={15} /><span>{t[bp]}</span>
          <Slider label={t[bp]} min={40} max={4000} step={10} value={p[`h_${bp}`] as number | undefined} onChange={(v) => setNodeProps(n.id, { [`h_${bp}`]: v })} unit="px" /></label>
      )) : null}
    </Row>
  );
}

function RowControls({ n }: { n: Node }) {
  const t = useT();
  const bp = canvasBp();
  const eff = effective(n.style, bp);
  const cols = n.children?.length ?? 1;
  return (
    <>
      <Row label={t.rowLayout}>
        <div className="ed-layouts">
          {Object.keys(LAYOUTS).map((k) => (
            <button type="button" key={k} title={k} aria-label={k} className={n.props?.layout === k ? "on" : ""} onClick={() => setRowLayout(n.id, k)}><LayoutIcon k={k} /></button>
          ))}
        </div>
      </Row>
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm" disabled={cols >= 4} onClick={() => addColumn(n)}><Icon n="plus" size={14} />{t.addColumn}</button>
      </div>
      {bp !== "desktop" ? (
        <>
          <Row label="" dot={sourceOf(n.style, bp, "stack") === bp ? fill(t.overridden, { bp: t[bp] }) : null}>
            <Toggle label={`${t.stackOn} · ${t[bp]}`} value={eff.stack ?? bp === "phone"} onChange={(v) => setNodeStyle(n.id, "stack", v)} />
          </Row>
          <Row label=""><Toggle label={`${t.reverseOn} · ${t[bp]}`} value={eff.reverse === true} onChange={(v) => setNodeStyle(n.id, "reverse", v || undefined)} /></Row>
        </>
      ) : null}
    </>
  );
}

function addColumn(row: Node): void {
  edit((f) => {
    const used = forestIds(f);
    const cols = [...(row.children ?? []), { id: mintId(used), type: "column", children: [] }];
    if (cols.length > 4) return f;
    const layout = ["1", "1-1", "1-1-1", "1-1-1-1"][cols.length - 1];
    return mapRow(f, row.id, cols, layout);
  });
}
function mapRow(f: ReturnType<typeof forestOf>, id: string, cols: Node[], layout: string) {
  const walk = (list: Node[]): Node[] => list.map((x) => x.id === id ? { ...x, props: { ...(x.props ?? {}), layout }, children: cols } : x.children ? { ...x, children: walk(x.children) } : x);
  return { ...f, sections: walk(f.sections), ...(f.header ? { header: walk([f.header])[0] } : {}), ...(f.footer ? { footer: walk([f.footer])[0] } : {}) };
}

function ColumnControls({ n }: { n: Node }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const r = find(forestOf(), n.id);
  const row = r?.parent;
  if (!row) return null;
  return (
    <>
      <RowControls n={row} />
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm" onClick={() => addNode("text", { parent: n.id, index: n.children?.length ?? 0 })}><Icon n="plus" size={14} />{typeLabel("text", ui)}</button>
        <button type="button" className="ed-btn sm ghost" disabled={(row.children?.length ?? 1) <= 1} onClick={removeSelected}><Icon n="trash" size={14} />{t.removeColumn}</button>
      </div>
    </>
  );
}

// ------------------------------------------------------------------------------------------------ style
const GRID_WIDGETS = new Set(["services", "doctors", "specialties", "branches", "stats", "gallery", "testimonials", "insurance", "logos", "before_after", "faq"]);
function keysFor(n: Node): Set<string> {
  const k = kindOf(n.type);
  const base = ["pt", "pb", "mt", "mb", "minh", "align", "hide", "bg", "bw", "bc", "bs", "r", "sh", "color", "order"];
  if (k === "section") return new Set([...base, "ps", "pe", "gap", "maxw", "minvh", "valign"].filter((x) => x !== "order"));
  if (k === "row") return new Set([...base, "gap", "maxw", "valign", "stack", "reverse"]);
  if (k === "column") return new Set([...base, "ps", "pe", "gap", "w", "valign"]);
  return new Set([...base, "ps", "pe", "w", "maxw", "fs", "fw", "lh", ...(GRID_WIDGETS.has(n.type) ? ["cols"] : [])]);
}

function StyleTab({ n }: { n: Node }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const bp = canvasBp();
  const eff = effective(n.style, bp);
  const keys = keysFor(n);
  const set = (k: string) => (v: unknown) => setNodeStyle(n.id, k, v, bp);
  const dot = (k: string) => {
    const src = sourceOf(n.style, bp, k);
    return src === bp && bp !== "desktop" ? fill(t.overridden, { bp: t[bp] }) : null;
  };
  const inh = (k: string) => {
    const src = sourceOf(n.style, bp, k);
    return src && src !== bp ? fill(t.inherits, { bp: t[src] }) : null;
  };
  const reset = (k: string) => (sourceOf(n.style, bp, k) === bp ? () => setNodeStyle(n.id, k, undefined, bp) : undefined);
  const lab = (k: string) => STYLE_KEYS[k].label[ui];
  const has = (k: string) => keys.has(k);
  const bpOverrides = bp !== "desktop" && n.style?.[bp] && Object.keys(n.style[bp]!).length;
  const sp = (k: string) => (
    <Stepper label={lab(k)} steps={SPACE} value={eff[k as keyof StyleProps] as number | undefined} onChange={set(k)} />
  );
  return (
    <>
      <div className={"ed-bpbar bp-" + bp}>
        <Icon n={bp} size={16} />
        <span>{fill(t.editingFor, { bp: t[bp] })}</span>
        {bpOverrides ? <button type="button" className="ed-link xs" onClick={() => resetNodeBp(n.id, bp)}>{fill(t.resetBp, { bp: t[bp] })}</button> : null}
      </div>
      <Composition n={n} eff={eff} set={set} />
      <details open className="ed-group-st">
        <summary>{t.spacing}</summary>
        <div className="ed-box-model">
          <span className="lbl">{t.margin}</span>
          <div className="m-top">{has("mt") ? sp("mt") : null}</div>
          <div className="ed-box-pad">
            <span className="lbl">{t.padding}</span>
            <div className="p-top">{sp("pt")}</div>
            <div className="p-mid">
              {has("ps") ? sp("ps") : <span />}
              <div className="ed-box-core" />
              {has("pe") ? sp("pe") : <span />}
            </div>
            <div className="p-bot">{sp("pb")}</div>
          </div>
          <div className="m-bot">{has("mb") ? sp("mb") : null}</div>
        </div>
        {has("gap") ? <Row label={lab("gap")} dot={dot("gap")} onReset={reset("gap")} hint={inh("gap")}>{sp("gap")}</Row> : null}
      </details>
      <details open className="ed-group-st">
        <summary>{t.size}</summary>
        {has("w") ? (
          <Row label={lab("w")} dot={dot("w")} onReset={reset("w")} hint={inh("w")}>
            <Seg label={lab("w")} value={typeof eff.w === "string" ? eff.w : typeof eff.w === "number" ? "pct" : undefined} values={["auto", "full", "pct"] as const}
              labels={(v) => (v === "pct" ? "%" : valueLabel(v, ui))} onChange={(v) => set("w")(v === "pct" ? 50 : v)} />
            {typeof eff.w === "number" ? <Slider label={lab("w")} min={10} max={100} value={eff.w} onChange={set("w")} unit="%" /> : null}
          </Row>
        ) : null}
        {has("maxw") ? <Row label={lab("maxw")} dot={dot("maxw")} onReset={reset("maxw")} hint={inh("maxw")}><Slider label={lab("maxw")} min={160} max={1600} step={10} value={eff.maxw} onChange={set("maxw")} unit="px" /></Row> : null}
        <Row label={lab("minh")} dot={dot("minh")} onReset={reset("minh")} hint={inh("minh")}><Slider label={lab("minh")} min={0} max={1200} step={10} value={eff.minh} onChange={set("minh")} unit="px" /></Row>
        {has("minvh") ? <Row label={lab("minvh")} dot={dot("minvh")} onReset={reset("minvh")} hint={inh("minvh")}><Slider label={lab("minvh")} min={0} max={100} value={eff.minvh} onChange={set("minvh")} unit="%" /></Row> : null}
      </details>
      <details open className="ed-group-st">
        <summary>{t.layoutGroup}</summary>
        <Row label={lab("align")} dot={dot("align")} onReset={reset("align")} hint={inh("align")}>
          <Seg label={lab("align")} value={eff.align} values={["start", "center", "end"] as const} onChange={set("align")}
            labels={(v) => <Icon n={v === "start" ? "alignStart" : v === "center" ? "alignCenter" : "alignEnd"} size={16} />} />
        </Row>
        {has("valign") ? <Row label={lab("valign")} dot={dot("valign")} onReset={reset("valign")} hint={inh("valign")}><Seg label={lab("valign")} value={eff.valign} values={["start", "center", "end", "stretch"] as const} onChange={set("valign")} /></Row> : null}
        {has("cols") ? <Row label={fill(t.columnsOn, { bp: t[bp] })} dot={dot("cols")} onReset={reset("cols")}><Seg label={lab("cols")} value={eff.cols} values={[1, 2, 3, 4] as const} onChange={set("cols")} labels={(v) => String(v)} /></Row> : null}
        {has("order") ? <Row label={lab("order")} dot={dot("order")} onReset={reset("order")} hint={inh("order")}><Slider label={lab("order")} min={0} max={12} value={eff.order} onChange={set("order")} /></Row> : null}
        <Row label="" dot={dot("hide")} onReset={reset("hide")}>
          <Toggle label={fill(t.hide, { bp: t[bp] })} value={eff.hide === true} onChange={(v) => set("hide")(v ? true : bp === "desktop" ? undefined : false)} />
        </Row>
      </details>
      {has("fs") || has("color") ? (
        <details open className="ed-group-st">
          <summary>{t.typography}</summary>
          {has("fs") ? <Row label={lab("fs")} dot={dot("fs")} onReset={reset("fs")} hint={inh("fs")}><Seg label={lab("fs")} value={eff.fs} values={FONT_SIZES} onChange={set("fs")} /></Row> : null}
          {has("fw") ? <Row label={lab("fw")} dot={dot("fw")} onReset={reset("fw")} hint={inh("fw")}><Seg label={lab("fw")} value={eff.fw} values={FONT_WEIGHTS} onChange={set("fw")} labels={(v) => String(v)} /></Row> : null}
          {has("lh") ? <Row label={lab("lh")} dot={dot("lh")} onReset={reset("lh")} hint={inh("lh")}><Seg label={lab("lh")} value={eff.lh} values={["tight", "normal", "loose"] as const} onChange={set("lh")} /></Row> : null}
          <Row label={lab("color")} dot={dot("color")} onReset={reset("color")} hint={inh("color")}><ColorPick label={lab("color")} value={eff.color} onChange={set("color")} /></Row>
        </details>
      ) : null}
      <details open className="ed-group-st">
        <summary>{t.background}</summary>
        <BgEditor n={n} bg={eff.bg} onChange={set("bg")} dot={dot("bg")} />
      </details>
      <details className="ed-group-st">
        <summary>{t.border}</summary>
        <Row label={lab("bw")} dot={dot("bw")} onReset={reset("bw")}><Slider label={lab("bw")} min={0} max={8} value={eff.bw} onChange={set("bw")} unit="px" /></Row>
        <Row label={lab("bc")} dot={dot("bc")} onReset={reset("bc")}><ColorPick label={lab("bc")} value={eff.bc} onChange={set("bc")} /></Row>
        <Row label={lab("bs")} dot={dot("bs")} onReset={reset("bs")}><Seg label={lab("bs")} value={eff.bs} values={["solid", "dashed"] as const} onChange={set("bs")} /></Row>
        <Row label={lab("r")} dot={dot("r")} onReset={reset("r")}><Seg label={lab("r")} value={eff.r} values={RADII} onChange={set("r")} /></Row>
        <Row label={lab("sh")} dot={dot("sh")} onReset={reset("sh")}><Seg label={lab("sh")} value={eff.sh} values={SHADOWS} onChange={set("sh")} /></Row>
      </details>
    </>
  );
}

// Spec 026 gaps: the design language's composition keys for designers — picture frame, grade and grain, offset /
// overlap, hairline, type role, section rhythm — as visual swatches (each sets the theme role, never a raw value).
const IMG_TYPES = new Set(["image", "gallery", "before_after", "video"]);
const TEXT_TYPES = new Set(["heading", "text", "eyebrow", "callout", "list", "quote"]);
type Sw = { v: string; ar: string; en: string };
function Swatches({ label, items, value, onPick, kind }: { label: string; items: Sw[]; value: string | undefined; onPick: (v: string | undefined) => void; kind: string }) {
  const ui = useStore((s) => s.ui);
  return (
    <div className="ed-f">
      <div className="ed-f-l"><span>{label}</span></div>
      <div className={"ed-sws ed-sws-" + kind} role="radiogroup" aria-label={label}>
        {items.map((x) => {
          const on = (value ?? "none") === x.v;
          return (
            <button type="button" key={x.v} role="radio" aria-checked={on} className={on ? "on" : ""} onClick={() => onPick(x.v === "none" ? undefined : x.v)}>
              <i className={`sw-${kind} sw-${kind}-${x.v}`} aria-hidden="true"><b /></i><span>{ui === "ar" ? x.ar : x.en}</span>
            </button>
          );
        })}
      </div>
    </div>
  );
}

function Composition({ n, eff, set }: { n: Node; eff: StyleProps; set: (k: string) => (v: unknown) => void }) {
  const ui = useStore((s) => s.ui);
  const k = kindOf(n.type);
  const cls = n.style?.cls ?? [];
  const setCls = (drop: readonly string[], add: string | undefined) =>
    setNodeStyle(n.id, "cls", [...cls.filter((c) => !drop.includes(c)), ...(add ? [add] : [])].slice(0, 4));
  const img = IMG_TYPES.has(n.type);
  const txt = TEXT_TYPES.has(n.type);
  const L = (ar: string, en: string) => (ui === "ar" ? ar : en);
  const BLEED = ["bleed-start", "bleed-end"] as const;
  const OVER = ["overlap-corner", "overlap-end", "overlap-top"] as const;
  const frame = BLEED.some((c) => cls.includes(c)) ? "bleed" : eff.mask === "arch" ? "arch" : eff.mask === "round" ? "soft" : eff.ar === "4:5" || eff.ar === "3:4" ? "tall" : "none";
  const grade = eff.treat ?? "none";
  const offset = OVER.find((c) => cls.includes(c)) ?? "none";
  const role = cls.includes("uppercase") ? "label" : eff.ff === "head" ? "display" : eff.ff === "body" ? "editorial" : "none";
  if (k === "root") return null;
  return (
    <details open className="ed-group-st ed-compose">
      <summary>{L("التكوين", "Composition")}</summary>
      {img ? (
        <>
          <Swatches kind="frame" label={L("إطار الصورة", "Picture frame")} value={frame} items={[
            { v: "none", ar: "طبيعي", en: "Plain" }, { v: "arch", ar: "قوس", en: "Arch" }, { v: "soft", ar: "ناعم", en: "Soft" },
            { v: "tall", ar: "طولي", en: "Tall" }, { v: "bleed", ar: "لحد الحافة", en: "Bleed" }]}
            onPick={(v) => {
              set("mask")(v === "arch" ? "arch" : v === "soft" ? "round" : undefined);
              set("ar")(v === "tall" ? "4:5" : undefined);
              setCls(BLEED, v === "bleed" ? (document.dir === "rtl" ? "bleed-start" : "bleed-end") : undefined);
            }} />
          <Swatches kind="grade" label={L("درجة الصورة", "Picture grade")} value={grade} items={[
            { v: "none", ar: "زي ما هي", en: "As is" }, { v: "natural", ar: "طبيعي دافي", en: "Natural" }, { v: "mono", ar: "أبيض وأسود", en: "Mono" },
            { v: "duotone", ar: "لونين", en: "Duotone" }, { v: "cinematic", ar: "سينمائي", en: "Cinematic" }]}
            onPick={(v) => set("treat")(v)} />
          <Toggle label={L("حبيبات فيلم خفيفة", "Fine film grain")} value={cls.includes("grain")} onChange={(v) => setCls(["grain"], v ? "grain" : undefined)} />
        </>
      ) : null}
      {k !== "section" ? (
        <Swatches kind="offset" label={L("الإزاحة والتداخل", "Offset & overlap")} value={offset} items={[
          { v: "none", ar: "في مكانه", en: "In place" }, { v: "overlap-corner", ar: "على الركن", en: "Over corner" },
          { v: "overlap-end", ar: "على الطرف", en: "Over edge" }, { v: "overlap-top", ar: "طالع لفوق", en: "Lifted" }]}
          onPick={(v) => setCls(OVER, v)} />
      ) : null}
      <Swatches kind="rule" label={L("الخط الرفيع", "Hairline")} value={eff.rule} items={[
        { v: "none", ar: "من غير", en: "None" }, { v: "top", ar: "فوق", en: "Top" }, { v: "bottom", ar: "تحت", en: "Bottom" }, { v: "both", ar: "الاتنين", en: "Both" }]}
        onPick={(v) => set("rule")(v)} />
      {txt ? (
        <Swatches kind="type" label={L("دور الخط", "Type role")} value={role} items={[
          { v: "none", ar: "زي التصميم", en: "As designed" }, { v: "display", ar: "عنوان كبير", en: "Display" },
          { v: "editorial", ar: "تحريري", en: "Editorial" }, { v: "label", ar: "تسمية صغيرة", en: "Label" }]}
          onPick={(v) => {
            set("ff")(v === "display" ? "head" : v === "editorial" ? "body" : undefined);
            setCls(["uppercase"], v === "label" ? "uppercase" : undefined);
          }} />
      ) : null}
      {k === "section" ? (
        <Swatches kind="pad" label={L("إيقاع السكشن", "Section rhythm")} value={eff.pad ?? "normal"} items={[
          { v: "tight", ar: "مضغوط", en: "Tight" }, { v: "normal", ar: "عادي", en: "Normal" }, { v: "airy", ar: "واسع", en: "Airy" }, { v: "bleed", ar: "من غير هوامش", en: "Bleed" }]}
          onPick={(v) => set("pad")(v === "normal" ? undefined : v)} />
      ) : null}
    </details>
  );
}

/** Section / node background: none, colour, gradient or a picture with focal point, overlay, size and fixed. */
function BgEditor({ n, bg, onChange, dot }: { n: Node; bg: Background | undefined; onChange: (v: unknown) => void; dot: string | null }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const kind = bg?.img ? "image" : bg?.grad ? "gradient" : bg?.color ? "color" : "none";
  const [mode, setMode] = useState(kind);
  const cur = mode === "none" ? "none" : mode;
  const put = (patch: Partial<Background> | null) => {
    if (!patch) return onChange(undefined);
    const next: Background = { ...(bg ?? {}), ...patch };
    for (const k of Object.keys(next) as (keyof Background)[]) if (next[k] === undefined) delete next[k];
    onChange(Object.keys(next).length ? next : undefined);
  };
  return (
    <div className="ed-bg">
      {dot ? <span className="ed-dot inline" title={dot} /> : null}
      <Seg label={t.background} value={cur} values={["none", "color", "gradient", "image"] as const}
        labels={(v) => ({ none: t.none, color: t.color, gradient: t.gradient, image: t.image })[v]}
        onChange={(v) => {
          setMode(v ?? "none");
          if (!v || v === "none") put(null);
          else if (v === "color") put({ color: bg?.color ?? "soft", grad: undefined, img: undefined });
          else if (v === "gradient") put({ grad: bg?.grad ?? { from: "primary", to: "accent", angle: 135 }, img: undefined });
        }} />
      {cur === "color" ? <ColorPick label={t.color} value={bg?.color} onChange={(v) => put({ color: v })} allowNone={false} /> : null}
      {cur === "gradient" ? (
        <>
          <label className="ed-inline"><span>{t.from}</span><ColorPick label={t.from} value={bg?.grad?.from} allowNone={false} onChange={(v) => put({ grad: { from: v ?? "primary", to: bg?.grad?.to ?? "accent", angle: bg?.grad?.angle ?? 135 } })} /></label>
          <label className="ed-inline"><span>{t.to}</span><ColorPick label={t.to} value={bg?.grad?.to} allowNone={false} onChange={(v) => put({ grad: { from: bg?.grad?.from ?? "primary", to: v ?? "accent", angle: bg?.grad?.angle ?? 135 } })} /></label>
          <Row label={t.angle}><Slider label={t.angle} min={0} max={359} value={bg?.grad?.angle ?? 135} onChange={(v) => put({ grad: { from: bg?.grad?.from ?? "primary", to: bg?.grad?.to ?? "accent", angle: v ?? 0 } })} unit="°" /></Row>
        </>
      ) : null}
      {cur === "image" ? (
        <>
          <ImagePick value={bg?.img} onChange={(v) => put({ img: v, size: bg?.size ?? "cover" })} focal={{ x: bg?.fx, y: bg?.fy }} onFocal={(x, y) => put({ fx: x, fy: y })} />
          {bg?.img ? (
            <>
              <Row label={t.fit}><Seg label={t.fit} value={bg.size ?? "cover"} values={BG_SIZES} onChange={(v) => put({ size: v })} /></Row>
              <Toggle label={t.fixed} value={bg.fixed === true} onChange={(v) => put({ fixed: v || undefined })} />
              <Row label={t.overlay}><ColorPick label={t.overlay} value={bg.overlay} onChange={(v) => put({ overlay: v, ov: v ? bg.ov ?? 40 : undefined })} /></Row>
              {bg.overlay ? <Row label={t.opacity}><Slider label={t.opacity} min={0} max={90} value={bg.ov} onChange={(v) => put({ ov: v })} unit="%" /></Row> : null}
              {kindOf(n.type) === "section" ? <Toggle label={valueLabel("dark", ui)} value={n.props?.tone === "dark"} onChange={(v) => setNodeProps(n.id, { tone: v ? "dark" : undefined })} /> : null}
            </>
          ) : null}
        </>
      ) : null}
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ advanced
function Advanced({ n }: { n: Node }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const st = n.style ?? {};
  const cls = st.cls ?? [];
  const k = kindOf(n.type);
  return (
    <>
      <Row label={t.anim}><Seg label={t.anim} value={st.anim ?? "none"} values={ANIMATIONS} onChange={(v) => setNodeStyle(n.id, "anim", v ?? "none")} /></Row>
      {st.anim && st.anim !== "none" ? <Row label={t.delay}><Slider label={t.delay} min={0} max={1200} step={50} value={st.delay} onChange={(v) => setNodeStyle(n.id, "delay", v || undefined)} unit="ms" /></Row> : null}
      <Row label={t.classes}>
        <div className="ed-chips wrap">
          {CLASSES.map((c) => (
            <button type="button" key={c} className={cls.includes(c) ? "on" : ""} aria-pressed={cls.includes(c)}
              onClick={() => setNodeStyle(n.id, "cls", cls.includes(c) ? cls.filter((x) => x !== c) : [...cls, c].slice(0, 4))}>{valueLabel(c, ui)}</button>
          ))}
        </div>
      </Row>
      {k === "section" ? <Toggle label={t.sticky} value={st.sticky === true} onChange={(v) => setNodeStyle(n.id, "sticky", v || undefined)} /> : null}
      <Row label="id"><code className="ed-code" dir="ltr">.i-{n.id}</code></Row>
      <div className="ed-row wrap">
        <button type="button" className="ed-btn sm" onClick={duplicateSelected}><Icon n="copy" size={14} />{t.duplicate}</button>
        {k === "section" || k === "row" ? <button type="button" className="ed-btn sm" onClick={() => setState({ dialog: "block" })}><Icon n="save" size={14} />{t.saveBlock}</button> : null}
        <button type="button" className="ed-btn sm danger" onClick={removeSelected}><Icon n="trash" size={14} />{t.delete}</button>
      </div>
    </>
  );
}

// ------------------------------------------------------------------------------------------------ checks
export function Checks() {
  const t = useT();
  const s = useStore((x) => x);
  const page = currentPage(s);
  const list = useMemo(() => (s.bundle && page ? runChecks(s.bundle, page.id, s.working, s.errors, t, s.lang) : []), [s.working, s.errors, s.lang, page?.id, s.bundle?.site.theme, t]);
  return (
    <div className="ed-checks-panel">
      <div className="ed-insp-head"><Icon n="check" /><h2>{t.checks}</h2></div>
      <p className="ed-hint ed-pad small">{t.noSelection}. {t.noSelectionHint}</p>
      {!list.length ? <p className="ed-ok ed-pad"><Icon n="check" />{t.checksOk}</p> : (
        <ul className="ed-checklist">
          {list.map((c) => (
            <li key={c.key} className={c.level}>
              <Icon n={c.level === "error" ? "warn" : "info"} size={15} />
              <span>{c.text}</span>
              {c.node || c.page ? <button type="button" className="ed-link xs" onClick={() => {
                if (c.page) setState({ pageId: c.page, selected: [] });
                if (!c.node) return;
                select(c.node!);
                import("./engine.ts").then(({ engine }) => engine.reveal(c.node!));
              }}>{t.fix}</button> : c.key === "seo" ? <button type="button" className="ed-link xs" onClick={() => setState({ tab: "pages" })}>{t.fix}</button> : null}
            </li>
          ))}
        </ul>
      )}
      <p className="ed-hint ed-pad small">{t.shortcuts}</p>
    </div>
  );
}
