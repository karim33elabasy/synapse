// AI in the editor (spec 025 US5, T206; lazy): «ابنيلي سكشن» (prompt, optional picture of the site, tone, 1–3 variants
// rendered live; the accepted one is inserted as normal editable nodes) and «حسّن» on any text or section (its texts
// are rewritten in one call, in the languages already written). Answers come from `sites-ai` through the Worker,
// checked there against the same validator; the AI never writes custom code.

import { useEffect, useState } from "react";
import { richEscape } from "../../src/index.ts";
import type { I18n, Node, Section } from "../../src/index.ts";
import { addNode } from "./actions.ts";
import { aiQuota, aiRewrite, aiSection, ApiError } from "./api.ts";
import type { AiQuota } from "./api.ts";
import { fill } from "./i18n.ts";
import type { Strings } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { Thumb } from "./Left.tsx";
import { edit, forestOf, getState, setState, T, toast, useStore, useT } from "./state.ts";
import { find, mapNode, ROOT } from "./tree.ts";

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
  useEffect(() => {
    aiQuota().then((r) => setState({ quota: r.quota })).catch(() => null);
  }, []);
  const close = () => setState({ dialog: null, aiTarget: null });
  const full = `${prompt.trim()}\n${TONE_TEXT[tone]}`;
  const len = [...full].length;
  const go = async () => {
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
        <div className="ed-ai-grid">
          <div className="ed-ai-form">
            <label className="ed-f"><span className="ed-f-l">{t.aiPrompt}</span>
              <textarea className="ed-input" rows={4} value={prompt} maxLength={460} placeholder={t.aiPromptPh} onChange={(e) => setPrompt(e.target.value)} autoFocus />
              <span className={"ed-count" + (len > 500 ? " over" : "")}>{len}/500</span></label>
            <div className="ed-f"><span className="ed-f-l">{t.aiTone}</span>
              <div className="ed-seg">{TONES.map((k) => <button type="button" key={k} className={tone === k ? "on" : ""} onClick={() => setTone(k)}>{(t as Record<string, unknown>)["tone_" + k] as string}</button>)}</div></div>
            <div className="ed-f"><span className="ed-f-l">{t.aiVariants}</span>
              <div className="ed-seg">{[1, 2, 3].map((k) => <button type="button" key={k} className={count === k ? "on" : ""} onClick={() => setCount(k)}>{k}</button>)}</div>
              <span className="ed-hint small">{t.aiCostNote}</span></div>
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
            {out.map((n, i) => (
              <div key={i} className="ed-ai-var">
                <div className="ed-ai-var-head"><strong>{fill(t.aiVariant, { n: i + 1 })}</strong>
                  <button type="button" className="ed-btn sm primary" onClick={() => accept(n)}><Icon n="check" size={14} />{t.aiAccept}</button></div>
                <Thumb node={n} height={300} />
              </div>
            ))}
            {!busy && out.length ? <button type="button" className="ed-btn sm" onClick={go}>{t.aiAgain}</button> : null}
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
