// AI in the editor (spec 025 US5, T206; lazy): «ابنيلي سكشن» (prompt, optional picture of the site, tone, 1–3 variants
// rendered live; the accepted one is inserted as normal editable nodes) and «حسّن» on any text or section (its texts
// are rewritten in one call, in the languages already written). Answers come from `sites-ai` through the Worker,
// checked there against the same validator; the AI never writes custom code.

import { useEffect, useState } from "react";
import { richEscape } from "../../src/index.ts";
import type { I18n, Node, Section } from "../../src/index.ts";
import { addNode } from "./actions.ts";
import { aiPageV2, aiQuota, aiRestyle, aiRewrite, aiSection, ApiError } from "./api.ts";
import type { AiQuota } from "./api.ts";
import { fill } from "./i18n.ts";
import type { Strings } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { Thumb } from "./Left.tsx";
import { edit, forestOf, getState, setState, T, toast, useStore, useT } from "./state.ts";
import { find, forestIds, insert, mapNode, reMint, ROOT } from "./tree.ts";
import { TC, useTC } from "./i18n_c.ts";

function errText(e: unknown, t: Strings): string {
  const code = e instanceof ApiError ? e.code : "try_again";
  return ((t as Record<string, unknown>)["aiErr_" + code] as string | undefined) ?? `${t.failed} (${code})`;
}

export function QuotaLine({ q }: { q: AiQuota | null }) {
  const t = useT();
  if (!q) return null;
  if (q.left <= 0) return <p className="ed-note warn">{t.aiNoQuota}</p>;
  return <p className="ed-hint small"><Icon n="spark" size={13} />{fill(t.aiQuota, { left: q.left, day: q.day_used, dayMax: q.day_max, month: q.month_used, monthMax: q.month_max })}</p>;
}

const TONES = ["friendly", "formal", "bold"] as const;
const TONE_TEXT: Record<string, string> = { friendly: "النبرة: ودودة وبسيطة", formal: "النبرة: رسمية ومطمئنة", bold: "النبرة: حماسية ومباشرة" };

export default function AiDialog() {
  const t = useT();
  const b = useStore((s) => s.bundle)!;
  const target = useStore((s) => s.aiTarget);
  const q = useStore((s) => s.quota);
  const [prompt, setPrompt] = useState("");
  const [image, setImage] = useState("");
  const [tone, setTone] = useState<(typeof TONES)[number]>("friendly");
  const [count, setCount] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [out, setOut] = useState<Node[]>([]);
  const [mode, setMode] = useState<"section" | "page">(getState().aiMode ?? "section");
  const [pageKind, setPageKind] = useState<"page" | "landing">("landing");
  const [page, setPage] = useState<{ title: I18n; sections: Node[] } | null>(null);
  const tc = useTC();
  useEffect(() => {
    aiQuota().then((r) => setState({ quota: r.quota })).catch(() => null);
  }, []);
  const close = () => setState({ dialog: null, aiTarget: null });
  const full = `${prompt.trim()}\n${TONE_TEXT[tone]}`;
  const len = [...full].length;
  const goPage = async () => {
    setBusy(true);
    setErr(null);
    setPage(null);
    try {
      const r = await aiPageV2({ kind: pageKind, prompt: full, ...(image ? { image } : {}) });
      setPage({ title: r.title, sections: r.draft.sections });
      setState({ quota: r.quota });
    } catch (e) {
      setErr(e instanceof ApiError && e.code === "invalid_input" ? tc.aiNotDeployed : errText(e, t));
      aiQuota().then((r) => setState({ quota: r.quota })).catch(() => null);
    }
    setBusy(false);
  };
  const acceptPage = () => {
    if (!page) return;
    let added = 0;
    edit((f) => {
      let cur = f;
      for (const sec of page.sections) {
        const r = insert(cur, reMint(sec, forestIds(cur)), { parent: ROOT, index: cur.sections.length });
        if (r.select) { cur = r.forest; added++; }
      }
      return cur;
    });
    close();
    toast(fill(tc.aiPageAdded, { n: added }), added ? "ok" : "warn");
  };
  const go = async () => {
    if (mode === "page") return goPage();
    setBusy(true);
    setErr(null);
    setOut([]);
    const got: Node[] = [];
    for (let i = 0; i < count; i++) {
      try {
        const r = await aiSection({ prompt: full, ...(image ? { image } : {}) });
        got.push(r.section);
        setOut([...got]);
        setState({ quota: r.quota });
      } catch (e) {
        setErr(errText(e, t));
        aiQuota().then((r) => setState({ quota: r.quota })).catch(() => null);
        break;
      }
    }
    setBusy(false);
  };
  const accept = (n: Node) => {
    const f = forestOf();
    const sel = getState().selected[0];
    const top = sel ? find(f, sel) : null;
    const after = top && top.where === "sections" ? f.sections.findIndex((x) => x.id === (top.path[0] ?? top.node).id) + 1 : f.sections.length;
    const id = addNode(n, { parent: ROOT, index: target ? target.index : after });
    close();
    if (id) {
      setState({ selected: [id] });
      import("./engine.ts").then(({ engine }) => setTimeout(() => engine.reveal(id), 80));
    }
  };
  const noQuota = q !== null && q.left <= 0;
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.aiTitle} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className="ed-dialog-card wide ai">
        <div className="ed-dialog-head"><h2><Icon n="spark" />{t.aiTitle}</h2>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button></div>
        <QuotaLine q={q} />
        <div className="ed-seg ed-ai-mode" role="radiogroup" aria-label={t.aiTitle}>
          <button type="button" role="radio" aria-checked={mode === "section"} className={mode === "section" ? "on" : ""} onClick={() => setMode("section")}><Icon n="section" size={15} />{t.aiBuild}</button>
          <button type="button" role="radio" aria-checked={mode === "page"} className={mode === "page" ? "on" : ""} onClick={() => setMode("page")}><Icon n="pages" size={15} />{tc.aiPage}</button>
        </div>
        {mode === "page" ? <p className="ed-hint small">{tc.aiPageHint}</p> : null}
        <div className="ed-ai-grid">
          <div className="ed-ai-form">
            {mode === "page" ? (
              <div className="ed-f"><span className="ed-f-l">{t.landing}</span>
                <div className="ed-seg">{(["landing", "page"] as const).map((k) => <button type="button" key={k} className={pageKind === k ? "on" : ""} onClick={() => setPageKind(k)}>{k === "landing" ? t.landing : t.pages}</button>)}</div></div>
            ) : null}
            <label className="ed-f"><span className="ed-f-l">{t.aiPrompt}</span>
              <textarea className="ed-input" rows={4} value={prompt} maxLength={460} placeholder={t.aiPromptPh} onChange={(e) => setPrompt(e.target.value)} autoFocus />
              <span className={"ed-count" + (len > 500 ? " over" : "")}>{len}/500</span></label>
            <div className="ed-f"><span className="ed-f-l">{t.aiTone}</span>
              <div className="ed-seg">{TONES.map((k) => <button type="button" key={k} className={tone === k ? "on" : ""} onClick={() => setTone(k)}>{(t as Record<string, unknown>)["tone_" + k] as string}</button>)}</div></div>
            {mode === "section" ? <div className="ed-f"><span className="ed-f-l">{t.aiVariants}</span>
              <div className="ed-seg">{[1, 2, 3].map((k) => <button type="button" key={k} className={count === k ? "on" : ""} onClick={() => setCount(k)}>{k}</button>)}</div>
              <span className="ed-hint small">{t.aiCostNote}</span></div> : null}
            <div className="ed-f"><span className="ed-f-l">{t.aiImage}</span>
              <div className="ed-ai-imgs">
                <button type="button" className={!image ? "on" : ""} onClick={() => setImage("")}>{t.none}</button>
                {b.media.slice(0, 24).map((m) => (
                  <button type="button" key={m.file} className={image === m.url ? "on" : ""} onClick={() => setImage(m.url)}><img src={m.url} alt="" loading="lazy" /></button>
                ))}
              </div></div>
            <p className="ed-hint small">{t.aiNote}</p>
            {err ? <p className="ed-err" role="alert">{err}</p> : null}
            <button type="button" className="ed-btn ai primary block" disabled={busy || prompt.trim().length < 3 || len > 500 || noQuota} onClick={go}>
              <Icon n="spark" />{busy ? t.aiWorking : t.aiGo}</button>
          </div>
          <div className="ed-ai-out">
            {busy && !out.length ? <div className="ed-ai-wait"><span className="ed-spin" />{t.aiWorking}</div> : null}
            {mode === "page" && page ? (
              <div className="ed-ai-var">
                <div className="ed-ai-var-head"><strong>{page.title[getState().lang] ?? Object.values(page.title)[0] ?? tc.aiPage} · {page.sections.length}</strong>
                  <button type="button" className="ed-btn sm primary" onClick={acceptPage}><Icon n="check" size={14} />{t.aiAccept}</button></div>
                {page.sections.map((n) => <Thumb key={n.id} node={n} height={150} />)}
              </div>
            ) : null}
            {mode === "section" && out.map((n, i) => (
              <div key={i} className="ed-ai-var">
                <div className="ed-ai-var-head"><strong>{fill(t.aiVariant, { n: i + 1 })}</strong>
                  <button type="button" className="ed-btn sm primary" onClick={() => accept(n)}><Icon n="check" size={14} />{t.aiAccept}</button></div>
                <Thumb node={n} height={300} />
              </div>
            ))}
            {!busy && (out.length || page) ? <button type="button" className="ed-btn sm" onClick={go}>{t.aiAgain}</button> : null}
          </div>
        </div>
      </div>
    </div>
  );
}

// ------------------------------------------------------------------------------------------------ «حسّن»
const TEXT_OF: Record<string, [string, "question" | "answer"]> = {
  heading: ["text", "question"], text: ["text", "answer"], button: ["label", "question"], quote: ["text", "answer"], badge: ["text", "question"],
};

/** Rewrites the texts of a node (or of every text element of a section) in one AI call. */
export async function improve(id: string): Promise<void> {
  const t = T();
  const f = forestOf();
  const root = find(f, id)?.node;
  if (!root) return;
  const s = getState();
  const def = s.bundle!.site.default_lang;
  const nodes: Node[] = [];
  const walk = (n: Node) => {
    if (TEXT_OF[n.type]) nodes.push(n);
    for (const c of n.children ?? []) walk(c);
  };
  walk(root);
  const items: Record<string, I18n>[] = [];
  const map: { id: string; key: string; field: "question" | "answer" }[] = [];
  for (const n of nodes) {
    const [key, field] = TEXT_OF[n.type];
    const v = n.props?.[key] as I18n | undefined;
    const max = field === "question" ? 120 : 600;
    if (!v || !Object.values(v).some((x) => x.trim()) || Object.values(v).some((x) => [...x].length > max)) continue;
    if (items.length >= 12) break;
    items.push({ [field]: v });
    map.push({ id: n.id, key, field });
  }
  if (!items.length) return toast(t.ph, "warn");
  // Another language than the default: fill it from the default (translate); else improve what is written.
  const translate = s.lang !== def && map.some((m) => !(find(f, m.id)!.node.props?.[m.key] as I18n)[s.lang]);
  toast(t.aiWorking);
  try {
    const section: Section = { id: "aiimprove", type: "faq", version: 1, content: { items } };
    const r = await aiRewrite(translate ? { mode: "translate", from: def, to: s.lang, section } : { mode: "improve", section });
    setState({ quota: r.quota });
    const out = (r.section.content.items ?? []) as Record<string, I18n>[];
    edit((x) => {
      let cur = x;
      map.forEach((m, i) => {
        const v = out[i]?.[m.field];
        if (!v) return;
        const node = find(cur, m.id)?.node;
        if (!node) return;
        // Rich text stays valid markup: the AI answers plain text, escaped here.
        const next = Object.fromEntries(Object.entries(v).map(([l, txt]) => [l, node.type === "text" && txt !== (node.props?.[m.key] as I18n)?.[l] ? richEscape(txt) : txt]));
        cur = mapNode(cur, m.id, (nn) => ({ ...nn, props: { ...(nn.props ?? {}), [m.key]: { ...(nn.props?.[m.key] as I18n ?? {}), ...next } } }));
      });
      return cur;
    });
    toast(t.aiDone, "ok");
  } catch (e) {
    toast(errText(e, t), "warn");
  }
}

// ------------------------------------------------------------------------------------------------ restyle (Phase C)
/**
 * «غيّر ستايل السكشن ده» (mode style, with the owner's words) and «اعمل نسخة للموبايل أحسن» (mode mobile: phone /
 * tablet styles only). The server changes styles only; the editor swaps the section in one undoable edit.
 */
export async function restyle(id: string, mode: "style" | "mobile", prompt = ""): Promise<boolean> {
  const t = T();
  const tc = TC();
  const r0 = find(forestOf(), id);
  const sec = r0 ? (r0.node.type === "section" ? r0.node : r0.path[0]) : null;
  if (!sec || sec.type !== "section") return false;
  toast(t.aiWorking);
  try {
    const r = await aiRestyle({ mode, prompt, section: sec });
    setState({ quota: r.quota });
    // Same ids, same texts: only styles (and the section's tone / width) differ.
    edit((f) => mapNode(f, sec.id, () => r.section), { select: [sec.id] });
    toast(tc.aiApplied, "ok");
    return true;
  } catch (e) {
    toast(e instanceof ApiError && e.code === "invalid_input" ? tc.aiNotDeployed : errText(e, t), "warn");
    return false;
  }
}

/** The small form of «غيّر ستايل السكشن ده» in the inspector of a section. */
export function RestylePanel({ id }: { id: string }) {
  const tc = useTC();
  const t = useT();
  const [words, setWords] = useState("");
  const [busy, setBusy] = useState(false);
  const run = async (mode: "style" | "mobile") => {
    setBusy(true);
    await restyle(id, mode, words.trim());
    setBusy(false);
  };
  return (
    <div className="ed-restyle">
      <label className="ed-f"><span className="ed-f-l">{tc.aiStyleWords}</span>
        <input className="ed-input" value={words} maxLength={200} placeholder={tc.aiRestyleHint} onChange={(e) => setWords(e.target.value)} /></label>
      <div className="ed-row wrap">
        <button type="button" className="ed-btn ai sm" disabled={busy || words.trim().length < 2} onClick={() => void run("style")}><Icon n="wand" size={14} />{tc.aiRestyle}</button>
        <button type="button" className="ed-btn ai sm" disabled={busy} title={tc.aiMobileHint} onClick={() => void run("mobile")}><Icon n="phone" size={14} />{tc.aiMobile}</button>
      </div>
      {busy ? <p className="ed-hint small">{t.aiWorking}</p> : null}
    </div>
  );
}
