// "Write with AI" (spec 024 US7): a new page drafted from one line, or one section's texts improved, shortened or
// translated. The answer comes from the Edge Function `sites-ai` through the Worker (`POST /_admin/ai`), already checked
// against the section schema there; here it is only shown as a preview the member accepts or discards. Nothing is
// saved before "accept", and nothing is ever published from here.

import { createUsePuck } from "@measured/puck";
import { useEffect, useMemo, useState } from "react";
import { previewPage, previewSections } from "../../src/index.ts";
import type { I18n, PageDraft, Section } from "../../src/index.ts";
import { addPage, aiDraft, aiQuota, aiRewrite, ApiError } from "./api.ts";
import type { AiNote, AiQuota } from "./api.ts";
import { fromPuck, toPuck } from "./convert.ts";
import type { PuckData } from "./convert.ts";
import { reloadBundle } from "./dialogs.tsx";
import { STRINGS } from "./i18n.ts";
import { flush, typed } from "./save.ts";
import { getState, setState, useStore } from "./store.ts";

const usePuckSel = createUsePuck();
type T = (typeof STRINGS)["ar"];
const tx = (t: T, k: string) => (t as unknown as Record<string, string>)[k] ?? k;

function QuotaLine({ q }: { q: AiQuota | null }) {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  if (!q) return null;
  if (q.left <= 0) return <p className="ed-hint ed-warn" role="status">{t.aiNoQuota}</p>;
  const s = t.aiQuota.replace("{left}", String(q.left)).replace("{day}", String(q.day_used)).replace("{dayMax}", String(q.day_max))
    .replace("{month}", String(q.month_used)).replace("{monthMax}", String(q.month_max));
  return <p className="ed-hint" role="status">{s}</p>;
}

function useQuota(): [AiQuota | null, (q: AiQuota) => void] {
  const [q, setQ] = useState<AiQuota | null>(null);
  useEffect(() => { aiQuota().then((r) => setQ(r.quota)).catch(() => setQ(null)); }, []);
  return [q, setQ];
}

function errorText(e: unknown, t: T): string {
  const code = e instanceof ApiError ? e.code : "try_again";
  return tx(t, "aiErr_" + code) !== "aiErr_" + code ? tx(t, "aiErr_" + code) : `${t.failed} (${code})`;
}

function NotesLine({ notes }: { notes: AiNote[] }) {
  const ui = useStore((s) => s.ui);
  const t = STRINGS[ui];
  const kinds = new Set(notes.map((n) => ["unknown_type", "unknown_field", "invalid_section", "bad_value", "token_removed", "too_many", "empty"].includes(n.code) ? "dropped" : n.code));
  if (!kinds.size) return null;
  return <ul className="ed-notes">{[...kinds].map((k) => <li key={k}>{tx(t, "note_" + k)}</li>)}</ul>;
}

/** The renderer's whole page for a draft, in a sandboxed frame without scripts (as the Preview). */
function DraftFrame({ draft, title, kind }: { draft: PageDraft; title: I18n; kind: "page" | "landing" }) {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const ui = useStore((s) => s.ui);
  const html = useMemo(() => {
    const pages = [...b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: typed.get(p.id) ?? p.draft })),
      { slug: "ai-draft", kind, title, draft }];
    try {
      const r = previewPage(b.site, pages, b.data, "ai-draft", lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain });
      return r.html.replace(/<meta http-equiv="Content-Security-Policy"[^>]*>/, "")
        .replace(/<link rel="stylesheet"[^>]*>/, () => `<style>${r.css.replace(/<\/style/gi, "")}</style>`)
        .replace(/<script[^>]*><\/script>/g, "");
    } catch {
      return "";
    }
  }, [b, lang, draft, title, kind]);
  return <iframe className="ed-ai-frame" title={STRINGS[ui].preview} sandbox="" srcDoc={html} />;
}

export function AiPageDialog() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const t = STRINGS[ui];
  const [q, setQ] = useQuota();
  const [prompt, setPrompt] = useState("");
  const [kind, setKind] = useState<"page" | "landing">("landing");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [res, setRes] = useState<{ title: I18n; draft: PageDraft; notes: AiNote[] } | null>(null);
  const [slug, setSlug] = useState("");
  const write = async () => {
    setBusy(true);
    setErr(null);
    try {
      const r = await aiDraft({ kind, prompt: prompt.trim() });
      setRes({ title: r.title, draft: r.draft, notes: r.notes });
      setQ(r.quota);
      let base = "offer", n = 1;
      while (b.pages.some((p) => p.slug === (n > 1 ? `${base}-${n}` : base))) n++;
      setSlug(n > 1 ? `${base}-${n}` : base);
    } catch (e) {
      setErr(errorText(e, t));
      aiQuota().then((r) => setQ(r.quota)).catch(() => null);
    } finally {
      setBusy(false);
    }
  };
  const accept = async () => {
    if (!res) return;
    setBusy(true);
    setErr(null);
    try {
      await flush();
      const r = await addPage({ site_rev: getState().bundle!.site.draft_rev, kind, slug: slug.trim(), title: res.title, draft: res.draft });
      await reloadBundle(false);
      setState({ pageId: r.id, dialog: null });
    } catch (e) {
      setErr(e instanceof ApiError ? (t.errCodes[e.errors[0]?.code ?? e.code] ?? e.code) : t.failed);
      setBusy(false);
    }
  };
  const len = [...prompt].length;
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.aiTitle}>
      <div className={"ed-dialog-card" + (res ? " wide" : "")}>
        <div className="ed-dialog-head"><h2>{t.aiPage}</h2>
          <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: null })}>{t.close}</button></div>
        <QuotaLine q={q} />
        {!res ? (
          <>
            <label className="ed-field"><span>{t.aiPrompt}</span>
              <textarea className="ed-input" rows={3} value={prompt} maxLength={520} dir={ui === "ar" ? "rtl" : "ltr"}
                placeholder={t.aiPromptHint} onChange={(e) => setPrompt(e.target.value)} />
              <span className={"ed-meta" + (len > 500 ? " ed-over" : "")}>{len} / 500</span></label>
            <div className="ed-seg" role="group">
              <button type="button" className={kind === "landing" ? "on" : ""} onClick={() => setKind("landing")}>{t.kindLanding}</button>
              <button type="button" className={kind === "page" ? "on" : ""} onClick={() => setKind("page")}>{t.kindPage}</button>
            </div>
            <p className="ed-hint">{t.aiDraftNote}</p>
            {err ? <div className="ed-err" role="alert">{err}</div> : null}
            <div className="ed-row">
              <button type="button" className="ed-btn primary" disabled={busy || len < 3 || len > 500 || (q !== null && q.left <= 0)} onClick={write}>
                {busy ? t.aiWriting : t.aiWrite}</button>
            </div>
          </>
        ) : (
          <>
            <p className="ed-hint">{t.aiDraftNote}</p>
            <NotesLine notes={res.notes} />
            <DraftFrame draft={res.draft} title={res.title} kind={kind} />
            <div className="ed-row wrap">
              <label className="ed-inline"><span>{t.slugLabel}</span>
                <input className="ed-input" dir="ltr" value={slug} onChange={(e) => setSlug(e.target.value.toLowerCase())} /></label>
              <strong>{res.title[lang] ?? Object.values(res.title)[0] ?? ""}</strong>
            </div>
            {err ? <div className="ed-err" role="alert">{err}</div> : null}
            <div className="ed-row">
              <button type="button" className="ed-btn primary" disabled={busy || !/^[a-z0-9-]{1,40}$/.test(slug)} onClick={accept}>{t.aiAccept}</button>
              <button type="button" className="ed-btn" disabled={busy} onClick={() => setRes(null)}>{t.aiAgain}</button>
              <button type="button" className="ed-btn ghost" disabled={busy} onClick={() => setState({ dialog: null })}>{t.aiDiscard}</button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}

function SectionHtml({ section }: { section: Section }) {
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const html = useMemo(() => {
    const page = b.pages.find((p) => p.id === pageId) ?? b.pages[0];
    const pages = b.pages.map((p) => (p.id === page.id ? { slug: p.slug, kind: p.kind, title: p.title, draft: { v: 1 as const, sections: [section] } }
      : { slug: p.slug, kind: p.kind, title: p.title, draft: p.draft }));
    try {
      const r = previewSections(b.site, pages, b.data, page.slug, lang, { languages: b.languages, pageCodes: b.page_codes, rootDomain: b.site.root_domain });
      const body = r.sections[0]?.html ?? "";
      return `<!doctype html><html lang="${r.lang}" dir="${r.dir}"><head><meta charset="utf-8"><style>${r.css.replace(/<\/style/gi, "")}</style></head><body class="${r.bodyClass}">${body}</body></html>`;
    } catch {
      return "";
    }
  }, [b, lang, section, pageId]);
  return <iframe className="ed-ai-sec" title="" sandbox="" srcDoc={html} />;
}

/** Rendered inside <Puck>: reads the selected section and replaces its texts on accept (undo works as usual). */
export function AiSectionDialog() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const t = STRINGS[ui];
  const item = usePuckSel((s) => s.selectedItem);
  const sel = usePuckSel((s) => s.appState.ui.itemSelector);
  const dispatch = usePuckSel((s) => s.dispatch);
  const [q, setQ] = useQuota();
  const langs = [b.site.default_lang, ...b.site.extra_langs];
  const [mode, setMode] = useState<"improve" | "shorten" | "translate">("improve");
  const [from, setFrom] = useState(b.site.default_lang);
  const [to, setTo] = useState(langs.find((l) => l !== b.site.default_lang) ?? "");
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [res, setRes] = useState<{ section: Section; notes: AiNote[] } | null>(null);
  const original = useMemo(() => item ? fromPuck({ root: { props: {} }, content: [item as never] }).sections[0] : null, [item]);
  if (!item || !original || !sel) return null;
  const write = async () => {
    setBusy(true);
    setErr(null);
    try {
      const r = await aiRewrite({ mode, section: original, ...(mode === "translate" ? { from, to } : {}) });
      setRes({ section: r.section, notes: r.notes });
      setQ(r.quota);
      if (mode === "translate" && to !== lang) setState({ lang: to });
    } catch (e) {
      setErr(errorText(e, t));
    } finally {
      setBusy(false);
    }
  };
  const accept = () => {
    if (!res) return;
    const next = toPuck({ v: 1, sections: [res.section] } as PageDraft) as PuckData;
    const props = { ...next.content[0].props, id: (item.props as { id: string }).id };
    dispatch({ type: "replace", destinationIndex: sel.index, destinationZone: sel.zone ?? "root:default-zone", data: { type: item.type, props } as never });
    setState({ dialog: null });
  };
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.aiSection}>
      <div className="ed-dialog-card wide">
        <div className="ed-dialog-head"><h2>{t.aiSection}</h2>
          <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: null })}>{t.close}</button></div>
        <QuotaLine q={q} />
        <div className="ed-row wrap">
          <div className="ed-seg" role="group">
            {(["improve", "shorten", "translate"] as const).filter((m) => m !== "translate" || langs.length > 1).map((m) => (
              <button type="button" key={m} className={mode === m ? "on" : ""} onClick={() => { setMode(m); setRes(null); }}>{tx(t, "mode_" + m)}</button>
            ))}
          </div>
          {mode === "translate" && (
            <span className="ed-inline">
              <select className="ed-input" value={from} onChange={(e) => setFrom(e.target.value)}>
                {b.languages.map((l) => <option key={l.code} value={l.code}>{l.name}</option>)}</select>
              <span aria-hidden="true">{ui === "ar" ? "←" : "→"}</span>
              <select className="ed-input" value={to} onChange={(e) => setTo(e.target.value)}>
                {b.languages.filter((l) => l.code !== from).map((l) => <option key={l.code} value={l.code}>{l.name}</option>)}</select>
            </span>
          )}
          <button type="button" className="ed-btn primary" disabled={busy || (q !== null && q.left <= 0)} onClick={write}>{busy ? t.aiWriting : t.aiWrite}</button>
        </div>
        {err ? <div className="ed-err" role="alert">{err}</div> : null}
        {res && (
          <>
            <NotesLine notes={res.notes} />
            <div className="ed-ai-compare">
              <figure><figcaption>{t.aiBefore}</figcaption><SectionHtml section={original} /></figure>
              <figure><figcaption>{t.aiAfter}</figcaption><SectionHtml section={res.section} /></figure>
            </div>
            <div className="ed-row">
              <button type="button" className="ed-btn primary" onClick={accept}>{t.aiAcceptSection}</button>
              <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: null })}>{t.aiDiscard}</button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
