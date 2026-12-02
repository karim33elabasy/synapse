// The editor: Puck with our section library, a header with pages, language, look, preview, save state, publish and
// close, and the conflict choice. The canvas iframe gets the site's own stylesheet.

import { ActionBar, createUsePuck, Puck } from "@measured/puck";
import type { ReactNode } from "react";
import { useEffect, useMemo, useState } from "react";
import { previewSections } from "../../src/index.ts";
import { addPage, endSession } from "./api.ts";
import { inHost, onHost, toHost } from "./bridge.ts";
import { buildConfig } from "./config.tsx";
import { fromPuck, toPuck } from "./convert.ts";
import type { PuckData } from "./convert.ts";
import { AiPageDialog, AiSectionDialog } from "./ai.tsx";
import { PagesDialog, reloadBundle, ThemeDialog } from "./dialogs.tsx";
import { SECTION_LABELS, STRINGS } from "./i18n.ts";
import { Preview } from "./preview.tsx";
import { draftChanged, flush, hasUnsaved, typed } from "./save.ts";
import { currentPage, getState, setState, useStore } from "./store.ts";

const VIEWPORTS = [
  { width: 1280, height: "auto" as const, label: "Desktop", icon: "Monitor" as const },
  { width: 820, height: "auto" as const, label: "Tablet", icon: "Tablet" as const },
  { width: 390, height: "auto" as const, label: "Phone", icon: "Smartphone" as const },
];

// Sections hidden on the current screen size stay visible (dimmed) in the canvas so they can still be selected.
const CANVAS_CSS = `body{margin:0}.ed-sec{position:relative}.ed-empty-sec{margin:12px;padding:18px;border:2px dashed #94a3b8;border-radius:10px;color:#475569;font:14px system-ui;text-align:center}
@media (max-width:639.98px){.ed-sec .m-hide{display:block!important;opacity:.35;outline:2px dashed #94a3b8;outline-offset:-6px}}
@media (min-width:640px) and (max-width:1023.98px){.ed-sec .t-hide{display:block!important;opacity:.35;outline:2px dashed #94a3b8;outline-offset:-6px}}
@media (min-width:1024px){.ed-sec .d-hide{display:block!important;opacity:.35;outline:2px dashed #94a3b8;outline-offset:-6px}}
.ed-sec .dock{position:static}`;

function CanvasFrame({ children, document: doc }: { children: ReactNode; document?: Document }) {
  const b = useStore((s) => s.bundle);
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const ui = useStore((s) => s.ui);
  const look = useMemo(() => {
    const page = currentPage();
    if (!b || !page) return null;
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: { v: 1 as const, sections: [] } }));
    return previewSections(b.site, pages, b.data, page.slug, lang, { languages: b.languages });
  }, [b, lang, pageId]);
  useEffect(() => {
    if (!doc || !look) return;
    doc.documentElement.lang = look.lang;
    doc.documentElement.dir = look.dir;
    doc.body.className = look.bodyClass;
    // The host page's dir follows the editor's language; the canvas follows the page's (Arabic text stays RTL).
    doc.body.dir = look.dir;
    doc.body.lang = look.lang;
  }, [doc, look, ui]);
  // Puck keeps the frame's <head> in step with the editor page, so the site's stylesheet lives in the body.
  return <><style id="synapse-site-css">{look ? look.css + CANVAS_CSS : ""}</style>{children}</>;
}

function SaveBadge() {
  const save = useStore((s) => s.save);
  const ui = useStore((s) => s.ui);
  const n = useStore((s) => s.errors.length);
  const t = STRINGS[ui];
  const text = { saved: t.saved, saving: t.saving, failed: t.failed, invalid: `${t.invalid} (${n})`, dirty: t.dirty }[save];
  return (
    <button type="button" className={`ed-save is-${save}`} aria-live="polite" onClick={() => save === "failed" && void flush()}
      disabled={save !== "failed"} title={text}>
      <span className="dot" aria-hidden="true" /><span className="ed-save-t">{text}</span>
    </button>
  );
}

const usePuckSel = createUsePuck();

/** Small line icons (no icon font: the editor CSP allows our own files only). */
function Icon({ d, size = 16 }: { d: string; size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round"
      strokeLinejoin="round" aria-hidden="true"><path d={d} /></svg>
  );
}
const ICONS = {
  desktop: "M3 4h18v12H3zM8 20h8M12 16v4",
  tablet: "M6 2h12v20H6zM11 18h2",
  phone: "M8 2h8v20H8zM11 18h2",
  undo: "M9 14 4 9l5-5M4 9h11a5 5 0 0 1 0 10h-3",
  redo: "M15 14l5-5-5-5M20 9H9a5 5 0 0 0 0 10h3",
  copy: "M8 8h12v12H8zM4 16V4h12",
  trash: "M3 6h18M8 6V4h8v2M6 6l1 14h10l1-14",
  spark: "M12 3l1.8 4.6L18 9.4l-4.2 1.8L12 16l-1.8-4.8L6 9.4l4.2-1.8z",
};

function Viewports() {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const width = usePuckSel((s) => s.appState.ui.viewports.current.width);
  const dispatch = usePuckSel((s) => s.dispatch);
  const set = (w: number) => dispatch({
    type: "setUi",
    ui: (prev) => ({ viewports: { ...prev.viewports, current: { width: w, height: "auto" } } }),
  });
  const names = [t.desktop, t.tablet, t.phone];
  return (
    <div className="ed-seg icons" role="group" aria-label={t.screen}>
      {VIEWPORTS.map((v, i) => (
        <button type="button" key={v.width} className={width === v.width ? "on" : ""} title={names[i]} aria-label={names[i]}
          aria-pressed={width === v.width} onClick={() => set(v.width)}>
          <Icon d={[ICONS.desktop, ICONS.tablet, ICONS.phone][i]} />
        </button>
      ))}
    </div>
  );
}

function UndoRedo() {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const h = usePuckSel((s) => s.history);
  return (
    <div className="ed-seg icons" role="group">
      <button type="button" title={t.undo} aria-label={t.undo} disabled={!h.hasPast} onClick={() => h.back()}><Icon d={ICONS.undo} /></button>
      <button type="button" title={t.redo} aria-label={t.redo} disabled={!h.hasFuture} onClick={() => h.forward()}><Icon d={ICONS.redo} /></button>
    </div>
  );
}

/** One row, never wrapping at 1280 px: page | languages | look · screen · undo | preview · saved | publish · ع/EN · close. */
function TopBar() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const t = STRINGS[ui];
  const [pub, setPub] = useState<string | null>(null);
  useEffect(() => onHost((m) => setPub(m.type === "published" ? t.published : `${t.publishFailed} (${m.code})`)), [t]);
  const close = async () => {
    await flush();
    const saved = !hasUnsaved();
    toHost({ type: "close", saved });
    if (!inHost()) {
      await endSession().catch(() => null);
      setState({ ended: true, notice: t.closeHint });
    }
  };
  return (
    <header className="ed-top">
      <div className="ed-top-g ed-top-site">
        <span className="ed-sitename" title={`${b.site.subdomain}.${b.site.root_domain}`}>{b.site.subdomain}</span>
        <select className="ed-input ed-pagepick" aria-label={t.page} value={pageId ?? ""}
          onChange={async (e) => { await flush(); setState({ pageId: e.target.value }); }}>
          {b.pages.map((p) => <option key={p.id} value={p.id}>{p.slug === "" ? t.home : (p.title[lang] || p.title[b.site.default_lang] || p.slug)}</option>)}
        </select>
        <button type="button" className="ed-btn" onClick={() => setState({ dialog: "pages" })}>{t.pages}</button>
      </div>
      <div className="ed-top-g">
        {b.languages.length > 1 && (
          <div className="ed-seg" role="group" aria-label={t.language}>
            {b.languages.map((l) => (
              <button type="button" key={l.code} lang={l.code} className={lang === l.code ? "on" : ""} aria-pressed={lang === l.code}
                onClick={() => setState({ lang: l.code })}>{l.name}</button>
            ))}
          </div>
        )}
        <button type="button" className="ed-btn" onClick={() => setState({ dialog: "theme" })}>{t.theme}</button>
        <Viewports />
        <UndoRedo />
      </div>
      <div className="ed-top-g ed-top-end">
        <SaveBadge />
        <button type="button" className="ed-btn" onClick={() => setState({ previewOpen: true })}>{t.preview}</button>
        {inHost() && (
          <button type="button" className="ed-btn primary" onClick={async () => { await flush(); setPub(t.publishing); toHost({ type: "publish" }); }}>
            {pub ?? t.publish}
          </button>
        )}
        <button type="button" className="ed-btn ghost" title={t.uiLang} aria-label={t.uiLang}
          onClick={() => setState({ ui: ui === "ar" ? "en" : "ar" })}>{ui === "ar" ? "EN" : "ع"}</button>
        <button type="button" className="ed-btn ghost" onClick={close}>{t.close}</button>
      </div>
    </header>
  );
}

/** The selected section's own bar on the canvas, in the editor's language (Puck's default is English only). */
function SectionBar({ label }: { label?: string }) {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const sel = usePuckSel((s) => s.appState.ui.itemSelector);
  const dispatch = usePuckSel((s) => s.dispatch);
  if (!sel) return null;
  const zone = sel.zone ?? "root:default-zone";
  return (
    <ActionBar label={label}>
      <ActionBar.Group>
        <ActionBar.Action label={t.duplicate} onClick={() => dispatch({ type: "duplicate", sourceIndex: sel.index, sourceZone: zone })}>
          <Icon d={ICONS.copy} />
        </ActionBar.Action>
        <ActionBar.Action label={t.del2} onClick={() => dispatch({ type: "remove", index: sel.index, zone })}>
          <Icon d={ICONS.trash} />
        </ActionBar.Action>
      </ActionBar.Group>
    </ActionBar>
  );
}

/** "Add the Online booking section" when doctors are offered online and this page has none (site_editor_load). */
function BookingHint() {
  const ui = useStore((s) => s.ui);
  const on = useStore((s) => (s.bundle?.online_booking?.doctors ?? 0) > 0);
  const has = usePuckSel((s) => (s.appState.data.content ?? []).some((c) => c.type === "booking" || c.type === "form"));
  return on && !has ? <p className="ed-hint ed-tip" role="note">{STRINGS[ui].bookingHint}</p> : null;
}

function OutlineBox() {
  const ui = useStore((s) => s.ui);
  const n = usePuckSel((s) => s.appState.data.content?.length ?? 0);
  return n ? <Puck.Outline /> : <p className="ed-hint ed-pad">{STRINGS[ui].outlineEmpty}</p>;
}

function FieldsHead() {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const item = usePuckSel((s) => s.selectedItem);
  if (!item) {
    return (
      <div className="ed-panel-head"><h2>{t.pageSettings}</h2><p className="ed-hint">{t.pickSection}</p></div>
    );
  }
  const people = item.type === "testimonials" || item.type === "before_after";
  return (
    <div className="ed-panel-head ed-row-head">
      <h2>{SECTION_LABELS[item.type as string]?.[ui] ?? String(item.type)}</h2>
      {!people && (
        <button type="button" className="ed-btn ed-ai-btn" onClick={() => setState({ dialog: "ai_section" })}>
          <Icon d={ICONS.spark} />{t.aiSection}
        </button>
      )}
    </div>
  );
}

function Stage() {
  const width = usePuckSel((s) => s.appState.ui.viewports.current.width);
  return (
    <div className="ed-stage">
      <div className="ed-frame" style={{ width: `min(${width}px, 100%)` }}><Puck.Preview /></div>
    </div>
  );
}

function Shell() {
  const ui = useStore((s) => s.ui);
  const dialog = useStore((s) => s.dialog);
  const t = STRINGS[ui];
  return (
    <div className="ed-shell" dir={ui === "ar" ? "rtl" : "ltr"} lang={ui}>
      <TopBar />
      <div className="ed-body">
        <aside className="ed-side" aria-label={t.sections}>
          <div className="ed-panel-head"><h2>{t.sections}</h2><p className="ed-hint">{t.sectionsHint}</p><BookingHint />
            <button type="button" className="ed-btn ed-ai-btn" onClick={() => setState({ dialog: "ai_page" })}>
              <Icon d={ICONS.spark} />{t.aiPage}
            </button>
          </div>
          <div className="ed-scroll"><Puck.Components /></div>
          <div className="ed-panel-head"><h2>{t.outline}</h2></div>
          <div className="ed-scroll ed-outline"><OutlineBox /></div>
        </aside>
        <main className="ed-main"><Stage /></main>
        <aside className="ed-side ed-fields" aria-label={t.pageSettings}>
          <FieldsHead />
          <div className="ed-scroll"><Puck.Fields /></div>
        </aside>
      </div>
      {dialog === "ai_section" && <AiSectionDialog />}
    </div>
  );
}

function Conflict() {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const [busy, setBusy] = useState(false);
  const copy = async () => {
    setBusy(true);
    const s = getState();
    const page = currentPage(s)!;
    const b = s.bundle!;
    const base = (page.slug || "home").slice(0, 30);
    let n = 1;
    while (b.pages.some((p) => p.slug === `${base}-copy${n > 1 ? n : ""}`)) n++;
    try {
      const r = await addPage({
        site_rev: b.site.draft_rev, kind: page.kind === "landing" ? "landing" : "page", slug: `${base}-copy${n > 1 ? n : ""}`,
        title: page.title, draft: typed.get(page.id) ?? page.draft,
      });
      await reloadBundle(false);
      setState({ pageId: r.id });
    } catch {
      await reloadBundle(true);
    }
    setBusy(false);
  };
  return (
    <div className="ed-dialog" role="alertdialog" aria-modal="true" aria-label={t.conflictTitle}>
      <div className="ed-dialog-card narrow">
        <h2>{t.conflictTitle}</h2>
        <p>{t.conflictText}</p>
        <div className="ed-row">
          <button type="button" className="ed-btn primary" disabled={busy} onClick={() => void reloadBundle(true)}>{t.reload}</button>
          <button type="button" className="ed-btn" disabled={busy} onClick={copy}>{t.saveCopy}</button>
        </div>
      </div>
    </div>
  );
}

export function App() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle);
  const pageId = useStore((s) => s.pageId);
  const reloadKey = useStore((s) => s.reloadKey);
  const dialog = useStore((s) => s.dialog);
  const conflict = useStore((s) => s.conflict);
  const previewOpen = useStore((s) => s.previewOpen);
  const ended = useStore((s) => s.ended);
  const notice = useStore((s) => s.notice);
  const config = useMemo(() => buildConfig(ui), [ui]);
  const data = useMemo(() => {
    const p = currentPage();
    // Spec 025: every page opens as a builder v2 tree (v1 drafts are upgraded here and saved as v2).
    return p ? toPuck(typed.get(p.id) ?? p.draft, p.id) : null;
  }, [pageId, reloadKey, b === null]);
  useEffect(() => {
    document.documentElement.lang = ui;
    document.documentElement.dir = ui === "ar" ? "rtl" : "ltr";
  }, [ui]);
  useEffect(() => {
    const warn = (e: BeforeUnloadEvent) => {
      if (hasUnsaved()) e.preventDefault();
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, []);
  const t = STRINGS[ui];
  if (ended) return <main className="ed-ended"><p>{notice ?? t.sessionEnded}</p></main>;
  if (!b || !data || !pageId) return <main className="ed-ended"><p>{t.loading}</p></main>;
  return (
    <>
      <Puck
        key={`${pageId}:${reloadKey}:${ui}`}
        config={config as never}
        data={data as never}
        onChange={(d: unknown) => draftChanged(pageId, fromPuck(d as PuckData))}
        viewports={VIEWPORTS}
        iframe={{ enabled: true, waitForStyles: true }}
        overrides={{ iframe: CanvasFrame as never, actionBar: (({ label }: { label?: string }) => <SectionBar label={label} />) as never }}
      >
        <Shell />
      </Puck>
      {dialog === "pages" && <PagesDialog />}
      {dialog === "theme" && <ThemeDialog />}
      {dialog === "ai_page" && <AiPageDialog />}
      {previewOpen && <Preview />}
      {conflict && <Conflict />}
    </>
  );
}
