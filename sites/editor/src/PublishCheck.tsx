// The pre-publish panel (fix round, critique P0-3…P0-6): what the published site will NOT show, and why — template
// examples (prices, quotes, stats, dates, claims), parts that wait for clinic data («بيظهر لما تضيف تقييمك»), and the
// editor-only notes. Each example row offers «ده بتاعي» (confirm it as the clinic's own: it then publishes) and «عدّل»
// (go to it on its page). Publishing is never blocked: what is listed simply stays off the live site.

import { useState } from "react";
import { confirmExample, examplesIn, FACT_LABEL, siteFacts } from "../../src/index.ts";
import type { ExampleValue, Node, PageDraftV2 } from "../../src/index.ts";
import { i18nText } from "./util.ts";
import { editDraft, getState, select, setState, useStore } from "./state.ts";

export interface CheckRow { pageId: string; page: string; ex: ExampleValue }

/** Every row of the panel over the whole site (the header and footer once, with the home page). */
export function publishRows(): CheckRow[] {
  const s = getState();
  const b = s.bundle;
  if (!b) return [];
  const home = b.pages.find((p) => p.slug === "");
  const hd = home ? s.working[home.id] : undefined;
  const drafts = b.pages.map((p) => s.working[p.id]).filter(Boolean) as PageDraftV2[];
  const facts = siteFacts(b.data, drafts);
  return b.pages.flatMap((p) => {
    const d = s.working[p.id];
    if (!d) return [];
    const name = i18nText(p.title, s.ui, "ar") || (p.slug ? "/" + p.slug : s.ui === "en" ? "Home" : "الرئيسية");
    const chrome = p.slug === "" ? [hd?.header, hd?.footer] : [];
    return examplesIn([chrome[0], ...(d.sections ?? []), chrome[1]], { facts, hints: true }).map((ex) => ({ pageId: p.id, page: name, ex }));
  });
}

const L = {
  ar: {
    title: "قبل النشر: الحاجات دي مش هتظهر على موقعك",
    lead: "دي أمثلة من القالب أو أجزاء مستنية بيانات العيادة. هتفضل ظاهرة لك هنا بس، ومش هتظهر للزوار لحد ما تعدّلها أو تأكّد إنها بتاعتك.",
    kinds: { price: "سعر مثال", quote: "رأي مريض مثال", payer: "طريقة دفع مثال", sample: "محتوى مثال", item: "سطر مثال", hint: "ملاحظة للمحرر", needs: "مستني بيانات" },
    why: { price: "سعر من القالب", quote: "مش كلام مريض حقيقي", payer: "مش من طرق الدفع اللي عندك", sample: "رقم أو كلام من القالب", item: "سطر من القالب", hint: "بتظهر في المحرر بس", needs: "بيظهر لما تضيف" },
    mine: "ده بتاعي", edit: "عدّل", publish: "انشر", back: "ارجع", none: "كل اللي في الصفحات بتاعك — جاهز للنشر.", more: "و{n} كمان",
  },
  en: {
    title: "Before publishing: these will not show on your site",
    lead: "These are the template's examples or parts waiting for your clinic's data. You see them here only; visitors will not, until you edit them or confirm they are yours.",
    kinds: { price: "Example price", quote: "Example review", payer: "Example way to pay", sample: "Example content", item: "Example line", hint: "Editor note", needs: "Waiting for data" },
    why: { price: "a template price", quote: "not a real patient's words", payer: "not one of your ways to pay", sample: "a template number or claim", item: "a template line", hint: "shows in the editor only", needs: "shows once you add" },
    mine: "It's mine", edit: "Edit", publish: "Publish", back: "Go back", none: "Everything on the pages is yours — ready to publish.", more: "and {n} more",
  },
};

let resolver: ((go: boolean) => void) | null = null;

/** Opens the panel; resolves true to publish, false to go back. Resolves true at once when nothing would be hidden. */
export function askPublish(): Promise<boolean> {
  // Editor notes alone never stop a publish (they are never on the site); they are listed with the rest.
  if (publishRows().every((r) => r.ex.kind === "hint")) return Promise.resolve(true);
  return new Promise((resolve) => {
    resolver = resolve;
    setState({ prepub: true });
  });
}

/** «ده بتاعي» on one row: the node's (or item's) example flag goes, in its page's draft (header / footer in the home's). */
function confirmRow(row: CheckRow): void {
  const at = row.ex.item !== undefined ? { list: row.ex.list ?? "items", item: row.ex.item } : undefined;
  const map = (n: Node | undefined): Node | undefined => {
    if (!n) return n;
    if (n.id === row.ex.id) return { ...n, props: confirmExample((n.props ?? {}) as Record<string, unknown>, at) as Node["props"] };
    return n.children ? { ...n, children: n.children.map((c) => map(c)!) } : n;
  };
  editDraft(row.pageId, (d) => ({ ...d, sections: d.sections.map((x) => map(x)!), ...(d.header ? { header: map(d.header) } : {}), ...(d.footer ? { footer: map(d.footer) } : {}) }), "confirm-example");
}

export function PublishCheck() {
  const open = useStore((s) => s.prepub);
  const ui = useStore((s) => s.ui);
  useStore((s) => s.working); // re-list after «ده بتاعي»
  const [all, setAll] = useState(false);
  if (!open) return null;
  const t = L[ui === "en" ? "en" : "ar"];
  const rows = publishRows();
  const finish = (go: boolean) => {
    setState({ prepub: false });
    setAll(false);
    resolver?.(go);
    resolver = null;
  };
  const shown = all ? rows : rows.slice(0, 12);
  const reason = (r: CheckRow) =>
    r.ex.kind === "needs" ? `${t.why.needs} ${(r.ex.missing ?? []).map((k) => FACT_LABEL[k]?.[ui === "en" ? "en" : "ar"] ?? k).join("، ")}` : t.why[r.ex.kind];
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={t.title}
      onKeyDown={(e) => { if (e.key === "Escape") { e.stopPropagation(); finish(false); } }}>
      <div className="ed-dialog-card ed-prepub">
        <h2>{t.title}</h2>
        <p className="ed-prepub-lead">{t.lead}</p>
        {rows.length ? (
          <ul className="ed-prepub-list">
            {shown.map((r, i) => (
              <li key={`${r.pageId}-${r.ex.id}-${r.ex.item ?? ""}-${i}`} className={"k-" + r.ex.kind}>
                <div className="what">
                  <span className="tag">{t.kinds[r.ex.kind]}</span>
                  <b>{r.ex.label || "—"}</b>
                  <small>{r.page} · {reason(r)}</small>
                </div>
                <div className="acts">
                  {r.ex.kind !== "needs" && r.ex.kind !== "hint" ? <button type="button" className="ed-btn" onClick={() => confirmRow(r)}>{t.mine}</button> : null}
                  <button type="button" className="ed-btn ghost" onClick={() => { finish(false); setState({ pageId: r.pageId, tab: "build", editing: null }); select(r.ex.id); }}>{t.edit}</button>
                </div>
              </li>
            ))}
          </ul>
        ) : <p>{t.none}</p>}
        {!all && rows.length > shown.length ? <button type="button" className="ed-link" onClick={() => setAll(true)}>{t.more.replace("{n}", String(rows.length - shown.length))}</button> : null}
        <div className="ed-row">
          <button type="button" className="ed-btn primary" autoFocus onClick={() => finish(true)}>{t.publish}</button>
          <button type="button" className="ed-btn" onClick={() => finish(false)}>{t.back}</button>
        </div>
      </div>
    </div>
  );
}
