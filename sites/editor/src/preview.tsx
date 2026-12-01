// Whole-page preview: the renderer's output for the open page (header, menu, phone dock included) in a sandboxed
// frame without scripts, at Desktop / Tablet / Phone width, or any width by dragging the frame's edge.

import { useEffect, useMemo, useRef, useState } from "react";
import { previewPage } from "../../src/index.ts";
import { STRINGS } from "./i18n.ts";
import { typed } from "./save.ts";
import { currentPage, setState, useStore } from "./store.ts";

const WIDTHS = { desktop: 1280, tablet: 820, phone: 390 } as const;

export function Preview() {
  const b = useStore((s) => s.bundle);
  const lang = useStore((s) => s.lang);
  const ui = useStore((s) => s.ui);
  const pageId = useStore((s) => s.pageId);
  const t = STRINGS[ui];
  const [width, setWidth] = useState<number>(WIDTHS.desktop);
  const box = useRef<HTMLDivElement>(null);
  const html = useMemo(() => {
    const page = currentPage();
    if (!b || !page) return "";
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: typed.get(p.id) ?? p.draft }));
    try {
      const r = previewPage(b.site, pages, b.data, page.slug, lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain });
      // Inline the stylesheet; the frame runs no script (sandbox) and its links go nowhere.
      return r.html
        .replace(/<meta http-equiv="Content-Security-Policy"[^>]*>/, "")
        .replace(/<link rel="stylesheet"[^>]*>/, () => `<style>${r.css.replace(/<\/style/gi, "")}</style>`)
        .replace(/<script[^>]*><\/script>/g, "");
    } catch {
      return "";
    }
  }, [b, lang, pageId]);
  useEffect(() => {
    const el = box.current;
    if (!el) return;
    const ro = new ResizeObserver(() => setWidth(Math.round(el.getBoundingClientRect().width)));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  const set = (w: number) => {
    if (box.current) box.current.style.width = w + "px";
    setWidth(w);
  };
  return (
    <div className="ed-preview" role="dialog" aria-label={t.preview}>
      <div className="ed-preview-bar">
        <div className="ed-seg">
          <button type="button" className={width === WIDTHS.desktop ? "on" : ""} onClick={() => set(WIDTHS.desktop)}>{t.desktop}</button>
          <button type="button" className={width === WIDTHS.tablet ? "on" : ""} onClick={() => set(WIDTHS.tablet)}>{t.tablet}</button>
          <button type="button" className={width === WIDTHS.phone ? "on" : ""} onClick={() => set(WIDTHS.phone)}>{t.phone}</button>
        </div>
        <span className="ed-hint" title={t.resize}>{width}px · {t.resize}</span>
        <button type="button" className="ed-btn" onClick={() => setState({ previewOpen: false })}>{t.close}</button>
      </div>
      <div className="ed-preview-stage">
        <div className="ed-preview-box" ref={box} style={{ width: WIDTHS.desktop }}>
          <iframe title={t.preview} sandbox="" srcDoc={html} />
        </div>
      </div>
    </div>
  );
}
