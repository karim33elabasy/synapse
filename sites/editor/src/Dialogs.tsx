// Dialogs of the editor page: whole-page preview, template picker, "save as my block", the save conflict choice and the
// toast line.

import { useMemo, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { BP_DEVICE, previewPage } from "../../src/index.ts";
import type { Node, PageDraftV2 } from "../../src/index.ts";
import { saveSelectedAsBlock } from "./actions.ts";
import { addPage, load } from "./api.ts";
import { Icon } from "./icons.tsx";
import { currentPage, editDraft, forestOf, getState, loadBundle, setState, toast, undo, useStore, useT } from "./state.ts";
import { setTheme } from "./save.ts";
import { find } from "./tree.ts";
import { mediaSizes } from "./medialib.ts";

/** A page as a self-contained document for a sandboxed frame (no scripts, no CSP meta, styles inline). */
export function previewDoc(b: NonNullable<ReturnType<typeof getState>["bundle"]>, pages: { slug: string; kind: string; title: unknown; draft: unknown }[], slug: string, lang: string): string {
  try {
    const r = previewPage(b.site, pages as never, b.data, slug, lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain, media: mediaSizes(b.media), embedCards: true });
    return r.html.replace(/<meta http-equiv="Content-Security-Policy"[^>]*>/, "")
      .replace(/<link rel="stylesheet"[^>]*>/g, "").replace("</head>", `<style>${r.css.replace(/<\/style/gi, "")}.an{opacity:1!important;transform:none!important}</style></head>`)
      .replace(/<script[^>]*><\/script>/g, "")
      // Custom code runs on the code origin once published; here a grey box stands in (no frame from the editor).
      .replace(/<iframe\b[^>]*src="https:\/\/[^"]*--code\.[^"]*"[^>]*>(?:<\/iframe>)?/g, '<div style="min-height:160px;background:#e2e8f0;border:1px dashed #94a3b8;border-radius:12px"></div>');
  } catch {
    return "";
  }
}

export function Preview() {
  const t = useT();
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const working = useStore((s) => s.working);
  const pageId = useStore((s) => s.pageId);
  const [width, setWidth] = useState<number>(BP_DEVICE.desktop);
  const box = useRef<HTMLDivElement>(null);
  const html = useMemo(() => {
    const page = currentPage();
    if (!page) return "";
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: working[p.id] ?? p.draft }));
    try {
      const r = previewPage(b.site, pages, b.data, page.slug, lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain, media: mediaSizes(b.media), embedCards: true });
      return r.html.replace(/<meta http-equiv="Content-Security-Policy"[^>]*>/, "")
        .replace(/<link rel="stylesheet"[^>]*>/g, "").replace("</head>", `<style>${r.css.replace(/<\/style/gi, "")}.an{opacity:1!important;transform:none!important}</style></head>`)
        .replace(/<script[^>]*><\/script>/g, "")
        // Custom code runs on the code origin once published; here a grey box stands in (no frame from the editor).
        .replace(/<iframe\b[^>]*src="https:\/\/[^"]*--code\.[^"]*"[^>]*>(?:<\/iframe>)?/g, '<div style="min-height:160px;background:#e2e8f0;border:1px dashed #94a3b8;border-radius:12px"></div>');
    } catch {
      return "";
    }
  }, [b, lang, working, pageId]);
  const set = (w: number) => {
    if (box.current) box.current.style.width = w + "px";
    setWidth(w);
  };
  return (
    <div className="ed-preview" role="dialog" aria-modal="true" aria-label={t.preview} onKeyDown={(e) => e.key === "Escape" && setState({ dialog: null })}>
      <div className="ed-preview-bar">
        <div className="ed-seg dark">
          {(["desktop", "tablet", "phone"] as const).map((d) => (
            <button type="button" key={d} className={width === BP_DEVICE[d] ? "on" : ""} onClick={() => set(BP_DEVICE[d])}><Icon n={d} size={16} />{t[d]}</button>
          ))}
        </div>
        <span className="ed-hint">{width}px · {t.resizeHint}</span>
        <button type="button" className="ed-btn" onClick={() => setState({ dialog: null })}><Icon n="close" size={15} />{t.close}</button>
      </div>
      <div className="ed-preview-stage">
        <div className="ed-preview-box" ref={box} style={{ width: BP_DEVICE.desktop }}
          onMouseUp={() => box.current && setWidth(Math.round(box.current.getBoundingClientRect().width))}>
          <iframe title={t.preview} sandbox="allow-same-origin" srcDoc={html} />
        </div>
      </div>
    </div>
  );
}

/** Has this page anything of the owner's on it (any section)? */
const hasContent = (d: PageDraftV2 | undefined) => !!d && d.sections.length > 0;
/** A page keeps one H1: the template's H1 headings become H2 when they go under existing content. */
function demoteH1(n: Node): Node {
  const props = n.type === "heading" && (n.props as Record<string, unknown> | undefined)?.level === "h1" ? { ...n.props, level: "h2" } as Node["props"] : n.props;
  return { ...n, ...(props ? { props } : {}), ...(n.children ? { children: n.children.map(demoteH1) } : {}) };
}

export function Templates() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const [mod, setMod] = useState<typeof import("./PagesPanel.tsx") | null>(null);
  const [tpls, setTpls] = useState<Record<string, { name: Record<string, string>; theme: object; pages: { draft: unknown }[] }> | null>(null);
  const [withTheme, setWithTheme] = useState(true);
  // Fix round: on a page that has content, «استبدل المحتوى الحالي» (default, undoable) or «أضف تحت».
  const [ask, setAsk] = useState<string | null>(null);
  useMemo(() => {
    import("./PagesPanel.tsx").then(setMod);
    import("../../src/templates/index.ts").then((m) => setTpls(m.TEMPLATES as never));
  }, []);
  const close = () => setState({ dialog: null });
  const use = async (key: string, how?: "replace" | "below") => {
    const s = getState();
    const page = currentPage(s)!;
    if (!how && hasContent(s.working[page.id])) return setAsk(key);
    setAsk(null);
    const home = page.slug === "";
    const d = mod!.templateDraft(key, home);
    // A whole-site template brings its menu (links to its own pages): on the home page its header replaces the site's.
    const menu = home && !!d.header && JSON.stringify(d.header).includes('"menu":"custom"');
    const below = how === "below";
    editDraft(page.id, (x) => ({ ...x, sections: below ? [...x.sections, ...d.sections.map(demoteH1)] : d.sections,
      ...(home && d.header && (!x.header || menu) ? { header: d.header } : {}),
      ...(home && !x.footer && d.footer ? { footer: d.footer } : {}), ...(d.page && !x.page ? { page: d.page } : {}) }), undefined);
    if (how === "replace") toast(ui === "en" ? "The page's content was replaced by the template" : "اتبدّل محتوى الصفحة بالقالب", "ok", { label: t.undo, run: undo });
    if (withTheme && tpls) setTheme({ ...(s.bundle!.site.theme ?? {}), ...(tpls[key].theme as object) });
    close();
    if (home && (tpls?.[key]?.pages.length ?? 0) > 1) {
      try {
        const n = await mod!.addTemplatePages(key);
        if (n) toast(t.templatePagesAdded.replace("{n}", String(n)), "ok");
      } catch {
        toast(t.failed, "warn");
      }
    }
  };
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.templates} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className="ed-dialog-card wide">
        <div className="ed-dialog-head"><h2><Icon n="pages" />{t.templateFrom}</h2>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button></div>
        <label className="ed-inline"><input type="checkbox" checked={withTheme} onChange={(e) => setWithTheme(e.target.checked)} /><span>{t.tabTheme}</span></label>
        {ask ? (
          <div className="ed-box ed-pad ed-tpl-ask" role="group" aria-label={ui === "en" ? "This page has content" : "الصفحة فيها محتوى"}>
            <p>{ui === "en" ? "This page already has content. What should the template do?" : "الصفحة دي فيها محتوى. القالب يعمل إيه؟"}</p>
            <div className="ed-row wrap">
              <button type="button" className="ed-btn primary" autoFocus onClick={() => void use(ask, "replace")}>{ui === "en" ? "Replace the current content" : "استبدل المحتوى الحالي"}</button>
              <button type="button" className="ed-btn" onClick={() => void use(ask, "below")}>{ui === "en" ? "Add below it" : "أضف تحت"}</button>
              <button type="button" className="ed-btn ghost" onClick={() => setAsk(null)}>{t.cancel}</button>
            </div>
            <p className="ed-hint small">{ui === "en" ? "Replacing can be undone (Undo)." : "الاستبدال تقدر ترجع فيه بـ«تراجع»."}</p>
          </div>
        ) : null}
        <div className="ed-tpl-grid">
          {!tpls || !mod ? <p className="ed-hint">{t.loading}</p> : Object.entries(tpls).map(([k, x]) => (
            <TemplateCard key={k} name={x.name[ui] ?? k} draft={x.pages[0].draft as PageDraftV2} onUse={() => void use(k)} />
          ))}
        </div>
      </div>
    </div>
  );
}

function TemplateCard({ name, draft, onUse }: { name: string; draft: PageDraftV2; onUse: () => void }) {
  const t = useT();
  const [Thumb, setThumb] = useState<typeof import("./Left.tsx")["Thumb"] | null>(null);
  useMemo(() => { import("./Left.tsx").then((m) => setThumb(() => m.Thumb)); }, []);
  return (
    <div className="ed-tpl">
      <div className="ed-tpl-thumbs">{Thumb ? draft.sections.slice(0, 2).map((s) => <Thumb key={s.id} node={s} height={110} />) : null}</div>
      <div className="ed-card-foot"><strong>{name}</strong><button type="button" className="ed-btn sm primary" onClick={onUse}>{t.add}</button></div>
    </div>
  );
}

export function BlockDialog() {
  const t = useT();
  const sel = useStore((s) => s.selected[0]);
  const n = sel ? find(forestOf(), sel)?.node : null;
  const [name, setName] = useState("");
  const close = () => setState({ dialog: null });
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.saveBlock} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className="ed-dialog-card narrow">
        <div className="ed-dialog-head"><h2><Icon n="save" />{t.saveBlock}</h2></div>
        <label className="ed-f"><span className="ed-f-l">{t.blockName}</span>
          <input className="ed-input" autoFocus value={name} maxLength={60} onChange={(e) => setName(e.target.value)} /></label>
        <div className="ed-row">
          <button type="button" className="ed-btn primary" disabled={!name.trim() || !n} onClick={async () => { if (await saveSelectedAsBlock(name.trim())) close(); }}>{t.save}</button>
          <button type="button" className="ed-btn ghost" onClick={close}>{t.cancel}</button>
        </div>
      </div>
    </div>
  );
}

export function Conflict() {
  const t = useT();
  const [busy, setBusy] = useState(false);
  const reload = async () => {
    setBusy(true);
    const b = await load();
    const s = getState();
    loadBundle(b, b.pages.some((p) => p.id === s.pageId) ? s.pageId : b.pages[0]?.id ?? null);
    setState({ conflict: false, save: "saved" });
    setBusy(false);
  };
  const copy = async () => {
    setBusy(true);
    const s = getState();
    const page = currentPage(s)!;
    const base = (page.slug || "home").slice(0, 30);
    let n = 1;
    while (s.bundle!.pages.some((p) => p.slug === `${base}-copy${n > 1 ? n : ""}`)) n++;
    const d = s.working[page.id];
    const draft: PageDraftV2 = { schema: 2, sections: d.sections, ...(d.page ? { page: d.page } : {}) };
    try {
      const r = await addPage({ site_rev: s.bundle!.site.draft_rev, kind: page.kind === "landing" ? "landing" : "page", slug: `${base}-copy${n > 1 ? n : ""}`, title: page.title, draft });
      const b = await load();
      loadBundle(b, r.id);
      setState({ conflict: false, save: "saved" });
    } catch {
      await reload();
    }
    setBusy(false);
  };
  return (
    <div className="ed-dialog" role="alertdialog" aria-modal="true" aria-label={t.conflictTitle}>
      <div className="ed-dialog-card narrow">
        <h2>{t.conflictTitle}</h2>
        <p>{t.conflictText}</p>
        <div className="ed-row">
          <button type="button" className="ed-btn primary" disabled={busy} onClick={reload}>{t.reload}</button>
          <button type="button" className="ed-btn" disabled={busy} onClick={copy}>{t.saveCopy}</button>
        </div>
      </div>
    </div>
  );
}

export function ToastLine() {
  const toast = useStore((s) => s.toast);
  // On top of every dialog (an undo must stay reachable over the theme picker): rendered at the end of <body>.
  return createPortal(
    <div className={"ed-toast" + (toast ? " on " + toast.kind : "")} role="status" aria-live="polite" dir={document.documentElement.dir || undefined}>
      {toast?.text}
      {toast?.action ? <button type="button" className="ed-toast-act" onClick={() => { const a = toast.action!; setState({ toast: null }); a.run(); }}>{toast.action.label}</button> : null}
    </div>,
    document.body,
  );
}
