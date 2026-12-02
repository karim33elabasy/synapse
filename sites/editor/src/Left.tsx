// The dark left panel (spec 025 § 4, T102): «أدوات البناء | ويدجتس العيادة», search, groups of square tiles from
// `paletteOf()`, and three quiet entries: ready sections (with thumbnails), my blocks, «ابنيلي سكشن»; plus the layers
// tree. Tiles are dragged onto the canvas (or clicked: added after the selection).

import { lazy, Suspense, useEffect, useMemo, useRef, useState } from "react";
import { paletteOf, previewSections } from "../../src/index.ts";
import type { Node } from "../../src/index.ts";
import { addNode, removeSelected, toggleHidden } from "./actions.ts";
import { deleteBlock, listBlocks, listLibrary, saveBlock } from "./api.ts";
import type { BlockRow, LibraryRow } from "./api.ts";
import { beginDrag, registerDrop } from "./dnd.ts";
import type { DropHit } from "./dnd.ts";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { editDraft, forestOf, getState, select, setState, toast, useStore, useT } from "./state.ts";
import { TC, useTC } from "./i18n_c.ts";
import { CAT_ORDER, CATS, searchLibrary, VERTICALS } from "./libsearch.ts";
import { effective, find, flatten, forestIds, insert, kindOf, reMint, ROOT } from "./tree.ts";
import type { Kind } from "./tree.ts";
import { canvasBp, nodeName, rovingKeys, setLocalName } from "./util.ts";

export function LeftPanel() {
  const view = useStore((s) => s.left);
  const tab = useStore((s) => s.tab);
  const t = useT();
  if (tab !== "build") return <SidePanel />;
  return (
    <aside className="ed-left" aria-label={t.tabBuild}>
      {view === "palette" ? <Palette /> : null}
      {view === "library" ? <Library /> : null}
      {view === "blocks" ? <Blocks /> : null}
      {view === "layers" ? <Layers /> : null}
    </aside>
  );
}

const ThemePanel = lazy(() => import("./ThemePanel.tsx"));
const PagesPanel = lazy(() => import("./PagesPanel.tsx"));
const SettingsPanel = lazy(() => import("./SettingsPanel.tsx"));

/** The Pages / Theme / Settings tabs use the same column (the canvas stays visible and restyles live). */
function SidePanel() {
  const tab = useStore((s) => s.tab);
  const t = useT();
  return (
    <aside className="ed-left light wide" aria-label={tab}>
      <Suspense fallback={<p className="ed-pad ed-hint">{t.loading}</p>}>
        {tab === "theme" ? <ThemePanel /> : tab === "pages" ? <PagesPanel /> : <SettingsPanel />}
      </Suspense>
    </aside>
  );
}

function Head({ title, back = true }: { title: string; back?: boolean }) {
  const t = useT();
  return (
    <div className="ed-left-head">
      {back ? <button type="button" className="ed-iconbtn" aria-label={t.back} title={t.back} onClick={() => setState({ left: "palette" })}><Icon n="chevron" className="flip" /></button> : null}
      <h2>{title}</h2>
    </div>
  );
}

let codeAllowed: boolean | null = null;

function Palette() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const which = useStore((s) => s.palette);
  const settings = useStore((s) => s.bundle?.site.settings);
  const [q, setQ] = useState("");
  const [, force] = useState(0);
  useEffect(() => {
    if (codeAllowed !== null) return;
    import("./api.ts").then((a) => a.codeCheck()).then(() => { codeAllowed = true; force(1); }, () => { codeAllowed = false; force(1); });
  }, []);
  const groups = useMemo(() => {
    const needle = q.trim().toLowerCase();
    const both = needle ? [...paletteOf("build"), ...paletteOf("clinic")] : paletteOf(which);
    return both.map((g) => ({
      ...g,
      tiles: g.tiles.filter((d) => (d.type !== "code" || (settings as { custom_code?: string } | undefined)?.custom_code !== "off" && codeAllowed !== false) &&
        (!needle || d.label.ar.includes(needle) || d.label.en.toLowerCase().includes(needle) || d.type.includes(needle))),
    })).filter((g) => g.tiles.length);
  }, [q, which, settings, codeAllowed]);
  return (
    <>
      <div className="ed-seg2" role="tablist">
        <button type="button" role="tab" aria-selected={which === "build"} className={which === "build" ? "on" : ""} onClick={() => setState({ palette: "build" })}>{t.buildTools}</button>
        <button type="button" role="tab" aria-selected={which === "clinic"} className={which === "clinic" ? "on" : ""} onClick={() => setState({ palette: "clinic" })}>{t.clinicWidgets}</button>
      </div>
      <label className="ed-search">
        <Icon n="search" size={16} />
        <input type="search" value={q} placeholder={t.search} aria-label={t.search} onChange={(e) => setQ(e.target.value)} />
      </label>
      <div className="ed-left-scroll">
        {groups.map(({ group, tiles }) => (
          <section key={group.key} className="ed-group">
            <h3>{group.label[ui]}</h3>
            <div className="ed-tiles" role="group" aria-label={group.label[ui]} onKeyDown={(e) => rovingKeys(e, 2)}>
              {tiles.map((d) => (
                <button type="button" key={d.type} className="ed-tile" data-type={d.type} title={d.label[ui]}
                  onPointerDown={(e) => {
                    if (e.button !== 0) return;
                    e.preventDefault();
                    beginDrag(e, { kind: "tile", type: d.type, label: d.label[ui], icon: d.type }, () => {
                      const id = addNode(d.type);
                      if (id) setState({ selected: [id] });
                    });
                  }}
                  onKeyDown={(e) => {
                    if (e.key === "Enter" || e.key === " ") {
                      e.preventDefault();
                      const id = addNode(d.type);
                      if (id) setState({ selected: [id] });
                    }
                  }}>
                  <Icon n={d.type} size={22} />
                  <span>{d.label[ui]}</span>
                </button>
              ))}
            </div>
          </section>
        ))}
        {!groups.length ? <p className="ed-hint ed-pad">{t.noResults}</p> : null}
        <p className="ed-hint ed-pad small">{t.dragHint}</p>
      </div>
      <nav className="ed-quiet" aria-label={t.more}>
        <button type="button" onClick={() => setState({ left: "library" })}><Icon n="library" />{t.readySections}</button>
        <button type="button" onClick={() => setState({ left: "blocks" })}><Icon n="blocks" />{t.myBlocks}</button>
        <button type="button" className="ai" onClick={() => setState({ dialog: "ai", aiTarget: null, aiMode: "section" })}><Icon n="spark" />{t.aiBuild}</button>
        <button type="button" className="ai" onClick={() => setState({ dialog: "ai", aiTarget: null, aiMode: "page" })}><Icon n="pages" />{TC().aiPage}</button>
        <button type="button" onClick={() => setState({ left: "layers" })}><Icon n="layers" />{t.layers}</button>
      </nav>
    </>
  );
}

// ------------------------------------------------------------------------------------------------ thumbnails
/** A section drawn by the renderer at desktop width, scaled into a card (no script; nothing loads but the site's CSS). */
export function Thumb({ node, height = 120 }: { node: Node; height?: number }) {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const box = useRef<HTMLDivElement>(null);
  const [visible, setVisible] = useState(false);
  const [w, setW] = useState(220);
  useEffect(() => {
    const el = box.current!;
    setW(el.clientWidth || 220);
    const io = new IntersectionObserver((e) => e.some((x) => x.isIntersecting) && setVisible(true), { rootMargin: "200px" });
    io.observe(el);
    return () => io.disconnect();
  }, []);
  const html = useMemo(() => {
    if (!visible) return "";
    try {
      const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: { schema: 2 as const, sections: p.slug === "" ? [node] : [] } }));
      const r = previewSections(b.site, pages, b.data, "", lang, { languages: b.languages, rootDomain: b.site.root_domain });
      // Frames (custom code, maps, videos) are not loaded in a thumbnail: a grey box stands in.
      const sec = (r.sections.find((x) => x.id === node.id)?.html ?? "").replace(/<iframe\b[^>]*>(?:<\/iframe>)?/g, '<div style="height:180px;background:#e2e8f0;border-radius:12px"></div>');
      return `<!doctype html><html lang="${r.lang}" dir="${r.dir}"><head><meta charset="utf-8"><style>${r.css.replace(/<\/style/gi, "")}body{margin:0;overflow:hidden}.an{opacity:1!important;transform:none!important}</style></head><body class="${r.bodyClass}">${sec}</body></html>`;
    } catch {
      return "";
    }
  }, [visible, node, b.site.theme, lang]);
  const scale = w / 1280;
  return (
    <div className="ed-thumb" ref={box} style={{ height }}>
      {html ? <iframe title="" tabIndex={-1} aria-hidden="true" sandbox="allow-same-origin" srcDoc={html} style={{ width: 1280, height: height / scale, transform: `scale(${scale})` }} /> : null}
    </div>
  );
}

function ReadyCard({ name, node, thumb, category, onDelete, extra }: { name: string; node: Node; thumb?: string; category?: string; onDelete?: () => void; extra?: React.ReactNode }) {
  const t = useT();
  const tc = useTC();
  const target = useStore((s) => s.aiTarget);
  const [img, setImg] = useState<"try" | "ok" | "no">(thumb ? "try" : "no");
  const chrome = category === "header" || category === "footer" ? category : null;
  const add = () => {
    // Header / footer designs replace the site's global header / footer (stored on the home page).
    if (chrome) return setGlobalChrome(chrome, node);
    const id = addNode(node, target ? { parent: ROOT, index: target.index } : { parent: ROOT, index: forestOf().sections.length });
    if (id) {
      setState({ selected: [id], aiTarget: null });
      import("./engine.ts").then(({ engine }) => setTimeout(() => engine.reveal(id), 60));
    }
  };
  return (
    <div className="ed-card" onPointerDown={(e) => {
      if (chrome || e.button !== 0 || (e.target as HTMLElement).closest("button,input,select")) return;
      e.preventDefault();
      beginDrag(e, { kind: "ready", node, label: name, icon: node.type });
    }}>
      {img !== "no" ? (
        <div className="ed-thumb img"><img src={thumb} alt="" loading="lazy" onLoad={() => setImg("ok")} onError={() => setImg("no")} /></div>
      ) : <Thumb node={node} />}
      <div className="ed-card-foot">
        <span title={name}>{name}</span>
        {extra}
        {onDelete ? <button type="button" className="ed-iconbtn" aria-label={`${t.delete} ${name}`} title={t.delete} onClick={onDelete}><Icon n="trash" size={15} /></button> : null}
        <button type="button" className="ed-btn sm" onClick={add} aria-label={`${t.add} ${name}`}>{chrome ? tc.useAs : t.add}</button>
      </div>
    </div>
  );
}

/** Puts a header / footer design in the site's global slot (home page draft), with fresh ids. */
function setGlobalChrome(slot: "header" | "footer", node: Node): void {
  const s = getState();
  const home = s.bundle?.pages.find((p) => p.slug === "");
  if (!home) return;
  const used = new Set<string>();
  for (const d of Object.values(s.working)) for (const id of JSON.stringify(d).match(/"id":"([a-z0-9]+)"/g) ?? []) used.add(id.slice(6, -1));
  editDraft(home.id, (d) => ({ ...d, [slot]: reMint(node, used) }), "chrome:" + slot);
  toast(TC().chromeSet, "ok");
}

function Library() {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const rows = useStore((s) => s.library);
  const [cat, setCat] = useState<string>("");
  const [q, setQ] = useState("");
  const [vertical, setVertical] = useState("");
  useEffect(() => {
    if (rows) return;
    // Older databases list only the first sixteen: the editor's own copy fills in the rest.
    import("../../src/library/index.ts").then((m) => {
      const local = m.LIBRARY_ALL.map((e) => ({ key: e.key, name: e.name, category: e.category, vertical: e.vertical, section: e.section, tags: e.tags } as LibraryRow));
      return listLibrary().then((r) => {
        const have = new Set(r.map((x) => x.key));
        return [...r.map((x) => ({ ...x, tags: x.tags ?? local.find((l) => l.key === x.key)?.tags })), ...local.filter((l) => !have.has(l.key))];
      }).catch(() => local);
    }).then((r) => setState({ library: r }));
  }, [rows]);
  const allowed = (rows ?? []).filter((r) => !JSON.stringify(r.section).includes('"type":"code"') || codeAllowed !== false);
  const cats = CAT_ORDER.filter((c) => allowed.some((r) => r.category === c)).concat([...new Set(allowed.map((r) => r.category))].filter((c) => !CAT_ORDER.includes(c)));
  const list = searchLibrary(allowed, q, cat, vertical);
  const groups = cat || q ? [{ c: cat, list }] : cats.map((c) => ({ c, list: list.filter((r) => r.category === c) })).filter((g) => g.list.length);
  return (
    <>
      <Head title={t.readySections} />
      <label className="ed-search ed-pad-x"><Icon n="search" size={16} /><input type="search" value={q} placeholder={tc.libSearch} aria-label={tc.libSearch} onChange={(e) => setQ(e.target.value)} /></label>
      <div className="ed-lib-filters">
        <label className="ed-mini-sel dark"><span className="sr">{tc.vertical}</span><select aria-label={tc.vertical} value={vertical} onChange={(e) => setVertical(e.target.value)}>
          <option value="">{tc.vertical}: {tc.vertical_all}</option>
          {VERTICALS.map((v) => <option key={v} value={v}>{tc[`vertical_${v}`]}</option>)}
        </select></label>
        <span className="ed-hint small">{list.length}</span>
      </div>
      <div className="ed-chips" role="tablist" aria-label={tc.purpose} onKeyDown={(e) => rovingKeys(e)}>
        <button type="button" role="tab" aria-selected={!cat} className={!cat ? "on" : ""} onClick={() => setCat("")}>{t.all}</button>
        {cats.map((c) => <button type="button" role="tab" aria-selected={cat === c} key={c} className={cat === c ? "on" : ""} onClick={() => setCat(c)}>{CATS[c]?.[ui] ?? c}</button>)}
      </div>
      <div className="ed-left-scroll cards">
        {!rows ? <p className="ed-hint ed-pad">{t.loading}</p> : !list.length ? <p className="ed-hint ed-pad">{t.noResults}</p> : groups.map((g) => (
          <section key={g.c || "all"} className="ed-lib-group" aria-label={CATS[g.c]?.[ui] ?? t.all}>
            {!cat && !q ? <h3 className="ed-group-h">{CATS[g.c]?.[ui] ?? g.c}</h3> : null}
            {g.list.map((r) => <ReadyCard key={r.key} name={r.name[ui] ?? r.key} node={r.section} thumb={r.thumb ?? `/_lib/${r.key}.webp`} category={r.category} />)}
          </section>
        ))}
      </div>
      <p className="ed-hint ed-pad small">{t.libraryHint}</p>
    </>
  );
}

function Blocks() {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const rows = useStore((s) => s.blocks);
  const pages = useStore((s) => s.bundle?.pages ?? []);
  const [err, setErr] = useState(false);
  const [renaming, setRenaming] = useState<string | null>(null);
  const [name, setName] = useState("");
  useEffect(() => {
    if (rows) return;
    listBlocks().then((r) => setState({ blocks: r })).catch(() => { setErr(true); setState({ blocks: [] }); });
  }, [rows]);
  const asSection = (b: BlockRow): Node => b.kind === "section" ? b.node : { id: "blkwrap0", type: "section", children: [b.node] };
  const rename = async (b: BlockRow) => {
    const v = name.trim().slice(0, 60);
    setRenaming(null);
    if (!v || v === b.name) return;
    try {
      await saveBlock({ id: b.id, name: v, kind: b.kind, node: b.node });
      setState({ blocks: (getState().blocks ?? []).map((x) => (x.id === b.id ? { ...x, name: v } : x)) });
    } catch {
      toast(t.failed, "warn");
    }
  };
  const toPage = (b: BlockRow, pageId: string) => {
    const p = pages.find((x) => x.id === pageId);
    if (!p) return;
    // The same insert as on the open page: fresh ids, unique anchors, nesting kept.
    editDraft(pageId, (d) => {
      const f = { sections: d.sections, header: d.header, footer: d.footer };
      const r = insert(f, reMint(asSection(b), forestIds(f)), { parent: ROOT, index: d.sections.length });
      return r.select ? { ...d, sections: r.forest.sections } : d;
    }, "block:" + b.id + pageId);
    toast(fill(tc.blockAddedTo, { x: p.slug || t.home }), "ok");
  };
  return (
    <>
      <Head title={t.myBlocks} />
      <p className="ed-hint ed-pad small">{t.blocksHint}</p>
      <div className="ed-left-scroll cards">
        {!rows ? <p className="ed-hint ed-pad">{t.loading}</p> : !rows.length ? <p className="ed-hint ed-pad">{err ? t.failed : t.noBlocks}</p> :
          rows.map((b) => (
            <div key={b.id} className="ed-block">
              {renaming === b.id ? (
                <form className="ed-folder-new ed-pad-x" onSubmit={(e) => { e.preventDefault(); void rename(b); }}>
                  <input className="ed-input" autoFocus value={name} maxLength={60} aria-label={tc.renameBlock} onChange={(e) => setName(e.target.value)}
                    onBlur={() => void rename(b)} onKeyDown={(e) => e.key === "Escape" && setRenaming(null)} />
                </form>
              ) : null}
              <ReadyCard name={b.name} node={b.kind === "row" ? b.node : asSection(b)} onDelete={async () => {
                if (!confirm(fill(tc.confirmBlockDel, { x: b.name }))) return;
                await deleteBlock(b.id).catch(() => toast(t.failed, "warn"));
                setState({ blocks: null });
              }} extra={<>
                <button type="button" className="ed-iconbtn" aria-label={`${tc.renameBlock} ${b.name}`} title={tc.renameBlock} onClick={() => { setRenaming(b.id); setName(b.name); }}><Icon n="rename" size={15} /></button>
                <label className="ed-mini-sel dark icon" title={tc.copyToPage}><Icon n="pages" size={15} /><select aria-label={`${tc.copyToPage} ${b.name}`} value="" onChange={(e) => e.target.value && toPage(b, e.target.value)}>
                  <option value="">{tc.copyToPage}</option>
                  {pages.map((p) => <option key={p.id} value={p.id}>{(p.title as Record<string, string>)[ui] || p.slug || t.home}</option>)}
                </select></label>
              </>} />
            </div>
          ))}
      </div>
    </>
  );
}

// ------------------------------------------------------------------------------------------------ layers
const ROW_H = 30;

function Layers() {
  const t = useT();
  const s = useStore((x) => x);
  const forest = forestOf(s);
  const rows = useMemo(() => flatten(forest), [forest.sections, forest.header, forest.footer]);
  // Sections start folded (a 40-section page reads as a list of sections); the selection's branch opens.
  const [open, setOpen] = useState<Set<string>>(new Set());
  useEffect(() => {
    const id = s.selected[0];
    const r = id ? find(forest, id) : null;
    if (r && r.path.some((p) => !open.has(p.id))) setOpen((o) => new Set([...o, ...r.path.map((p) => p.id)]));
  }, [s.selected[0]]);
  const [renaming, setRenaming] = useState<string | null>(null);
  const [drop, setDrop] = useState<{ id: string; pos: "before" | "after" | "inside" } | null>(null);
  const list = useRef<HTMLDivElement>(null);
  const [scroll, setScroll] = useState(0);
  const [height, setHeight] = useState(600);
  const bp = canvasBp();
  // Collapsed branches are skipped; the list is virtualised (60 sections ≈ 1000 rows stay fast).
  const visible = useMemo(() => {
    const out: typeof rows = [];
    let skip = -1;
    for (const r of rows) {
      if (skip >= 0 && r.depth > skip) continue;
      skip = -1;
      out.push(r);
      if (!open.has(r.node.id)) skip = r.depth;
    }
    return out;
  }, [rows, open]);
  useEffect(() => {
    const el = list.current!;
    const ro = new ResizeObserver(() => setHeight(el.clientHeight));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  // Keep the selection in view.
  useEffect(() => {
    const id = s.selected[0];
    const i = visible.findIndex((r) => r.node.id === id);
    const el = list.current;
    if (i < 0 || !el) return;
    const y = i * ROW_H;
    if (y < el.scrollTop || y > el.scrollTop + el.clientHeight - ROW_H) el.scrollTop = y - el.clientHeight / 2;
  }, [s.selected[0]]);
  // Drop target inside the layers list (rows: before / after / inside).
  useEffect(() => registerDrop({
    hit(x, y, kind: Kind): DropHit | null {
      const el = list.current;
      if (!el) return null;
      const r = el.getBoundingClientRect();
      if (x < r.left || x > r.right || y < r.top || y > r.bottom) return null;
      const i = Math.floor((y - r.top + el.scrollTop) / ROW_H);
      const row = visible[Math.max(0, Math.min(i, visible.length - 1))];
      if (!row) return null;
      const f = forestOf();
      const at = find(f, row.node.id)!;
      const k = kindOf(row.node.type);
      const off = (y - r.top + el.scrollTop) - i * ROW_H;
      const holds = (k === "section" && kind === "row") || (k === "row" && kind === "column") || (k === "column" && kind === "item") ||
        (k === "section" && kind === "item") || (k === "column" && kind !== "section");
      const pos: "before" | "after" | "inside" = holds && off > ROW_H * 0.3 && off < ROW_H * 0.7 ? "inside" : off < ROW_H / 2 ? "before" : "after";
      setDrop({ id: row.node.id, pos });
      const parent = at.parent?.id ?? (at.where === "sections" ? ROOT : row.node.id);
      if (pos === "inside") return { target: { parent: row.node.id, index: row.node.children?.length ?? 0 } };
      return { target: { parent, index: at.index + (pos === "after" ? 1 : 0) } };
    },
    show(h) {
      if (!h) setDrop(null);
    },
    edge(_x, y) {
      const el = list.current;
      if (!el) return;
      const r = el.getBoundingClientRect();
      if (y < r.top + 30 && y > r.top - 10) el.scrollTop -= 12;
      else if (y > r.bottom - 30 && y < r.bottom + 10) el.scrollTop += 12;
    },
  }), [visible]);
  const first = Math.max(0, Math.floor(scroll / ROW_H) - 5);
  const last = Math.min(visible.length, first + Math.ceil(height / ROW_H) + 10);
  return (
    <>
      <Head title={t.layers} />
      <div className="ed-layers" ref={list} onScroll={(e) => setScroll((e.target as HTMLElement).scrollTop)} role="tree" aria-label={t.layers}>
        <div style={{ height: visible.length * ROW_H, position: "relative" }}>
          {visible.slice(first, last).map(({ node, depth, where }, k) => {
            const i = first + k;
            const sel = s.selected.includes(node.id);
            const hidden = effective(node.style, bp).hide === true;
            const hasKids = !!node.children?.length;
            const fixed = where !== "sections" && depth === 0;
            return (
              <div key={node.id} role="treeitem" aria-selected={sel} aria-level={depth + 1} aria-expanded={hasKids ? open.has(node.id) : undefined}
                className={"ed-layer" + (sel ? " on" : "") + (hidden ? " hid" : "") + (where !== "sections" ? " g" : "") +
                  (drop?.id === node.id ? " drop-" + drop.pos : "")}
                style={{ top: i * ROW_H, paddingInlineStart: 8 + depth * 14 }}
                onPointerDown={(e) => {
                  if (e.button !== 0 || (e.target as HTMLElement).closest("button,input")) return;
                  select(node.id, e.shiftKey);
                  if (!fixed) beginDrag(e, { kind: "node", id: node.id, label: nodeName(node, s.ui, s.lang, s.bundle!.site.default_lang), icon: node.type });
                }}
                onDoubleClick={() => setRenaming(node.id)}>
                <button type="button" className="ed-twist" aria-label={hasKids ? (open.has(node.id) ? "−" : "+") : ""} disabled={!hasKids}
                  onClick={() => setOpen((c) => { const n = new Set(c); if (n.has(node.id)) n.delete(node.id); else n.add(node.id); return n; })}>
                  {hasKids ? <Icon n="chevron" size={12} className={open.has(node.id) ? "rot" : "flip"} /> : null}
                </button>
                <Icon n={node.type} size={14} />
                {renaming === node.id ? (
                  <input className="ed-input xs" autoFocus defaultValue={nodeName(node, s.ui, s.lang, s.bundle!.site.default_lang)}
                    onBlur={(e) => { setLocalName(node.id, e.target.value); setRenaming(null); }}
                    onKeyDown={(e) => { if (e.key === "Enter") (e.target as HTMLInputElement).blur(); if (e.key === "Escape") setRenaming(null); }} />
                ) : <span className="ed-layer-name">{nodeName(node, s.ui, s.lang, s.bundle!.site.default_lang)}</span>}
                <span className="ed-layer-act">
                  <button type="button" title={t.rename} aria-label={t.rename} onClick={() => setRenaming(node.id)}><Icon n="rename" size={13} /></button>
                  <button type="button" title={fill(hidden ? t.show : t.hide, { bp: t[bp] })} aria-label={fill(hidden ? t.show : t.hide, { bp: t[bp] })}
                    onClick={() => toggleHidden([node.id])}><Icon n={hidden ? "eyeOff" : "eye"} size={13} /></button>
                </span>
              </div>
            );
          })}
        </div>
      </div>
      <p className="ed-hint ed-pad small">{t.shortcuts}</p>
      <div className="ed-row ed-pad">
        <button type="button" className="ed-btn sm" disabled={!s.selected.length} onClick={removeSelected}><Icon n="trash" />{t.delete}</button>
      </div>
    </>
  );
}

