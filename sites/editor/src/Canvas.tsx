// The stage: the canvas frame at the device's width (scaled to fit, drag the edge for any width), the floating toolbar
// of the selected node, the text toolbar while typing in place, the right-click menu, the "add section" pill between
// sections, the first-section empty state, and the drag ghost.

import { useEffect, useLayoutEffect, useReducer, useRef, useState } from "react";
import { BP_DEVICE, LAYOUTS, NODES, RICH_COLORS } from "../../src/index.ts";
import type { Node } from "../../src/index.ts";
import {
  addNode, copySelected, duplicateSelected, nudgeSelected, paste, removeSelected, setNodeStyle, setRowLayout, toggleHidden,
} from "./actions.ts";
import { dragView, onDrag, wheelPx } from "./dnd.ts";
import { askText } from "./ask.tsx";
import { engine } from "./engine.ts";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { currentPage, forestOf, getState, openMedia, select, setState, useStore, useT } from "./state.ts";
import { effective, find, kindOf, ROOT } from "./tree.ts";
import { BP_OF_WIDTH, canvasBp, clamp, INLINE_TYPES, typeLabel } from "./util.ts";

const GUTTER = 24;

export function Canvas() {
  const stage = useRef<HTMLDivElement>(null);
  const frame = useRef<HTMLIFrameElement>(null);
  const [size, setSize] = useState({ w: 900, h: 700 });
  const [, tick] = useReducer((x: number) => x + 1, 0);
  const s = useStore((x) => x);
  const t = useT();
  const [menu, setMenu] = useState<{ x: number; y: number; id: string | null } | null>(null);
  const [addAt, setAddAt] = useState<{ index: number; open: boolean } | null>(null);
  useToolbarMenu(setMenu);

  useLayoutEffect(() => {
    const el = stage.current!;
    const ro = new ResizeObserver(() => setSize({ w: el.clientWidth, h: el.clientHeight }));
    ro.observe(el);
    setSize({ w: el.clientWidth, h: el.clientHeight });
    return () => ro.disconnect();
  }, []);

  // Frame width: the device's (desktop fills the stage between 1024 and 1280), or the width dragged by hand.
  const avail = Math.max(320, size.w - GUTTER * 2);
  const fw = s.width ?? (s.device === "desktop" ? clamp(avail, 1024, 1280) : BP_DEVICE[s.device]);
  const scale = Math.min(1, avail / fw);
  const fh = Math.max(480, (size.h - GUTTER) / scale);
  engine.scale = scale;

  useEffect(() => {
    engine.mount(frame.current!);
    engine.onChange = tick;
    engine.onMenu = (x, y, id) => setMenu({ x, y, id });
    engine.onDouble = (id) => {
      const n = find(forestOf(), id)?.node;
      if (n?.type === "image") openMedia((m) => import("./actions.ts").then((a) => a.setNodeProps(id, { src: m.url, w: m.width, h: m.height, stock: undefined })), (st) => import("./actions.ts").then((a) => a.setNodeProps(id, { stock: st, src: undefined, w: st.w, h: st.h })));
    };
    return () => engine.unmount();
  }, []);
  // Re-render on every change of what the canvas shows (the engine skips unchanged sections).
  const page = currentPage(s);
  const home = s.bundle?.pages.find((p) => p.slug === "");
  useEffect(() => {
    engine.render();
  }, [s.working[page?.id ?? ""], home ? s.working[home.id] : null, s.lang, s.bundle?.site.theme, s.bundle?.data, s.pageId, s.uploading, s.errors, fw]);
  useEffect(() => {
    engine.paint();
  }, [s.selected, s.editing, scale, size]);
  // A node selected from the layers, the checks or the keyboard comes into view.
  useEffect(() => {
    if (s.selected[0]) requestAnimationFrame(() => engine.reveal(s.selected[0]));
  }, [s.selected[0]]);
  useEffect(() => onDrag(tick), []);
  // A wheel over the grey stage beside the frame, over the floating toolbars or the add pill scrolls the canvas page
  // (the stage itself never scrolls: the frame fills it). A box of its own that can still scroll keeps the wheel.
  useEffect(() => {
    const el = stage.current!;
    const onWheel = (e: WheelEvent) => {
      if (e.ctrlKey || e.defaultPrevented) return;
      const { dx, dy } = wheelPx(e);
      for (let n = e.target as HTMLElement | null; n && n !== el; n = n.parentElement) {
        const cs = getComputedStyle(n);
        const canY = /auto|scroll/.test(cs.overflowY) && n.scrollHeight > n.clientHeight + 1 &&
          (dy < 0 ? n.scrollTop > 0 : n.scrollTop + n.clientHeight < n.scrollHeight - 1);
        if (canY) return;
      }
      e.preventDefault();
      engine.scrollBy(dx, dy);
    };
    el.addEventListener("wheel", onWheel, { passive: false });
    return () => el.removeEventListener("wheel", onWheel);
  }, []);
  useEffect(() => {
    const close = () => setMenu(null);
    window.addEventListener("pointerdown", close);
    window.addEventListener("blur", close);
    return () => {
      window.removeEventListener("pointerdown", close);
      window.removeEventListener("blur", close);
    };
  }, []);

  // Drag the frame's edge: any width (the breakpoint follows the width, as on a real screen).
  const resize = (e: React.PointerEvent, side: 1 | -1) => {
    e.preventDefault();
    const x0 = e.clientX, w0 = fw;
    const mv = (ev: PointerEvent) => {
      const w = clamp(Math.round(w0 + side * (ev.clientX - x0) * 2 / scale), 320, 1600);
      setState({ width: w, device: BP_OF_WIDTH(w) });
    };
    const up = () => {
      window.removeEventListener("pointermove", mv);
      window.removeEventListener("pointerup", up);
      document.body.classList.remove("ed-resizing");
    };
    document.body.classList.add("ed-resizing");
    window.addEventListener("pointermove", mv);
    window.addEventListener("pointerup", up);
  };

  const sel = s.selected[0] ?? null;
  const forest = s.bundle ? forestOf(s) : { sections: [] };
  const selNode = sel ? find(forest, sel)?.node ?? null : null;
  const rect = sel && !dragView() ? engine.rectOf(sel) : null;
  const stageRect = stage.current?.getBoundingClientRect();
  const hoverTop = engine.hover ? (() => {
    const r = find(forest, engine.hover);
    const top = r ? r.path[0] ?? r.node : null;
    return top && r?.where === "sections" ? top : null;
  })() : null;
  const hoverRect = hoverTop ? engine.rectOf(hoverTop.id) : null;
  const empty = s.bundle && page && !forest.sections.length;
  const mainRect = empty ? engine.doc?.getElementById("main")?.getBoundingClientRect() : null;
  const fr = engine.frameRect();
  const view = dragView();

  return (
    <div className="ed-stage" ref={stage}>
      <div className="ed-stage-in" style={{ width: fw * scale + 24, minHeight: "100%" }}>
        <div className="ed-frame-box" style={{ width: fw * scale, height: fh * scale }}>
          <iframe ref={frame} title={t.tabBuild} className="ed-frame" style={{ width: fw, height: fh, transform: `scale(${scale})` }} />
          <div className="ed-shield" />
          <button type="button" className="ed-resize start" aria-label={t.resizeHint} title={t.resizeHint} onPointerDown={(e) => resize(e, -1)} />
          <button type="button" className="ed-resize end" aria-label={t.resizeHint} title={t.resizeHint} onPointerDown={(e) => resize(e, 1)} />
        </div>
        {s.width ? (
          <div className="ed-widthtag" dir="ltr">{fw}px · {t[canvasBp()]}
            <button type="button" className="ed-link" onClick={() => setState({ width: null })}>{t.resetWidth}</button></div>
        ) : null}
      </div>
      {empty && mainRect && fr && stageRect ? (
        <div className="ed-empty" style={{ left: fr.left - stageRect.left + mainRect.left * scale, top: fr.top - stageRect.top + mainRect.top * scale + 12,
          width: Math.max(280, mainRect.width * scale) }}>
          <div className="ed-empty-ico"><Icon n="plus" size={28} /></div>
          <h2>{t.emptyTitle}</h2>
          <p>{t.emptyText}</p>
          <div className="ed-row center wrap">
            <button type="button" className="ed-btn primary" onClick={() => setState({ dialog: "templates" })}><Icon n="pages" />{t.emptyTemplates}</button>
            <button type="button" className="ed-btn" onClick={() => setState({ left: "library", tab: "build" })}><Icon n="library" />{t.emptyLibrary}</button>
            <button type="button" className="ed-btn ai" onClick={() => setState({ dialog: "ai", aiTarget: { index: 0 } })}><Icon n="spark" />{t.emptyAi}</button>
          </div>
        </div>
      ) : null}
      {hoverRect && stageRect && !s.editing && !view && hoverTop ? (
        <AddPill x={hoverRect.left - stageRect.left + hoverRect.width / 2} y={hoverRect.bottom - stageRect.top}
          index={forest.sections.findIndex((x) => x.id === hoverTop.id) + 1} open={addAt} setOpen={setAddAt} />
      ) : null}
      {rect && selNode && stageRect && !s.editing ? <Toolbar node={selNode} rect={rect} stage={stageRect} /> : null}
      {s.editing && rect && stageRect && selNode ? <TextBar node={selNode} rect={rect} stage={stageRect} /> : null}
      {menu ? <Menu x={menu.x} y={menu.y} id={menu.id} close={() => setMenu(null)} /> : null}
      {view ? (
        <div className={"ed-ghost" + (view.over ? " over" : "")} style={{ left: view.x, top: view.y }}>
          <Icon n={view.src.icon} size={20} /><span>{view.src.label}</span>
        </div>
      ) : null}
    </div>
  );
}

function AddPill({ x, y, index, open, setOpen }: { x: number; y: number; index: number; open: { index: number; open: boolean } | null;
  setOpen: (v: { index: number; open: boolean } | null) => void }) {
  const t = useT();
  const isOpen = open?.open && open.index === index;
  return (
    <div className="ed-addpill" style={{ left: x, top: y }} onPointerDown={(e) => e.stopPropagation()}>
      <button type="button" className="ed-addpill-btn" onClick={() => setOpen(isOpen ? null : { index, open: true })} aria-expanded={!!isOpen}>
        <Icon n="plus" size={14} />{t.addSection}
      </button>
      {isOpen ? (
        <div className="ed-pop">
          <button type="button" onClick={() => { addNode("section", { parent: ROOT, index }); setOpen(null); }}><Icon n="section" />{NODES.section.label[getState().ui]}</button>
          <button type="button" onClick={() => { setState({ left: "library", tab: "build", aiTarget: { index } }); setOpen(null); }}><Icon n="library" />{t.readySections}</button>
          <button type="button" className="ai" onClick={() => { setState({ dialog: "ai", aiTarget: { index } }); setOpen(null); }}><Icon n="spark" />{t.aiBuild}</button>
        </div>
      ) : null}
    </div>
  );
}

/** The selected node's floating toolbar. */
function Toolbar({ node, rect, stage }: { node: Node; rect: DOMRect; stage: DOMRect }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const multi = useStore((s) => s.selected.length);
  const f = forestOf();
  const r = find(f, node.id);
  const kind = kindOf(node.type);
  const chrome = r?.where !== "sections";
  const fixed = chrome && !r?.parent;
  const top = rect.top - stage.top - 44;
  const below = top < 6;
  const style = { left: clamp(rect.left - stage.left, 4, stage.width - 360), top: below ? rect.bottom - stage.top + 8 : top };
  const [lay, setLay] = useState(false);
  const bg = node.style?.desktop?.bg;
  const hidden = effective(node.style, canvasBp()).hide === true;
  const bp = t[canvasBp()];
  return (
    <div className="ed-toolbar" style={style} onPointerDown={(e) => e.stopPropagation()} role="toolbar" aria-label={typeLabel(node.type, ui)}>
      <button type="button" className="ed-tb-name" title={t.selectParent} onClick={() => r?.parent && select(r.parent.id)} disabled={!r?.parent}>
        <Icon n={node.type} size={15} />{multi > 1 ? fill(t.multi, { n: multi }) : typeLabel(node.type, ui)}{r?.parent ? <Icon n="parent" size={13} /> : null}
      </button>
      {!fixed ? (
        <button type="button" className="ed-tb-drag" title={t.drag} aria-label={t.drag}
          onPointerDown={(e) => import("./dnd.ts").then(({ beginDrag }) => beginDrag(e, { kind: "node", id: node.id, label: typeLabel(node.type, ui), icon: node.type }, undefined, { hold: false }))}>
          <Icon n="drag" /></button>
      ) : null}
      {INLINE_TYPES.has(node.type) ? <button type="button" title={t.editText} aria-label={t.editText} onClick={() => engine.startEdit(node.id)}><Icon n="text" /></button> : null}
      {node.type === "image" ? (
        <button type="button" title={t.changeImage} aria-label={t.changeImage}
          onClick={() => openMedia((m) => import("./actions.ts").then((a) => a.setNodeProps(node.id, { src: m.url, w: m.width, h: m.height, stock: undefined })), (st) => import("./actions.ts").then((a) => a.setNodeProps(node.id, { stock: st, src: undefined, w: st.w, h: st.h })))}><Icon n="image" /></button>
      ) : null}
      {kind === "section" ? (
        <button type="button" className="ed-tb-txt" title={t.uploadBg}
          onClick={() => openMedia((m) => setNodeStyle(node.id, "bg", { ...(bg ?? {}), img: m.url, size: bg?.size ?? "cover" }, "desktop"))}>
          <Icon n="image" />{t.uploadBg}</button>
      ) : null}
      {kind === "row" ? (
        <span className="ed-tb-wrap">
          <button type="button" className="ed-tb-txt" onClick={() => setLay(!lay)} aria-expanded={lay}><Icon n="columns" />{t.layout}</button>
          {lay ? (
            <div className="ed-pop layouts">
              {Object.keys(LAYOUTS).map((k) => (
                <button type="button" key={k} title={k} className={node.props?.layout === k ? "on" : ""} onClick={() => { setRowLayout(node.id, k); setLay(false); }}>
                  <LayoutIcon k={k} />
                </button>
              ))}
            </div>
          ) : null}
        </span>
      ) : null}
      {!fixed ? (
        <>
          <button type="button" title={t.moveUp} aria-label={t.moveUp} onClick={() => nudgeSelected(-1)}><Icon n="up" /></button>
          <button type="button" title={t.moveDown} aria-label={t.moveDown} onClick={() => nudgeSelected(1)}><Icon n="down" /></button>
          <button type="button" title={t.duplicate} aria-label={t.duplicate} onClick={duplicateSelected}><Icon n="copy" /></button>
        </>
      ) : null}
      <button type="button" title={fill(hidden ? t.show : t.hide, { bp })} aria-label={fill(hidden ? t.show : t.hide, { bp })} onClick={() => toggleHidden()}>
        <Icon n={hidden ? "eye" : "eyeOff"} /></button>
      {(kind === "section" || INLINE_TYPES.has(node.type)) && !chrome ? (
        <button type="button" className="ai" title={t.improve} aria-label={t.improve}
          onClick={() => import("./ai.tsx").then((m) => m.improve(node.id))}><Icon n="spark" /></button>
      ) : null}
      {!fixed ? <button type="button" className="danger" title={t.delete} aria-label={t.delete} onClick={removeSelected}><Icon n="trash" /></button> : null}
      <button type="button" title={t.more} aria-label={t.more} onClick={(e) => {
        const b = (e.currentTarget as HTMLElement).getBoundingClientRect();
        window.dispatchEvent(new CustomEvent("ed-menu", { detail: { x: b.left, y: b.bottom + 4, id: node.id } }));
      }}><Icon n="more" /></button>
    </div>
  );
}

export function LayoutIcon({ k }: { k: string }) {
  const parts = LAYOUTS[k] ?? [1];
  const sum = parts.reduce((a, b) => a + b, 0);
  let x = 1;
  return (
    <svg width="34" height="20" viewBox="0 0 34 20" aria-hidden="true">
      {parts.map((p, i) => {
        const w = (32 - (parts.length - 1) * 2) * (p / sum);
        const el = <rect key={i} x={x} y={2} width={w} height={16} rx={2} fill="currentColor" opacity={0.75} />;
        x += w + 2;
        return el;
      })}
    </svg>
  );
}

/** While typing in place: bold, italic, underline, link, lists, alignment and theme colours (rich text); alignment and
 * colour only for one-line texts. */
function TextBar({ node, rect, stage }: { node: Node; rect: DOMRect; stage: DOMRect }) {
  const t = useT();
  const rich = node.type === "text";
  const top = rect.top - stage.top - 46;
  const style = { left: clamp(rect.left - stage.left, 4, stage.width - 420), top: top < 6 ? rect.bottom - stage.top + 8 : top };
  const keep = (e: React.PointerEvent | React.MouseEvent) => e.preventDefault();
  const align = (a: string) => setNodeStyle(node.id, "align", a);
  const [colors, setColors] = useState(false);
  const cmd = (c: string, v?: string) => engine.exec(c, v);
  return (
    <div className="ed-toolbar text" style={style} onPointerDown={(e) => { e.stopPropagation(); keep(e); }} onMouseDown={keep} role="toolbar" aria-label={t.editText}>
      {rich ? (
        <>
          <button type="button" title={t.bold} aria-label={t.bold} onClick={() => cmd("bold")}><Icon n="bold" /></button>
          <button type="button" title={t.italic} aria-label={t.italic} onClick={() => cmd("italic")}><Icon n="italic" /></button>
          <button type="button" title={t.underline} aria-label={t.underline} onClick={() => cmd("underline")}><Icon n="underline" /></button>
          <button type="button" title={t.link} aria-label={t.link} onClick={async () => {
            const range = engine.selectionRange();
            const v = await askText(t.linkPrompt, "@book");
            if (v?.trim()) engine.exec("createLink", v.trim(), range);
          }}><Icon n="linkI" /></button>
          <button type="button" title={t.bullets} aria-label={t.bullets} onClick={() => cmd("insertUnorderedList")}><Icon n="ul" /></button>
          <button type="button" title={t.numbers} aria-label={t.numbers} onClick={() => cmd("insertOrderedList")}><Icon n="ol" /></button>
          <span className="ed-tb-sep" />
        </>
      ) : null}
      <button type="button" title={t.alignStart} aria-label={t.alignStart} onClick={() => align("start")}><Icon n="alignStart" /></button>
      <button type="button" title={t.alignCenter} aria-label={t.alignCenter} onClick={() => align("center")}><Icon n="alignCenter" /></button>
      <button type="button" title={t.alignEnd} aria-label={t.alignEnd} onClick={() => align("end")}><Icon n="alignEnd" /></button>
      <span className="ed-tb-wrap">
        <button type="button" title={t.textColor} aria-label={t.textColor} onClick={() => setColors(!colors)}><Icon n="droplet" /></button>
        {colors ? (
          <div className="ed-pop swatches">
            {(rich ? RICH_COLORS : ["primary", "accent", "text", "muted", "white"]).map((c) => (
              <button type="button" key={c} className={"sw sw-" + c} title={c} aria-label={c}
                onClick={() => { if (rich) cmd("color", c); else setNodeStyle(node.id, "color", c); setColors(false); }} />
            ))}
          </div>
        ) : null}
      </span>
      <span className="ed-tb-sep" />
      <button type="button" className="ed-tb-txt" onClick={() => engine.endEdit(true)}><Icon n="check" />{t.done}</button>
    </div>
  );
}

/** Right-click menu (and the toolbar's "more"). */
function Menu({ x, y, id, close }: { x: number; y: number; id: string | null; close: () => void }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const f = forestOf();
  const r = id ? find(f, id) : null;
  const n = r?.node;
  const fixed = !!r && r.where !== "sections" && !r.parent;
  const kind = n ? kindOf(n.type) : null;
  const run = (fn: () => void) => () => {
    fn();
    close();
  };
  const left = Math.min(x, window.innerWidth - 230), top = Math.min(y, window.innerHeight - 380);
  const bp = t[canvasBp()];
  const hidden = n ? effective(n.style, canvasBp()).hide === true : false;
  return (
    <div className="ed-menu" style={{ left, top }} role="menu" onPointerDown={(e) => e.stopPropagation()}>
      {n ? <div className="ed-menu-head"><Icon n={n.type} size={14} />{typeLabel(n.type, ui)}</div> : null}
      {n ? (
        <>
          <button type="button" role="menuitem" onClick={run(() => copySelected())}><Icon n="copy" />{t.copy}<kbd>Ctrl+C</kbd></button>
          {!fixed ? <button type="button" role="menuitem" onClick={run(() => copySelected(true))}><Icon n="trash" />{t.cut}<kbd>Ctrl+X</kbd></button> : null}
        </>
      ) : null}
      <button type="button" role="menuitem" onClick={run(() => paste(false))}><Icon n="pages" />{t.paste}<kbd>Ctrl+V</kbd></button>
      {n && kind !== "item" ? <button type="button" role="menuitem" onClick={run(() => paste(true))}><Icon n="pages" />{t.pasteInside}</button> : null}
      {n && !fixed ? (
        <>
          <button type="button" role="menuitem" onClick={run(duplicateSelected)}><Icon n="copy" />{t.duplicate}<kbd>Ctrl+D</kbd></button>
          <button type="button" role="menuitem" onClick={run(() => nudgeSelected(-1))}><Icon n="up" />{t.moveUp}<kbd>Alt+↑</kbd></button>
          <button type="button" role="menuitem" onClick={run(() => nudgeSelected(1))}><Icon n="down" />{t.moveDown}<kbd>Alt+↓</kbd></button>
        </>
      ) : null}
      {r?.parent ? <button type="button" role="menuitem" onClick={run(() => select(r.parent!.id))}><Icon n="parent" />{t.selectParent}<kbd>Esc</kbd></button> : null}
      {n ? <button type="button" role="menuitem" onClick={run(() => toggleHidden())}><Icon n={hidden ? "eye" : "eyeOff"} />{fill(hidden ? t.show : t.hide, { bp })}</button> : null}
      {n && (kind === "section" || kind === "row") && !fixed ? (
        <button type="button" role="menuitem" onClick={run(() => setState({ dialog: "block" }))}><Icon n="save" />{t.saveBlock}</button>
      ) : null}
      {n && (kind === "section" || INLINE_TYPES.has(n.type)) && !fixed ? (
        <button type="button" role="menuitem" className="ai" onClick={run(() => void import("./ai.tsx").then((m) => m.improve(n.id)))}><Icon n="spark" />{t.improve}</button>
      ) : null}
      {n && !fixed ? <button type="button" role="menuitem" className="danger" onClick={run(removeSelected)}><Icon n="trash" />{t.delete}<kbd>Del</kbd></button> : null}
    </div>
  );
}

// The toolbar's "more" opens the same menu.
export function useToolbarMenu(set: (m: { x: number; y: number; id: string | null }) => void) {
  useEffect(() => {
    const fn = (e: Event) => set((e as CustomEvent).detail);
    window.addEventListener("ed-menu", fn);
    return () => window.removeEventListener("ed-menu", fn);
  }, [set]);
}

