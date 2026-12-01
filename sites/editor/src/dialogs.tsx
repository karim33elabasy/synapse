// Pages (add landing page / page, rename, slug, order, delete) and the theme (palette, font, corners, style).

import { useState } from "react";
import { CORNERS, FONTS, PALETTES, STYLES, validateSite } from "../../src/index.ts";
import type { I18n, Theme } from "../../src/index.ts";
import { addPage, ApiError, deletePage, load, orderPages, savePage, saveTheme } from "./api.ts";
import { STRINGS, THEME_LABELS } from "./i18n.ts";
import { flush, typed } from "./save.ts";
import { getState, setState, updatePage, useStore } from "./store.ts";

function errText(e: unknown, ui: "ar" | "en"): string {
  const t = STRINGS[ui];
  if (e instanceof ApiError) return t.errCodes[e.errors[0]?.code ?? e.code] ?? t.errCodes[e.code] ?? e.code;
  return t.failed;
}

export async function reloadBundle(keepPage = true): Promise<void> {
  const b = await load();
  const s = getState();
  const pageId = keepPage && b.pages.some((p) => p.id === s.pageId) ? s.pageId : b.pages[0]?.id ?? null;
  typed.clear();
  setState((st) => ({ bundle: b, pageId, conflict: false, save: "saved", errors: [], reloadKey: st.reloadKey + 1 }));
}

function PageRowEditor({ id }: { id: string }) {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const p = b.pages.find((x) => x.id === id)!;
  const t = STRINGS[ui];
  const [title, setTitle] = useState(p.title[lang] ?? "");
  const [slug, setSlug] = useState(p.slug);
  const [msg, setMsg] = useState<string | null>(null);
  const idx = b.pages.findIndex((x) => x.id === id);
  const dir = b.languages.find((l) => l.code === lang)?.dir ?? "rtl";
  const save = async () => {
    setMsg(null);
    const nt: I18n = { ...p.title, [lang]: title.trim() };
    if (!title.trim()) delete nt[lang];
    const pages = b.pages.map((x) => ({ slug: x.id === id ? slug : x.slug, kind: x.kind, title: x.id === id ? nt : x.title, draft: x.draft }));
    const v = validateSite(b.site, pages, b.languages).errors.filter((e) => e.path.startsWith(`pages[${idx}].slug`) || e.path.startsWith(`pages[${idx}].title`));
    if (v.length) return setMsg(t.errCodes[v[0].code] ?? v[0].code);
    try {
      await flush();
      const cur = getState().bundle!.pages.find((x) => x.id === id)!;
      const r = await savePage(id, { rev: cur.rev, draft: typed.get(id) ?? cur.draft, title: nt, ...(p.slug !== "" ? { slug } : {}) });
      updatePage(id, { rev: r.rev, title: r.title, slug: r.slug });
      setMsg(t.saved);
    } catch (e) {
      setMsg(errText(e, ui));
    }
  };
  const move = async (d: -1 | 1) => {
    const ids = b.pages.map((x) => x.id);
    const j = idx + d;
    if (j < 0 || j >= ids.length) return;
    [ids[idx], ids[j]] = [ids[j], ids[idx]];
    try {
      const r = await orderPages(b.site.draft_rev, ids);
      setState((s) => ({ bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev }, pages: ids.map((x) => s.bundle!.pages.find((y) => y.id === x)!) } }));
    } catch (e) {
      setMsg(errText(e, ui));
    }
  };
  const remove = async () => {
    if (!confirm(t.confirmDelete)) return;
    try {
      const r = await deletePage(id, b.site.draft_rev);
      setState((s) => ({
        bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev }, pages: s.bundle!.pages.filter((x) => x.id !== id) },
        pageId: s.pageId === id ? s.bundle!.pages[0].id : s.pageId,
      }));
    } catch (e) {
      setMsg(errText(e, ui));
    }
  };
  return (
    <li className="ed-page">
      <div className="ed-page-head">
        <strong>{p.slug === "" ? t.home : p.title[lang] || p.slug}</strong>
        <span className="ed-tag">{p.kind === "landing" ? t.kindLanding : p.kind === "home" ? t.home : t.kindPage}</span>
        <code dir="ltr">/{p.slug}</code>
      </div>
      <div className="ed-row wrap">
        <label className="ed-inline"><span>{t.title}</span>
          <input className="ed-input" dir={dir} value={title} maxLength={80} onChange={(e) => setTitle(e.target.value)} /></label>
        {p.slug !== "" && (
          <label className="ed-inline"><span>{t.slug}</span>
            <input className="ed-input" dir="ltr" value={slug} maxLength={40} title={t.newSlugHint}
              onChange={(e) => setSlug(e.target.value.toLowerCase())} /></label>
        )}
      </div>
      <div className="ed-row wrap">
        <button type="button" className="ed-btn" onClick={() => setState({ pageId: id, dialog: null })}>{t.open}</button>
        <button type="button" className="ed-btn" onClick={save}>{t.rename}</button>
        <button type="button" className="ed-btn ghost" onClick={() => move(-1)} disabled={idx === 0}>↑ {t.up}</button>
        <button type="button" className="ed-btn ghost" onClick={() => move(1)} disabled={idx === b.pages.length - 1}>↓ {t.down}</button>
        {p.slug !== "" && <button type="button" className="ed-btn danger" onClick={remove}>{t.del}</button>}
        {msg && <span className="ed-hint">{msg}</span>}
      </div>
    </li>
  );
}

export function PagesDialog() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const t = STRINGS[ui];
  const [slug, setSlug] = useState("");
  const [title, setTitle] = useState("");
  const [msg, setMsg] = useState<string | null>(null);
  const add = async (kind: "page" | "landing") => {
    setMsg(null);
    try {
      const draft = kind === "landing"
        ? { v: 1 as const, sections: [
          { id: "hero", type: "hero", version: 1, content: { title: { [lang]: title || "{clinic}" }, button: "form" } },
          { id: "form", type: "form", version: 1, content: { ask_doctor: false, ask_service: true, ask_day: true, consent: "consent.v1" } },
        ] }
        : { v: 1 as const, sections: [{ id: "text", type: "text", version: 1, content: { title: { [lang]: title } } }] };
      const r = await addPage({ site_rev: b.site.draft_rev, kind, slug: slug.trim(), title: title ? { [lang]: title } : {}, draft });
      setState((s) => ({
        bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev },
          pages: [...s.bundle!.pages, { id: r.id, slug: r.slug, kind: r.kind, title: r.title, position: r.position, draft: r.draft, rev: r.rev }] },
        pageId: r.id, dialog: null,
      }));
    } catch (e) {
      setMsg(errText(e, ui));
    }
  };
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.pages}>
      <div className="ed-dialog-card">
        <div className="ed-dialog-head"><h2>{t.pages}</h2>
          <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: null })}>{t.close}</button></div>
        <ul className="ed-pages">{b.pages.map((p) => <PageRowEditor key={p.id + p.rev} id={p.id} />)}</ul>
        <div className="ed-add">
          <label className="ed-inline"><span>{t.title}</span>
            <input className="ed-input" value={title} maxLength={80} onChange={(e) => setTitle(e.target.value)} /></label>
          <label className="ed-inline"><span>{t.slug}</span>
            <input className="ed-input" dir="ltr" value={slug} maxLength={40} placeholder="offer-may" onChange={(e) => setSlug(e.target.value.toLowerCase())} /></label>
          <div className="ed-row">
            <button type="button" className="ed-btn primary" onClick={() => add("landing")} disabled={!slug}>{t.addLanding}</button>
            <button type="button" className="ed-btn" onClick={() => add("page")} disabled={!slug}>{t.addPage}</button>
          </div>
          <p className="ed-hint">{msg ?? t.newSlugHint}</p>
        </div>
      </div>
    </div>
  );
}

export function ThemeDialog() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const t = STRINGS[ui];
  const [msg, setMsg] = useState<string | null>(null);
  const theme = b.site.theme ?? {};
  const set = async (k: keyof Theme, v: string) => {
    const next = { ...theme, [k]: v };
    setMsg(t.saving);
    try {
      const r = await saveTheme(b.site.draft_rev, next);
      setState((s) => ({ bundle: { ...s.bundle!, site: { ...s.bundle!.site, theme: r.theme, draft_rev: r.site_rev } } }));
      setMsg(t.saved);
    } catch (e) {
      setMsg(errText(e, ui));
    }
  };
  const group = (k: keyof Theme, values: readonly string[], swatch?: (v: string) => string) => (
    <fieldset className="ed-theme">
      <legend>{(t as unknown as Record<string, string>)[k]}</legend>
      {values.map((v) => (
        <button type="button" key={v} className={theme[k] === v ? "on" : ""} onClick={() => set(k, v)}>
          {swatch ? <span className="ed-swatch" style={{ background: swatch(v) }} /> : null}{THEME_LABELS[v]?.[ui] ?? v}
        </button>
      ))}
    </fieldset>
  );
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.theme}>
      <div className="ed-dialog-card">
        <div className="ed-dialog-head"><h2>{t.theme}</h2>
          <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: null })}>{t.close}</button></div>
        {group("palette", Object.keys(PALETTES), (v) => PALETTES[v].primary)}
        {group("font", Object.keys(FONTS))}
        {group("corners", Object.keys(CORNERS))}
        {group("style", STYLES)}
        <p className="ed-hint">{msg}</p>
      </div>
    </div>
  );
}
