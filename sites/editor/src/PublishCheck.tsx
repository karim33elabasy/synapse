// The pre-publish panel (fix round, critique P0-3…P0-6): what the published site will NOT show, and why — template
// examples (prices, quotes, stats, dates, claims), parts that wait for clinic data («بيظهر لما تضيف تقييمك»), and the
// editor-only notes. Each example row offers «ده بتاعي» (confirm it as the clinic's own: it then publishes) and «عدّل»
// (go to it on its page). Publishing is never blocked: what is listed simply stays off the live site. A second list
// warns about texts and clinic names that have no translation for an extra language (they show in Arabic there).

import { useState } from "react";
import { claimsToFix, confirmExample, draftClaims, examplesIn, FACT_LABEL, heldLanding, redirectErrors, redirectWarnings, render, serviceLabel, siteFacts, soldService } from "../../src/index.ts";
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

/**
 * Strings the extra language pages would show in the default language: texts on the pages (not editor notes or
 * examples, which never publish) and the clinic's service / doctor / branch names. A warning, never a block.
 */
export interface Untranslated { lang: string; pages: { pageId: string; page: string; n: number }[]; names: string[] }
const LANG_KEY = /^[a-z]{2}$/;
function countMissing(v: unknown, def: string, lang: string, depth = 0): number {
  if (!v || typeof v !== "object" || depth > 8) return 0;
  if (Array.isArray(v)) return v.reduce((n, x) => n + countMissing(x, def, lang, depth + 1), 0);
  const o = v as Record<string, unknown>;
  if (o.example === true || o.hint === true) return 0;
  const keys = Object.keys(o);
  if (keys.length && typeof o[def] === "string" && keys.every((k) => LANG_KEY.test(k) || k === "v")) {
    return (o[def] as string).trim() && !(typeof o[lang] === "string" && (o[lang] as string).trim()) ? 1 : 0;
  }
  return keys.filter((k) => k !== "by_vertical" && k !== "style").reduce((n, k) => n + countMissing(o[k], def, lang, depth + 1), 0);
}
export function untranslated(): Untranslated[] {
  const s = getState();
  const b = s.bundle;
  if (!b) return [];
  const def = b.site.default_lang;
  return b.site.extra_langs.filter((l) => l !== def).map((lang) => {
    const home = b.pages.find((p) => p.slug === "");
    const pages = b.pages.flatMap((p) => {
      const d = s.working[p.id];
      if (!d) return [];
      const chrome = p === home ? [d.header, d.footer] : [];
      const n = countMissing([...(d.sections ?? []), ...chrome], def, lang);
      return n ? [{ pageId: p.id, page: i18nText(p.title, s.ui, "ar") || (p.slug ? "/" + p.slug : s.ui === "en" ? "Home" : "الرئيسية"), n }] : [];
    });
    const data = b.data as unknown as Record<string, { name?: Record<string, string> }[] | undefined>;
    const names = (["services", "doctors", "branches"] as const).flatMap((k) => (data[k] ?? [])
      .filter((x) => x.name && (x.name[def] ?? "").trim() && !(x.name[lang] ?? "").trim()).map((x) => x.name![def]));
    return { lang, pages, names };
  }).filter((u) => u.pages.length || u.names.length);
}

/**
 * Fix round 2 (critique P0-2): claims the published pages would still make without the clinic's data behind them —
 * text the owner typed that says «واتساب» with no WhatsApp number, «معقّمة» without the «أدوات معقّمة» promise… (the
 * template's own claims are already bound to the facts and drop by themselves). A warning, never a block.
 */
export interface ClaimRow { pageId: string; page: string; phrase: string; needs: string }
export function claimRows(): ClaimRow[] {
  const s = getState();
  const b = s.bundle;
  if (!b) return [];
  const def = b.site.default_lang;
  try {
    const pages = b.pages.map((p) => ({ slug: p.slug, kind: p.kind, title: p.title, draft: s.working[p.id] ?? p.draft }));
    const files = render({ ...b.site, extra_langs: [] } as never, pages as never, b.data, { languages: b.languages } as never);
    const out: ClaimRow[] = [];
    for (const p of b.pages) {
      // Fix round 4 (CRITIQUE4 P0-2): a landing for a treatment the clinic does not offer is left out of the site.
      const held = p.slug ? heldLanding(b.data, (s.working[p.id] ?? p.draft)?.page) : null;
      if (held) {
        const nm = i18nText(p.title, s.ui, def) || "/" + p.slug;
        const what = held.map((t) => serviceLabel(t, s.ui)).join(s.ui === "en" ? " / " : " / ");
        out.push({ pageId: p.id, page: nm, phrase: s.ui === "en" ? `This page sells ${what}, which is not among your services — it will not be published` : `الصفحة دي بتبيع ${what} ومش من خدماتك — مش هتتنشر`,
          needs: s.ui === "en" ? "Add the service in the clinic's services, or pick one in Page settings → the service this page sells" : "ضيف الخدمة في خدمات العيادة، أو اختار خدمة من إعدادات الصفحة ← الخدمة اللي الصفحة بتبيعها" });
        continue;
      }
      const f = files.find((x) => x.path === (p.slug ? `${p.slug}/index.html` : "index.html"));
      if (!f) continue;
      const html = String(f.body);
      const main = html.slice(html.indexOf("<main"), html.indexOf("</main>"));
      const text = main.replace(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>/g, " ").replace(/<[^>]+>/g, " ").replace(/&[a-z]+;|&#\d+;/g, " ").replace(/\s+/g, " ");
      const name = i18nText(p.title, s.ui, def) || (p.slug ? "/" + p.slug : s.ui === "en" ? "Home" : "الرئيسية");
      for (const c of claimsToFix(text, b.data, s.ui === "en" ? "en" : "ar")) out.push({ pageId: p.id, page: name, ...c });
      // Fix round 3 (CRITIQUE3 P0-2): the owner's own lines that read like a claim (a device, «every patient», a duration…).
      const known = new Set(out.map((x) => x.phrase));
      for (const c of draftClaims(s.working[p.id] ?? p.draft, s.ui === "en" ? "en" : "ar")) {
        if ([...known].some((k) => k.includes(c.phrase.slice(0, 20)))) continue;
        out.push({ pageId: p.id, page: name, phrase: c.phrase, needs: s.ui === "en" ? "check it is true of your clinic (or switch on the matching promise in Trust data)" : "اتأكد إنها حقيقية عن عيادتك (أو فعّل الوعد ده في بيانات الثقة)" });
      }
      // Fix round 3 (CRITIQUE3 P0-3): a landing that sells nothing yet — ask the owner to pick its service.
      const ps = (s.working[p.id] ?? p.draft)?.page as Record<string, unknown> | undefined;
      if (p.kind === "landing" && ps && typeof ps.sells_match === "string" && !ps.sells_bundle && !soldService(b.data, ps)) {
        out.push({ pageId: p.id, page: name, phrase: s.ui === "en" ? "The page names no service and states no price" : "الصفحة مش مربوطة بخدمة ومش هتذكر سعر",
          needs: s.ui === "en" ? "Page settings → the service this page sells" : "إعدادات الصفحة ← الخدمة اللي الصفحة بتبيعها" });
      }
    }
    return out;
  } catch {
    return [];
  }
}

/**
 * Infra round: the redirects this publish puts live (home page settings) and what deserves a look — a rule on the address
 * of an existing page (it hides the page), a rule to a page the site does not have, a rule the validator refuses.
 */
export interface RedirectSummary { n: number; rows: { from: string; to: string; code: number; note: string | null }[]; issues: number }
export function redirectSummary(): RedirectSummary {
  const s = getState();
  const b = s.bundle;
  const home = b?.pages.find((p) => p.slug === "");
  const list = (home ? (s.working[home.id]?.page as { redirects?: { from: string; to: string; code: number }[] } | undefined)?.redirects : undefined) ?? [];
  if (!b || !list.length) return { n: 0, rows: [], issues: 0 };
  const en = s.ui === "en";
  const errs = redirectErrors(list, [`${b.site.subdomain}.${b.site.root_domain}`]);
  const warns = redirectWarnings(list, b.pages.map((p) => p.slug), b.site.extra_langs);
  const rows = list.map((r, i) => {
    const e = errs.find((x) => x.i === i);
    const w = warns.find((x) => x.i === i);
    const note = e ? (en ? `not valid (${e.code}) — fix it in Settings › Redirects` : `مش صالح (${e.code}) — صلّحه من الإعدادات › تحويل العناوين`)
      : w?.kind === "hides_page" ? (en ? `a page lives at ${w.slug}: visitors will not reach it` : `فيه صفحة على ${w.slug}: الزوار مش هيوصلولها`)
      : w ? (en ? `no page at ${w.slug}` : `مفيش صفحة على ${w.slug}`) : null;
    return { from: r.from, to: r.to, code: r.code, note };
  });
  return { n: list.length, rows, issues: rows.filter((r) => r.note).length };
}

const L = {
  ar: {
    title: "قبل النشر: الحاجات دي مش هتظهر على موقعك",
    lead: "دي أمثلة من القالب أو أجزاء مستنية بيانات العيادة. هتفضل ظاهرة لك هنا بس، ومش هتظهر للزوار لحد ما تعدّلها أو تأكّد إنها بتاعتك.",
    kinds: { price: "سعر مثال", quote: "رأي مريض مثال", payer: "طريقة دفع مثال", sample: "محتوى مثال", item: "سطر مثال", hint: "ملاحظة للمحرر", needs: "مستني بيانات" },
    why: { price: "سعر من القالب", quote: "مش كلام مريض حقيقي", payer: "مش من طرق الدفع اللي عندك", sample: "رقم أو كلام من القالب", item: "سطر من القالب", hint: "بتظهر في المحرر بس", needs: "بيظهر لما تضيف" },
    mine: "ده بتاعي", edit: "عدّل", publish: "انشر", back: "ارجع", none: "كل اللي في الصفحات بتاعك — جاهز للنشر.", more: "و{n} كمان",
    clTitle: "كلام محتاج بيانات العيادة", clLead: "الجمل دي بتوعد بحاجة مش موجودة في بيانات العيادة. عدّلها أو ضيف البيانات قبل ما تنشر:", clTag: "وعد", clNeeds: "محتاج",
    trTitle: "نصوص من غير ترجمة ({lang})", trLead: "الصفحات دي هتظهر بالعربي في النسخة {lang} لحد ما تكتب الترجمة:", trTexts: "{n} نص", trNames: "أسماء من غير ترجمة (من بيانات العيادة): ",
  },
  en: {
    title: "Before publishing: these will not show on your site",
    lead: "These are the template's examples or parts waiting for your clinic's data. You see them here only; visitors will not, until you edit them or confirm they are yours.",
    kinds: { price: "Example price", quote: "Example review", payer: "Example way to pay", sample: "Example content", item: "Example line", hint: "Editor note", needs: "Waiting for data" },
    why: { price: "a template price", quote: "not a real patient's words", payer: "not one of your ways to pay", sample: "a template number or claim", item: "a template line", hint: "shows in the editor only", needs: "shows once you add" },
    mine: "It's mine", edit: "Edit", publish: "Publish", back: "Go back", none: "Everything on the pages is yours — ready to publish.", more: "and {n} more",
    clTitle: "Claims that need the clinic's data", clLead: "These lines promise something the clinic's data does not back. Edit them or add the data before publishing:", clTag: "Claim", clNeeds: "needs",
    trTitle: "Untranslated text ({lang})", trLead: "These pages will show Arabic on the {lang} version until you add the translation:", trTexts: "{n} texts", trNames: "Names without a translation (clinic data): ",
  },
};

let resolver: ((go: boolean) => void) | null = null;

/** Opens the panel; resolves true to publish, false to go back. Resolves true at once when nothing would be hidden. */
export function askPublish(): Promise<boolean> {
  // Editor notes alone never stop a publish (they are never on the site); they are listed with the rest.
  if (publishRows().every((r) => r.ex.kind === "hint") && !untranslated().length && !claimRows().length && !redirectSummary().issues) return Promise.resolve(true);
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
  const tr = untranslated();
  const cl = claimRows();
  const rd = redirectSummary();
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
        {cl.length ? (
          <div className="ed-prepub-tr" data-k="claims">
            <h3>{t.clTitle}</h3>
            <p className="ed-prepub-lead">{t.clLead}</p>
            <ul className="ed-prepub-list">
              {cl.slice(0, 12).map((c, i) => (
                <li key={`${c.pageId}-${i}`} className="k-claim">
                  <div className="what"><span className="tag">{t.clTag}</span><b>«{c.phrase}»</b><small>{c.page} · {t.clNeeds}: {c.needs}</small></div>
                  <div className="acts"><button type="button" className="ed-btn ghost" onClick={() => { finish(false); setState({ pageId: c.pageId, tab: "build", editing: null }); }}>{t.edit}</button></div>
                </li>
              ))}
            </ul>
          </div>
        ) : null}
        {rd.n ? (
          <div className="ed-prepub-tr" data-k="redirects">
            <h3>{ui === "en" ? `Redirects (${rd.n})` : `تحويل العناوين (${rd.n})`}</h3>
            <ul className="ed-prepub-list">
              {rd.rows.slice(0, 12).map((r, i) => (
                <li key={i} className={r.note ? "k-claim" : "k-tr"}>
                  <div className="what"><span className="tag">{r.code}</span><b dir="ltr">{r.from} → {r.to}</b>{r.note ? <small>{r.note}</small> : null}</div>
                  {r.note ? <div className="acts"><button type="button" className="ed-btn ghost" onClick={() => { finish(false); setState({ tab: "settings" }); }}>{t.edit}</button></div> : null}
                </li>
              ))}
            </ul>
            {rd.rows.length > 12 ? <p className="ed-hint small">{t.more.replace("{n}", String(rd.rows.length - 12))}</p> : null}
          </div>
        ) : null}
        {tr.map((u) => {
          const ln = u.lang.toUpperCase();
          return (
            <div key={u.lang} className="ed-prepub-tr" data-k="untranslated">
              <h3>{t.trTitle.replace("{lang}", ln)}</h3>
              {u.pages.length ? <p className="ed-prepub-lead">{t.trLead.replace("{lang}", ln)}</p> : null}
              {u.pages.length ? (
                <ul className="ed-prepub-list">
                  {u.pages.map((pg) => (
                    <li key={pg.pageId} className="k-tr">
                      <div className="what"><span className="tag">{ln}</span><b>{pg.page}</b><small>{t.trTexts.replace("{n}", String(pg.n))}</small></div>
                      <div className="acts"><button type="button" className="ed-btn ghost" onClick={() => { finish(false); setState({ pageId: pg.pageId, tab: "build", editing: null }); }}>{t.edit}</button></div>
                    </li>
                  ))}
                </ul>
              ) : null}
              {u.names.length ? <p className="ed-hint small">{t.trNames}{u.names.slice(0, 8).join("، ")}{u.names.length > 8 ? ` +${u.names.length - 8}` : ""}</p> : null}
            </div>
          );
        })}
        <div className="ed-row">
          <button type="button" className="ed-btn primary" autoFocus onClick={() => finish(true)}>{t.publish}</button>
          <button type="button" className="ed-btn" onClick={() => finish(false)}>{t.back}</button>
        </div>
      </div>
    </div>
  );
}
