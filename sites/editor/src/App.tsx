// The editor: Puck with our section library, a header with pages, language, look, preview, save state, publish and
// close, and the conflict choice. The canvas iframe gets the site's own stylesheet.

import { Puck } from "@measured/puck";
import type { ReactNode } from "react";
import { useEffect, useMemo, useState } from "react";
import { previewSections } from "../../src/index.ts";
import { addPage, endSession } from "./api.ts";
import { inHost, onHost, toHost } from "./bridge.ts";
import { buildConfig } from "./config.tsx";
import { fromPuck, toPuck } from "./convert.ts";
import type { PuckData } from "./convert.ts";
import { PagesDialog, reloadBundle, ThemeDialog } from "./dialogs.tsx";
import { STRINGS } from "./i18n.ts";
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
  }, [doc, look]);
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
      disabled={save !== "failed"}>
      <span className="dot" aria-hidden="true" />{text}
    </button>
  );
}

function HeaderActions() {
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
    <div className="ed-actions">
      <select className="ed-input ed-pagepick" aria-label={t.pages} value={pageId ?? ""}
        onChange={async (e) => { await flush(); setState({ pageId: e.target.value }); }}>
        {b.pages.map((p) => <option key={p.id} value={p.id}>{p.slug === "" ? t.home : (p.title[lang] || p.title[b.site.default_lang] || p.slug)}</option>)}
      </select>
      <button type="button" className="ed-btn" onClick={() => setState({ dialog: "pages" })}>{t.pages}</button>
      {b.languages.length > 1 && (
        <div className="ed-seg" role="group" aria-label={t.language}>
          {b.languages.map((l) => (
            <button type="button" key={l.code} lang={l.code} className={lang === l.code ? "on" : ""} onClick={() => setState({ lang: l.code })}>{l.name}</button>
          ))}
        </div>
      )}
      <button type="button" className="ed-btn" onClick={() => setState({ dialog: "theme" })}>{t.theme}</button>
      <button type="button" className="ed-btn" onClick={() => setState({ previewOpen: true })}>{t.preview}</button>
      <SaveBadge />
      {inHost() && (
        <button type="button" className="ed-btn primary" onClick={async () => { await flush(); setPub(t.publishing); toHost({ type: "publish" }); }}>
          {pub ?? t.publish}
        </button>
      )}
      <button type="button" className="ed-btn ghost" onClick={() => setState({ ui: ui === "ar" ? "en" : "ar" })}>{ui === "ar" ? "EN" : "ع"}</button>
      <button type="button" className="ed-btn ghost" onClick={close}>{t.close}</button>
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
    return p ? toPuck(typed.get(p.id) ?? p.draft) : null;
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
  const page = currentPage()!;
  return (
    <>
      <Puck
        key={`${pageId}:${reloadKey}:${ui}`}
        config={config as never}
        data={data as never}
        onChange={(d: unknown) => draftChanged(pageId, fromPuck(d as PuckData))}
        viewports={VIEWPORTS}
        iframe={{ enabled: true, waitForStyles: true }}
        headerTitle={b.site.subdomain}
        headerPath={"/" + page.slug}
        overrides={{ headerActions: () => <HeaderActions />, iframe: CanvasFrame as never }}
      />
      {dialog === "pages" && <PagesDialog />}
      {dialog === "theme" && <ThemeDialog />}
      {previewOpen && <Preview />}
      {conflict && <Conflict />}
    </>
  );
}
