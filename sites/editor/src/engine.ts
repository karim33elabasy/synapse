// The canvas engine (spec 025 T101): the open page rendered by the published renderer (`editorCanvas`: every node
// carries `.i-<id>`, empty nodes keep a placeholder) inside a same-origin frame whose width is the device's, so the
// page's own media queries apply. Sections are re-rendered only when their node changed (immutable tree: compared by
// reference), the rest of the DOM is kept. Hover / selection outlines and the drop indicator live in an overlay layer
// inside the frame (document coordinates, so scrolling never moves them); the toolbar and menus live in the editor
// page (canvas.tsx) and are placed with `rectOf`.

import { editorCanvas, NODES } from "../../src/index.ts";
import type { Node, PageDraftV2 } from "../../src/index.ts";
import { dropImageFile, setNodeProps } from "./actions.ts";
import { errorsByNode } from "./checks.ts";
import type { DragSource, DropHit, DropProvider } from "./dnd.ts";
import { beginDrag, dragView, registerDrop } from "./dnd.ts";
import { fill } from "./i18n.ts";
import { htmlToRich, plainOf, richForEdit } from "./richedit.ts";
import { dropHasNoFiles } from "./pick.ts";
import { currentPage, forestOf, getState, homePage, select, setState, T, toast } from "./state.ts";
import type { Forest, Kind, Target } from "./tree.ts";
import { effective, find, flatten, kindOf, ROOT } from "./tree.ts";
import { canvasBp, i18nText, INLINE_TYPES, PART_TYPES, RICH_PARTS, typeLabel } from "./util.ts";
import { getPath, setPath } from "./paths.ts";
import { mediaSizes } from "./medialib.ts";
import { TC } from "./i18n_c.ts";

const CANVAS_CSS = `
html,body{min-height:100%}
html{scroll-behavior:auto!important}
body.ed-canvas{cursor:default}
body.ed-canvas a,body.ed-canvas button,body.ed-canvas summary,body.ed-canvas input,body.ed-canvas select,body.ed-canvas textarea{cursor:default}
body.ed-canvas .dock{display:none!important}
body.ed-canvas .sc.sticky,body.ed-canvas .sc-hdr{position:relative!important;top:auto!important}
body.ed-canvas .an{opacity:1!important;transform:none!important;animation:none!important}
#ed-ov{position:absolute;left:0;top:0;width:0;height:0;pointer-events:none;z-index:2147483000}
#ed-ov>div{position:absolute;box-sizing:border-box;pointer-events:none}
.ov-hover{outline:1.5px solid #3b82f6;outline-offset:-1px;border-radius:2px}
.ov-hover.k-section{outline:1.5px dashed #3b82f6}
.ov-sel{outline:2px solid #2563eb;outline-offset:-1px;border-radius:2px;box-shadow:0 0 0 4px rgba(37,99,235,.12)}
.ov-sel.k-section,.ov-sel.k-row,.ov-sel.k-column{outline-style:solid}
.ov-chip{font:600 11px/1 system-ui,"Segoe UI",Tahoma,sans-serif;background:#3b82f6;color:#fff;padding:3px 6px;border-radius:3px;white-space:nowrap;transform:translateY(-100%)}
.ov-chip.g{background:#0f766e}
.ov-line{background:#2563eb;border-radius:3px;box-shadow:0 0 0 2px rgba(255,255,255,.9)}
.ov-line::before,.ov-line::after{content:"";position:absolute;width:8px;height:8px;border-radius:50%;background:#2563eb;top:50%;transform:translate(-50%,-50%)}
.ov-line::before{left:0}.ov-line::after{left:100%}
.ov-line.v::before{left:50%;top:0}.ov-line.v::after{left:50%;top:100%}
.ov-zone{border:2px dashed #2563eb;background:rgba(37,99,235,.08);border-radius:6px}
.ov-err{outline:2px solid #dc2626;outline-offset:-1px}
.ov-errdot{width:18px;height:18px;border-radius:50%;background:#dc2626;color:#fff;font:700 12px/18px system-ui;text-align:center;transform:translate(-40%,-40%)}
.ov-hid{font:600 11px/1 system-ui;background:#475569;color:#fff;padding:3px 6px;border-radius:3px;transform:translateY(-100%)}
[data-ed-hidden]{opacity:.32!important;outline:2px dashed #94a3b8!important;outline-offset:-2px}
.ed-ph{display:flex!important;align-items:center;justify-content:center;gap:8px;min-height:64px;padding:12px;border:1.5px dashed #94a3b8;border-radius:8px;
  background:repeating-linear-gradient(135deg,rgba(148,163,184,.08) 0 10px,transparent 10px 20px);color:#475569;font:500 13px/1.5 system-ui,"Segoe UI",Tahoma,sans-serif;text-align:center}
.ed-ph[data-ed-ph="image"]{min-height:160px}
.ed-ph[data-ed-ph="spacer"]{min-height:24px}
.ed-ph::before{content:attr(data-ed-label)}
.cl:empty{min-height:96px;border:1.5px dashed #cbd5e1;border-radius:8px;display:flex!important;align-items:center;justify-content:center}
.cl:empty::before{content:attr(data-ed-empty);color:#64748b;font:500 13px system-ui,sans-serif}
.sc:not(:has(.rw)) .in{min-height:120px}
[data-ed-up]{position:relative}
[data-ed-up]::after{content:attr(data-ed-up);position:absolute;inset:0;display:flex;align-items:center;justify-content:center;background:rgba(255,255,255,.75);color:#1e3a8a;font:600 13px system-ui}
.ed-editing{outline:2px solid #2563eb!important;outline-offset:4px;cursor:text!important;caret-color:#2563eb;min-width:1ch}
.ed-editing:empty::before{content:attr(data-ed-phtext);opacity:.45}
#ed-credit{position:relative;user-select:none}
#ed-credit::after{content:attr(data-ed-label);position:absolute;inset-inline-end:8px;top:50%;transform:translateY(-50%);font:600 11px/1 system-ui,sans-serif;
  background:#f1f5f9;color:#475569;border:1px solid #cbd5e1;border-radius:99px;padding:4px 8px}
#ed-credit a{pointer-events:none}
#ed-hdr[data-ed-auto]{outline:1.5px dashed #94a3b8;outline-offset:-3px}
#ed-empty{min-height:360px}
.ed-ph.ed-poster{position:relative;overflow:hidden;aspect-ratio:16/9;padding:0;border-style:solid;background:#0f172a}
.ed-ph.ed-poster img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.ed-ph.ed-poster::before{position:relative;z-index:1;background:rgba(15,23,42,.75);color:#fff;padding:6px 12px;border-radius:99px}
[data-ed-sample]{position:relative}
[data-ed-sample]::after{content:attr(data-ed-sample);position:absolute;top:10px;inset-inline-start:10px;z-index:3;pointer-events:none;
  background:rgba(15,23,42,.8);color:#fff;font:600 12px/1.2 system-ui,"Segoe UI",Tahoma,sans-serif;padding:6px 10px;border-radius:99px;white-space:nowrap}
.ed-sample-tag{position:absolute;top:12px;inset-inline-end:12px;z-index:5;pointer-events:none;background:rgba(15,23,42,.8);color:#fff;
  font:600 12px/1.2 system-ui,"Segoe UI",Tahoma,sans-serif;padding:6px 10px;border-radius:99px;white-space:nowrap}
`;

type Rect = { x: number; y: number; w: number; h: number };
const ID_CLASS = /^i-([a-z0-9]{1,12})$/;

interface Editing {
  id: string;
  el: HTMLElement;
  rich: boolean;
  field: string;
  lang: string;
  timer: ReturnType<typeof setTimeout> | null;
  multiline: boolean;
}

class Engine implements DropProvider {
  frame: HTMLIFrameElement | null = null;
  doc: Document | null = null;
  win: Window | null = null;
  scale = 1;
  private cache = new WeakMap<Node, string>();
  private cacheKey = "";
  private lastData: unknown = null;
  private htmlOf = new Map<string, string>();
  private elOfSection = new Map<string, Element>();
  private css = "";
  private known = new Set<string>();
  private forest: Forest = { sections: [] };
  hover: string | null = null;
  editing: Editing | null = null;
  private drop: DropHit | null = null;
  private raf = 0;
  /** Things the editor page listens to (toolbar placement, menus, hover "+"). */
  onChange: () => void = () => {};
  onMenu: (x: number, y: number, id: string | null) => void = () => {};
  onDouble: (id: string) => void = () => {};
  private unregister: (() => void) | null = null;
  private ro: ResizeObserver | null = null;

  mount(frame: HTMLIFrameElement): void {
    this.frame = frame;
    const doc = frame.contentDocument!;
    doc.open();
    doc.write(`<!doctype html><html><head><meta charset="utf-8"><style id="ed-site"></style><style id="ed-css">${CANVAS_CSS}</style></head>` +
      `<body class="ed-canvas"><div id="ed-root"><div id="ed-hdr"></div><main id="main"></main><div id="ed-ftr"></div><div id="ed-credit"></div></div><div id="ed-ov"></div></body></html>`);
    doc.close();
    this.doc = doc;
    this.win = frame.contentWindow;
    this.cacheKey = "";
    this.htmlOf.clear();
    this.elOfSection.clear();
    this.css = "";
    this.listen();
    this.unregister?.();
    this.unregister = registerDrop(this);
    this.ro?.disconnect();
    this.ro = new ResizeObserver(() => this.paint());
    this.ro.observe(doc.body);
    this.render();
  }

  unmount(): void {
    this.unregister?.();
    this.unregister = null;
    this.ro?.disconnect();
    this.frame = null;
    this.doc = null;
    this.win = null;
  }

  // ---------------------------------------------------------------------------------------------- render
  render(): void {
    const doc = this.doc;
    const s = getState();
    const b = s.bundle;
    const page = currentPage(s);
    if (!doc || !b || !page) return;
    const home = homePage(s);
    const cur = s.working[page.id];
    if (!cur) return;
    const forest = forestOf(s);
    this.forest = forest;
    this.known = new Set(flatten(forest).map((x) => x.node.id));
    // Other pages: only their slug and title matter here (links); the home page is complete (its header, footer and
    // booking section are used by every page).
    const pages = b.pages.map((p) => ({
      slug: p.slug, kind: p.kind, title: p.title,
      draft: p.id === page.id ? cur : p.id === home?.id ? s.working[p.id] : ({ schema: 2, sections: [] } as PageDraftV2),
    }));
    const bookers = cur.sections.filter((x) => JSON.stringify(x).match(/"type":"(booking|form)"/)).map((x) => x.id);
    const key = JSON.stringify([page.id, page.kind, s.lang, b.site.theme, b.site.settings, b.site.default_lang, b.site.extra_langs,
      b.pages.map((p) => [p.slug, p.title]), cur.page ?? null, cur.sections[0]?.id ?? null, bookers, b.page_codes]);
    if (key !== this.cacheKey || b.data !== this.lastData) {
      this.cache = new WeakMap();
      this.cacheKey = key;
      this.lastData = b.data;
    }
    const only = new Set(cur.sections.filter((x) => !this.cache.has(x)).map((x) => x.id));
    let out;
    try {
      out = editorCanvas(b.site, pages, b.data, page.slug, s.lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain, media: mediaSizes(b.media) }, only);
    } catch (e) {
      console.error("canvas render", e);
      return;
    }
    for (const x of out.sections) {
      const node = cur.sections.find((n) => n.id === x.id);
      if (node && x.html !== undefined) this.cache.set(node, x.html ?? `<section class="sc i-${node.id}"><div class="in"></div></section>`);
    }
    // Stylesheet: hidden nodes stay visible (dimmed) in the editor, so `display:none` of `hide` is not applied here.
    const css = out.css.replace(/display:none!important/g, "--ed-hide:1");
    if (css !== this.css) {
      doc.getElementById("ed-site")!.textContent = css;
      this.css = css;
    }
    doc.documentElement.lang = out.lang;
    doc.documentElement.dir = out.dir;
    doc.body.className = `${out.bodyClass} ed-canvas`;
    const editingTop = this.editing ? this.topId(this.editing.id) : null;
    // Header / footer (global blocks, from the home page).
    const hdr = doc.getElementById("ed-hdr")!, ftr = doc.getElementById("ed-ftr")!;
    if (editingTop !== forest.header?.id) this.setHtml(hdr, out.header ?? "");
    if (out.headerAuto) hdr.setAttribute("data-ed-auto", "");
    else hdr.removeAttribute("data-ed-auto");
    if (editingTop !== forest.footer?.id) this.setHtml(ftr, out.footer ?? "");
    const credit = doc.getElementById("ed-credit")!;
    this.setHtml(credit, out.credit);
    credit.setAttribute("data-ed-label", "🔒 " + T().credit);
    credit.title = T().creditTip;
    // Sections: keep the elements whose html did not change; never touch the one being edited in place.
    const main = doc.getElementById("main")!;
    const els: Element[] = [];
    for (const n of cur.sections) {
      const html = this.cache.get(n) ?? "";
      let el = this.elOfSection.get(n.id);
      if (n.id === editingTop && el) {
        els.push(el);
        continue;
      }
      if (!el || this.htmlOf.get(n.id) !== html) {
        const tpl = doc.createElement("template");
        tpl.innerHTML = html;
        el = tpl.content.firstElementChild ?? doc.createElement("section");
        this.elOfSection.set(n.id, el);
        this.htmlOf.set(n.id, html);
      }
      els.push(el);
    }
    const same = main.children.length === els.length && els.every((e, i) => main.children[i] === e);
    if (!same) main.replaceChildren(...els);
    if (!cur.sections.length) {
      const empty = doc.createElement("div");
      empty.id = "ed-empty";
      main.replaceChildren(empty);
    }
    for (const id of [...this.elOfSection.keys()]) if (!cur.sections.some((n) => n.id === id)) {
      this.elOfSection.delete(id);
      this.htmlOf.delete(id);
    }
    this.decorate();
    this.paint();
  }

  private setHtml(el: Element, html: string): void {
    if (el.getAttribute("data-ed-src") === html) return;
    el.innerHTML = html;
    el.setAttribute("data-ed-src", html);
  }

  /** Placeholder labels, hidden marks, upload marks. */
  private decorate(): void {
    const doc = this.doc!;
    const t = T();
    const s = getState();
    const bp = canvasBp();
    for (const el of doc.querySelectorAll<HTMLElement>("[data-ed-ph]")) {
      const type = el.dataset.edPh!;
      const label = type === "image" ? t.phImage : type === "code" ? t.phCode : type === "spacer" ? "" :
        ["heading", "text", "button", "buttons", "quote", "list", "badge", "eyebrow"].includes(type) ? `${typeLabel(type, s.ui)} · ${t.phText}` :
        // Spec 030: only clinic widgets wait for clinic data; a video, a map, a countdown… wait for the owner.
        NODES[type]?.kind === "widget" ? `${typeLabel(type, s.ui)} · ${t.phData}` : `${typeLabel(type, s.ui)} · ${t.phFill}`;
      el.setAttribute("data-ed-label", label);
    }
    for (const el of doc.querySelectorAll<HTMLElement>(".cl:empty")) el.setAttribute("data-ed-empty", t.dropHere);
    // Platform sample pictures (src/samples.ts): «replace this picture» on the picture, the logo strip or the section.
    const hint = TC().sampleHint;
    for (const el of doc.querySelectorAll("[data-ed-sample]")) el.removeAttribute("data-ed-sample");
    for (const el of doc.querySelectorAll(".ed-sample-tag")) el.remove();
    for (const img of doc.querySelectorAll<HTMLImageElement>('img[src^="/_lib/samples/"]')) {
      const box = img.closest<HTMLElement>(".e-image, .e-card, .e-logos, .ed-poster");
      if (box && !box.closest("[data-ed-sample]")) box.setAttribute("data-ed-sample", hint);
    }
    for (const { node } of flatten(this.forest)) {
      if (!JSON.stringify(node.style ?? {}).includes('"img":"/_lib/samples/')) continue;
      const el = this.elOf(node.id);
      if (!el || el.querySelector(":scope > .ed-sample-tag")) continue;
      const tag = doc.createElement("span");
      tag.className = "ed-sample-tag";
      tag.textContent = hint;
      el.appendChild(tag);
    }
    for (const el of doc.querySelectorAll("[data-ed-hidden]")) el.removeAttribute("data-ed-hidden");
    for (const el of doc.querySelectorAll("[data-ed-up]")) el.removeAttribute("data-ed-up");
    for (const { node } of flatten(this.forest)) {
      if (node.style && effective(node.style, bp).hide === true) this.elOf(node.id)?.setAttribute("data-ed-hidden", "");
      if (s.uploading[node.id]) this.elOf(node.id)?.setAttribute("data-ed-up", t.uploading);
    }
  }

  // ---------------------------------------------------------------------------------------------- geometry
  elOf(id: string): HTMLElement | null {
    return this.doc?.querySelector<HTMLElement>(`.i-${CSS.escape(id)}`) ?? null;
  }

  private docRect(el: Element): Rect {
    const r = el.getBoundingClientRect();
    const w = this.win!;
    return { x: r.left + w.scrollX, y: r.top + w.scrollY, w: r.width, h: r.height };
  }

  /** Scrolls the canvas (only the canvas, never the editor page) so the node is in view. */
  reveal(id: string, smooth = true): void {
    const el = this.elOf(id);
    if (!el || !this.win) return;
    const r = el.getBoundingClientRect();
    const vh = this.win.innerHeight;
    if (r.top >= 0 && r.bottom <= vh) return;
    this.win.scrollTo({ top: this.win.scrollY + r.top - Math.max(40, (vh - Math.min(r.height, vh)) / 2), behavior: smooth ? "smooth" : "auto" });
  }

  /** A node's box in the editor page's client coordinates (for the toolbar and menus). */
  rectOf(id: string): DOMRect | null {
    const el = this.elOf(id);
    if (!el || !this.frame) return null;
    const f = this.frame.getBoundingClientRect();
    const r = el.getBoundingClientRect();
    return new DOMRect(f.left + r.left * this.scale, f.top + r.top * this.scale, r.width * this.scale, r.height * this.scale);
  }

  frameRect(): DOMRect | null {
    return this.frame?.getBoundingClientRect() ?? null;
  }

  private idOfEl(el: Element | null): string | null {
    for (let e = el; e; e = e.parentElement) {
      for (const c of e.classList) {
        const m = ID_CLASS.exec(c);
        if (m && this.known.has(m[1])) return m[1];
      }
    }
    return null;
  }

  private topId(id: string): string | null {
    const r = find(this.forest, id);
    return r ? (r.path[0] ?? r.node).id : null;
  }

  // ---------------------------------------------------------------------------------------------- overlay
  paint(): void {
    cancelAnimationFrame(this.raf);
    this.raf = requestAnimationFrame(() => {
      this.drawOverlay();
      this.onChange();
    });
  }

  private drawOverlay(): void {
    const doc = this.doc;
    if (!doc) return;
    const ov = doc.getElementById("ed-ov")!;
    const s = getState();
    const t = T();
    const parts: string[] = [];
    const box = (r: Rect, cls: string, extra = "") =>
      parts.push(`<div class="${cls}" style="left:${r.x}px;top:${r.y}px;width:${r.w}px;height:${r.h}px"${extra}></div>`);
    const dragging = !!dragView();
    if (this.hover && !s.selected.includes(this.hover) && !dragging && !this.editing) {
      const el = this.elOf(this.hover);
      const n = find(this.forest, this.hover)?.node;
      if (el && n) {
        const r = this.docRect(el);
        box(r, `ov-hover k-${kindOf(n.type)}`);
        const g = find(this.forest, this.hover)!.where !== "sections";
        parts.push(`<div class="ov-chip${g ? " g" : ""}" style="left:${r.x}px;top:${r.y}px">${esc(typeLabel(n.type, s.ui) + (g ? " · " + (find(this.forest, this.hover)!.where === "header" ? t.globalHeader : t.globalFooter) : ""))}</div>`);
      }
    }
    if (!dragging) {
      for (const id of s.selected) {
        const el = this.elOf(id);
        const n = find(this.forest, id)?.node;
        if (!el || !n) continue;
        const r = this.docRect(el);
        box(r, `ov-sel k-${kindOf(n.type)}`);
        if (el.hasAttribute("data-ed-hidden")) parts.push(`<div class="ov-hid" style="left:${r.x + r.w}px;top:${r.y}px;transform:translate(-100%,-100%)">${esc(fill(t.hiddenOn, { bp: t[canvasBp()] }))}</div>`);
      }
    }
    // Validation errors on their nodes.
    const page = currentPage(s);
    const home = homePage(s);
    if (page) {
      const marks = new Map<string, number>();
      for (const [id, e] of errorsByNode(s.working[page.id], s.errors[page.id])) marks.set(id, e.length);
      if (home && home.id !== page.id) {
        for (const [id, e] of errorsByNode(s.working[home.id], (s.errors[home.id] ?? []).filter((x) => /^(header|footer)/.test(x.path)))) marks.set(id, e.length);
      }
      let k = 0;
      for (const [id, n] of marks) {
        if (k++ > 40) break;
        const el = this.elOf(id);
        if (!el) continue;
        const r = this.docRect(el);
        box(r, "ov-err");
        parts.push(`<div class="ov-errdot" style="left:${r.x}px;top:${r.y}px">${n}</div>`);
      }
    }
    if (this.drop?.line) {
      const l = this.drop.line;
      box(l, "ov-line" + (l.h > l.w ? " v" : ""));
    }
    if (this.drop?.zone) box(this.drop.zone, "ov-zone");
    ov.innerHTML = parts.join("");
  }

  // ---------------------------------------------------------------------------------------------- events
  private listen(): void {
    const doc = this.doc!;
    const win = this.win!;
    doc.addEventListener("mousemove", (e) => {
      if (dragView()) return;
      const id = this.idOfEl(e.target as Element);
      if (id !== this.hover) {
        this.hover = id;
        this.paint();
      }
    });
    doc.addEventListener("mouseleave", () => {
      this.hover = null;
      this.paint();
    });
    // Nothing on the canvas navigates, submits or opens: it is the page being edited.
    doc.addEventListener("click", (e) => {
      if (this.editing && this.editing.el.contains(e.target as globalThis.Node)) {
        e.preventDefault();
        return;
      }
      e.preventDefault();
    }, true);
    doc.addEventListener("submit", (e) => e.preventDefault(), true);
    doc.addEventListener("pointerdown", (e) => {
      if (this.editing?.el.contains(e.target as globalThis.Node)) return;
      if (this.editing) this.endEdit(true);
      if (e.button !== 0) return;
      e.preventDefault();
      // Fix round 2: «ده عرضي — عدّل الأرقام» on a template offer makes its numbers the owner's (they publish) and selects it.
      const own = (e.target as Element).closest?.("[data-ed-own]")?.getAttribute("data-ed-own");
      if (own) {
        setNodeProps(own, { offer_example: undefined, example: undefined });
        select(own);
        toast(getState().ui === "en" ? "The offer is yours now — edit its numbers in the panel" : "العرض بقى بتاعك — عدّل أرقامه من اللوحة", "ok");
        return;
      }
      (this.frame?.ownerDocument.activeElement as HTMLElement | null)?.blur?.();
      const id = this.idOfEl(e.target as Element);
      if (!id) {
        select(null);
        return;
      }
      const s = getState();
      if (e.shiftKey || e.metaKey || e.ctrlKey) return select(id, true);
      const wasSelected = s.selected.length === 1 && s.selected[0] === id;
      select(id);
      // Dragging a selected node moves it (after 5 px); a plain click only selects.
      if (wasSelected || kindOf(find(this.forest, id)?.node.type ?? "") === "item") this.startNodeDrag(e, id);
    });
    doc.addEventListener("dblclick", (e) => {
      const id = this.idOfEl(e.target as Element);
      if (!id) return;
      e.preventDefault();
      const n = find(this.forest, id)?.node;
      const part = (e.target as Element).closest?.("[data-ed-f]")?.getAttribute("data-ed-f");
      if (n && INLINE_TYPES.has(n.type)) this.startEdit(id);
      else if (n && PART_TYPES.has(n.type) && part) this.startEdit(id, part);
      else this.onDouble(id);
    });
    doc.addEventListener("contextmenu", (e) => {
      e.preventDefault();
      if (this.editing) return;
      const id = this.idOfEl(e.target as Element);
      if (id && !getState().selected.includes(id)) select(id);
      const f = this.frame!.getBoundingClientRect();
      this.onMenu(f.left + e.clientX * this.scale, f.top + e.clientY * this.scale, id);
    });
    win.addEventListener("scroll", () => this.onChange(), { passive: true });
    // Keys typed while the frame has focus go to the editor's shortcuts (except while typing in place).
    doc.addEventListener("keydown", (e) => {
      if (this.editing) {
        if (e.key === "Escape") {
          e.preventDefault();
          this.endEdit(true);
        } else if (e.key === "Enter" && !this.editing.multiline && !e.shiftKey) {
          e.preventDefault();
          this.endEdit(true);
        }
        return;
      }
      window.dispatchEvent(new KeyboardEvent("keydown", e));
    });
    // Pictures from the computer: dropped on an image (replaced) or anywhere (a new image element).
    doc.addEventListener("dragover", (e) => {
      if (!e.dataTransfer?.types.includes("Files")) return;
      e.preventDefault();
      e.dataTransfer.dropEffect = "copy";
      this.show(this.fileHit(e.clientX, e.clientY));
    });
    doc.addEventListener("dragleave", (e) => {
      if (e.relatedTarget === null) this.show(null);
    });
    doc.addEventListener("drop", (e) => {
      if (!e.dataTransfer?.types.includes("Files")) return;
      // Never let the web view open a dropped file in place of the editor.
      e.preventDefault();
      if (dropHasNoFiles(e.dataTransfer)) {
        // This web view does not hand dropped files to the page: the Upload button works everywhere.
        this.show(null);
        toast(TC().dropNoFiles, "warn");
        return;
      }
      const hit = this.fileHit(e.clientX, e.clientY);
      this.show(null);
      const files = [...e.dataTransfer.files].filter((f) => /^image\//.test(f.type)).slice(0, 8);
      const onto = hit && (hit as DropHit & { onto?: string }).onto ? (hit as DropHit & { onto?: string }).onto! : null;
      void (async () => {
        let t: Target | null = hit?.target ?? null;
        for (const [i, f] of files.entries()) {
          await dropImageFile(f, t, i === 0 ? onto : null);
          if (t) t = { ...t, index: t.index + 1 };
        }
      })();
    });
  }

  private startNodeDrag(e: PointerEvent, id: string): void {
    const r = find(this.forest, id);
    if (!r || (!r.parent && r.where !== "sections")) return;
    const f = this.frame!.getBoundingClientRect();
    const ev = { clientX: f.left + e.clientX * this.scale, clientY: f.top + e.clientY * this.scale };
    // Pointer events inside the frame are re-sent to the editor page's drag session.
    const doc = this.doc!;
    const fwd = (type: string) => (x: PointerEvent) => {
      const fr = this.frame!.getBoundingClientRect();
      window.dispatchEvent(new PointerEvent(type, { clientX: fr.left + x.clientX * this.scale, clientY: fr.top + x.clientY * this.scale, bubbles: true }));
    };
    const mv = fwd("pointermove"), upf = fwd("pointerup");
    const up = (x: PointerEvent) => {
      upf(x);
      doc.removeEventListener("pointermove", mv);
      doc.removeEventListener("pointerup", up);
    };
    doc.addEventListener("pointermove", mv);
    doc.addEventListener("pointerup", up);
    beginDrag(ev, { kind: "node", id, label: typeLabel(r.node.type, getState().ui), icon: r.node.type });
  }

  // ---------------------------------------------------------------------------------------------- drop targets
  /** DropProvider: client coordinates of the editor page → a target inside the canvas. */
  hit(cx: number, cy: number, kind: Kind, src: DragSource): DropHit | null {
    const f = this.frame?.getBoundingClientRect();
    if (!f || !this.doc) return null;
    if (cx < f.left || cx > f.right || cy < f.top || cy > f.bottom) return null;
    const h = this.targetAt((cx - f.left) / this.scale, (cy - f.top) / this.scale, kind);
    // A node is never dropped into itself.
    if (h && src.kind === "node" && h.target.parent !== ROOT) {
      const self = find(this.forest, src.id)?.node;
      const inside = (n: Node | undefined): boolean => !!n && (n.id === h.target.parent || (n.children ?? []).some(inside));
      if (inside(self)) return null;
    }
    return h;
  }

  show(h: DropHit | null): void {
    this.drop = h;
    this.paint();
  }

  /** DropProvider: near the frame's top or bottom edge the canvas scrolls, faster the closer the pointer (called every
   * frame by the drag loop, so holding still keeps scrolling). */
  edge(cx: number, cy: number): boolean {
    const f = this.frame?.getBoundingClientRect();
    if (!f || !this.win || cx < f.left - 40 || cx > f.right + 40) return false;
    const zone = Math.min(90, f.height / 4);
    const k = cy < f.top + zone && cy > f.top - 80 ? -(f.top + zone - cy) / zone : cy > f.bottom - zone && cy < f.bottom + 80 ? (cy - (f.bottom - zone)) / zone : 0;
    if (!k) return false;
    const before = this.win.scrollY;
    this.win.scrollBy(0, Math.sign(k) * Math.round(4 + 26 * Math.min(1, Math.abs(k)) ** 2));
    return this.win.scrollY !== before;
  }

  /** The stage around the frame (grey area, the floating toolbars, the drag shield). */
  stageRect(): DOMRect | null {
    return this.frame?.closest(".ed-stage")?.getBoundingClientRect() ?? null;
  }

  /** Scrolls the canvas page by a wheel's delta (as a wheel over the frame itself would). */
  scrollBy(dx: number, dy: number): void {
    this.win?.scrollBy({ left: dx, top: dy, behavior: "instant" as ScrollBehavior });
  }

  /** DropProvider: the wheel during a drag over the stage scrolls the canvas. */
  wheel(x: number, y: number, dx: number, dy: number): boolean {
    const r = this.stageRect();
    if (!r || !this.win || x < r.left || x > r.right || y < r.top || y > r.bottom) return false;
    this.scrollBy(dx, dy);
    return true;
  }

  private fileHit(x: number, y: number): (DropHit & { onto?: string }) | null {
    const el = this.doc!.elementFromPoint(x, y);
    const id = this.idOfEl(el);
    const n = id ? find(this.forest, id)?.node : null;
    if (n && n.type === "image" && id) {
      const r = this.docRect(this.elOf(id)!);
      return { target: { parent: ROOT, index: 0 }, zone: r, onto: id };
    }
    return this.targetAt(x, y, "item");
  }

  /** Frame-viewport coordinates → where a node of `kind` goes, with its indicator. */
  targetAt(x: number, y: number, kind: Kind): DropHit | null {
    const doc = this.doc!;
    const f = this.forest;
    const dir = doc.documentElement.dir === "rtl" ? "rtl" : "ltr";
    const el = doc.elementFromPoint(x, y);
    const py = y + this.win!.scrollY;
    const px = x + this.win!.scrollX;
    const id = this.idOfEl(el);
    const vlist = (parent: string, kids: Node[], container: Rect): DropHit => {
      // A vertical list: the insertion line goes between the children the pointer is between.
      const rects = kids.map((k) => this.elOf(k.id)).map((e) => (e ? this.docRect(e) : null));
      let i = 0;
      for (; i < kids.length; i++) {
        const r = rects[i];
        if (r && py < r.y + r.h / 2) break;
      }
      if (!kids.length) return { target: { parent, index: 0 }, zone: container };
      const before = rects[i - 1], after = rects[i];
      const ly = after && before ? (before.y + before.h + after.y) / 2 : after ? after.y : before ? before.y + before.h : container.y;
      const ref = after ?? before ?? container;
      return { target: { parent, index: i }, line: { x: ref.x, y: ly - 2, w: ref.w, h: 4 } };
    };
    const sectionsHit = (): DropHit => {
      const main = doc.getElementById("main")!;
      const mr = this.docRect(main);
      // Over the header: the top of the page; over the footer or below: the end.
      const top = id ? find(f, id) : null;
      if (top?.where === "header") return vlist(ROOT, f.sections.slice(0, 1), mr);
      if (top?.where === "footer" || py > mr.y + mr.h) {
        const last = f.sections[f.sections.length - 1];
        const lr = last ? this.elOf(last.id) : null;
        const r = lr ? this.docRect(lr) : mr;
        return { target: { parent: ROOT, index: f.sections.length }, line: { x: r.x, y: r.y + r.h - 2, w: r.w, h: 4 } };
      }
      if (!f.sections.length) return { target: { parent: ROOT, index: 0 }, zone: mr };
      return vlist(ROOT, f.sections, mr);
    };
    if (!id) return sectionsHit();
    const r = find(f, id)!;
    // Close to a section's top or bottom edge: a new section there (the page's own gap between sections).
    const topNode = r.path[0] ?? r.node;
    if (r.where === "sections" && kind !== "section" && ![...r.path, r.node].some((x) => x.type === "row")) {
      const te = this.elOf(topNode.id);
      if (te) {
        const tr = this.docRect(te);
        const edge = Math.min(18, tr.h / 6);
        const i = f.sections.findIndex((x) => x.id === topNode.id);
        if (py - tr.y < edge) return { target: { parent: ROOT, index: i }, line: { x: tr.x, y: tr.y - 3, w: tr.w, h: 6 } };
        if (tr.y + tr.h - py < edge) return { target: { parent: ROOT, index: i + 1 }, line: { x: tr.x, y: tr.y + tr.h - 3, w: tr.w, h: 6 } };
      }
    }
    const chain = [...r.path, r.node];
    const ofKind = (k: Kind) => [...chain].reverse().find((n) => kindOf(n.type) === k) ?? null;
    if (kind === "section") return sectionsHit();
    const sec = ofKind("section")!;
    if (kind === "row") return vlist(sec.id, sec.children ?? [], this.docRect(this.elOf(sec.id)!));
    if (kind === "column") {
      const row = ofKind("row");
      if (!row) return null;
      const cols = row.children ?? [];
      const rects = cols.map((c) => this.docRect(this.elOf(c.id)!));
      let i = 0;
      for (; i < cols.length; i++) {
        const c = rects[i];
        const mid = c.x + c.w / 2;
        if (dir === "rtl" ? px > mid : px < mid) break;
      }
      const ref = rects[Math.min(i, rects.length - 1)];
      const lx = i < rects.length ? (dir === "rtl" ? ref.x + ref.w : ref.x) : (dir === "rtl" ? ref.x : ref.x + ref.w);
      return { target: { parent: row.id, index: i }, line: { x: lx - 2, y: ref.y, w: 4, h: ref.h } };
    }
    // An element or widget: into the column under the pointer; in a section's padding, a new row there.
    let col = ofKind("column");
    if (!col) {
      const row = ofKind("row");
      if (row) {
        // Between columns: the nearest column.
        let best: Node | null = null, dist = Infinity;
        for (const c of row.children ?? []) {
          const cr = this.docRect(this.elOf(c.id)!);
          const d = px < cr.x ? cr.x - px : px > cr.x + cr.w ? px - cr.x - cr.w : 0;
          if (d < dist) {
            dist = d;
            best = c;
          }
        }
        col = best;
      }
    }
    if (!col) return vlist(sec.id, sec.children ?? [], this.docRect(this.elOf(sec.id)!));
    const ce = this.elOf(col.id);
    if (!ce) return null;
    return vlist(col.id, col.children ?? [], this.docRect(ce));
  }

  // ---------------------------------------------------------------------------------------------- inline editing
  /** Edits a node's text in place; `part` is a prop path of a card / list / FAQ / tabs text (`items.2.title`). */
  startEdit(id: string, part?: string): void {
    if (this.editing) this.endEdit(true);
    const n = find(this.forest, id)?.node;
    const el = this.elOf(id);
    const s = getState();
    if (!n || !el || !(INLINE_TYPES.has(n.type) || (part && PART_TYPES.has(n.type)))) return;
    let target: HTMLElement | null = el;
    let field = "text", rich = false, multiline = false;
    if (part) {
      target = el.querySelector<HTMLElement>(`[data-ed-f="${CSS.escape(part)}"]`);
      field = part;
      rich = RICH_PARTS.test(part);
      multiline = rich;
      // A closed FAQ answer opens while it is edited.
      target?.closest("details")?.setAttribute("open", "");
    } else if (n.type === "text") {
      rich = true;
      multiline = true;
    } else if (n.type === "quote") {
      target = el.querySelector("blockquote") ?? el;
      multiline = true;
    } else if (n.type === "button") {
      target = el.querySelector<HTMLElement>(".btn span:last-child");
      field = "label";
    } else if (n.type === "badge" || n.type === "eyebrow") {
      target = el.querySelector<HTMLElement>("span:last-child") ?? el;
    }
    if (el.classList.contains("ed-ph")) target = el;
    if (!target) return;
    const map = (getPath(n.props, field) ?? {}) as Record<string, string>;
    const own = typeof map[s.lang] === "string" ? map[s.lang] : "";
    const def = s.bundle!.site.default_lang;
    if (rich) target.innerHTML = richForEdit(own);
    else target.textContent = own;
    // Shown while the text is empty: the default language's text (another language), else "write here…".
    target.setAttribute("data-ed-phtext", (s.lang !== def ? i18nText(map, def, def) : "") || T().phText);
    target.contentEditable = rich ? "true" : "plaintext-only";
    if (target.contentEditable !== (rich ? "true" : "plaintext-only")) target.contentEditable = "true";
    target.classList.add("ed-editing");
    target.spellcheck = true;
    this.editing = { id, el: target, rich, field, lang: s.lang, timer: null, multiline };
    setState({ editing: id, selected: [id] });
    target.focus();
    const sel = this.win!.getSelection();
    const range = this.doc!.createRange();
    range.selectNodeContents(target);
    if (rich) range.collapse(false);
    sel?.removeAllRanges();
    sel?.addRange(range);
    target.addEventListener("input", this.onInput);
    target.addEventListener("paste", this.onPaste);
    this.paint();
  }

  private onInput = () => {
    const e = this.editing;
    if (!e) return;
    if (e.timer) clearTimeout(e.timer);
    e.timer = setTimeout(() => this.commit(), 350);
  };

  /** Pasted text arrives as plain text (no foreign markup in the page). */
  private onPaste = (ev: ClipboardEvent) => {
    ev.preventDefault();
    const text = ev.clipboardData?.getData("text/plain") ?? "";
    this.doc!.execCommand("insertText", false, text);
  };

  private commit(): void {
    const e = this.editing;
    if (!e) return;
    if (e.timer) clearTimeout(e.timer);
    e.timer = null;
    const n = find(forestOf(), e.id)?.node;
    if (!n) return;
    const value = e.rich ? htmlToRich(e.el) : plainOf(e.el.textContent);
    const map = { ...((getPath(n.props, e.field) ?? {}) as Record<string, string>) };
    if ((map[e.lang] ?? "") === value) return;
    if (value) map[e.lang] = value;
    else delete map[e.lang];
    const next = Object.keys(map).length ? map : undefined;
    const top = e.field.split(".")[0];
    setNodeProps(e.id, { [top]: e.field === top ? next : setPath(n.props?.[top], e.field.split(".").slice(1), next) }, `inline:${e.id}:${e.field}`);
  }

  endEdit(commit: boolean): void {
    const e = this.editing;
    if (!e) return;
    if (commit) this.commit();
    e.el.removeEventListener("input", this.onInput);
    e.el.removeEventListener("paste", this.onPaste);
    e.el.removeAttribute("contenteditable");
    e.el.classList.remove("ed-editing");
    this.editing = null;
    // The section is rendered again from the tree (drops whatever the browser left in the DOM).
    const top = this.topId(e.id);
    if (top) this.htmlOf.delete(top);
    setState({ editing: null });
    this.render();
  }

  /** The selection inside the text being edited, to put back after a question in the editor took the focus. */
  selectionRange(): Range | null {
    const sel = this.win?.getSelection();
    return this.editing && sel && sel.rangeCount ? sel.getRangeAt(0).cloneRange() : null;
  }

  /** Rich text commands of the floating text toolbar (`range`: the selection to act on, from selectionRange). */
  exec(cmd: string, value?: string, range?: Range | null): void {
    const e = this.editing;
    if (!e || !this.doc) return;
    e.el.focus();
    if (range && e.el.contains(range.commonAncestorContainer)) {
      const sel = this.win!.getSelection();
      sel?.removeAllRanges();
      sel?.addRange(range);
    }
    if (cmd === "color") {
      const sel = this.win!.getSelection();
      if (!sel || sel.isCollapsed || !value) return;
      const range = sel.getRangeAt(0);
      if (!e.el.contains(range.commonAncestorContainer)) return;
      const span = this.doc.createElement("span");
      span.className = "tc-" + value;
      span.appendChild(range.extractContents());
      range.insertNode(span);
    } else if (cmd === "createLink") {
      if (!value) return;
      this.doc.execCommand("createLink", false, value);
    } else this.doc.execCommand(cmd, false);
    this.onInput();
  }

  /** The canvas language changed or the page was re-rendered from outside: forget cached html. */
  invalidate(): void {
    this.cacheKey = "";
    this.htmlOf.clear();
  }
}

const esc = (s: string) => s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]!);

export const engine = new Engine();
