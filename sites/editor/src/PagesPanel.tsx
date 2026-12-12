// Pages tab (spec 025 T109/T110): pages and landing pages (add from a template or blank, rename, address, order,
// duplicate, delete), each page's Google and sharing settings with a live Google-style snippet, and the site's global
// header and footer (they live on the home page and show on every page).

import { useState } from "react";
import { addSlugMove, heldLanding, newNode, PAGE_SETTINGS, PAGE_TEMPLATES, serviceLabel, TEMPLATES, soldService, validateSite } from "../../src/index.ts";
import { useTC } from "./i18n_c.ts";
import type { I18n, Node, PageDraftV2, PageSettings } from "../../src/index.ts";
import { addPage, ApiError, deletePage, orderPages, savePage } from "./api.ts";
import { askConfirm } from "./ask.tsx";
import { I18nInput, ImagePick, Row, Seg, Toggle } from "./controls.tsx";
import { valueLabel } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { flush } from "./save.ts";
import { currentPage, editDraft, getState, homePage, select, setState, toast, useStore, useT } from "./state.ts";
import { forestIds, mintId, reMint } from "./tree.ts";
import { freeSlug, i18nText, slugOf } from "./util.ts";

/** The first refusal code of an API error (for the strings' error list). */
const errText = (e: unknown) => (e instanceof ApiError ? e.errors[0]?.code ?? e.code : "error");

/** A page draft from a template's first page (fresh ids; the site header / footer only on the home page). */
export function templateDraft(key: string, home: boolean): PageDraftV2 {
  const tpl = TEMPLATES[key];
  const d = tpl.pages[0].draft as unknown as PageDraftV2;
  const used = new Set<string>();
  const out: PageDraftV2 = { schema: 2, sections: d.sections.map((s) => reMint(s, used)) };
  if (home && d.header) out.header = reMint(d.header, used);
  if (home && d.footer) out.footer = reMint(d.footer, used);
  if (d.page) out.page = structuredClone(d.page);
  return out;
}

export default function PagesPanel() {
  const t = useT();
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const [adding, setAdding] = useState<null | "page" | "landing">(null);
  const groups: [string, typeof b.pages][] = [[t.pages, b.pages.filter((p) => p.kind !== "landing")], [t.landing, b.pages.filter((p) => p.kind === "landing")]];
  const move = async (id: string, d: -1 | 1) => {
    const ids = b.pages.map((p) => p.id);
    const i = ids.indexOf(id), j = i + d;
    if (j < 0 || j >= ids.length || b.pages[j].slug === "" || b.pages[i].slug === "") return;
    [ids[i], ids[j]] = [ids[j], ids[i]];
    try {
      const r = await orderPages(b.site.draft_rev, ids);
      setState((s) => ({ bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev }, pages: ids.map((x) => s.bundle!.pages.find((y) => y.id === x)!) } }));
    } catch (e) {
      toast(`${t.failed} (${errText(e)})`, "warn");
    }
  };
  return (
    <div className="ed-panel">
      <div className="ed-left-head"><h2>{t.tabPages}</h2></div>
      {groups.map(([title, list]) => (
        <section key={title} className="ed-pages">
          <h3>{title}</h3>
          {list.map((p) => (
            <PageItem key={p.id} id={p.id} open={p.id === pageId} onMove={(d) => move(p.id, d)} />
          ))}
        </section>
      ))}
      <div className="ed-row wrap ed-pad">
        <button type="button" className="ed-btn primary" onClick={() => setAdding("page")}><Icon n="plus" size={15} />{t.addPage}</button>
        <button type="button" className="ed-btn" onClick={() => setAdding("landing")}><Icon n="plus" size={15} />{t.addLanding}</button>
      </div>
      {adding ? <AddPage kind={adding} close={() => setAdding(null)} /> : null}
      <PageTemplates />
      <GlobalChrome />
      <PageSettingsBox key={pageId} />
      {lang !== b.site.default_lang ? <p className="ed-hint ed-pad small">{t.language}: {b.languages.find((l) => l.code === lang)?.name}</p> : null}
    </div>
  );
}

function PageItem({ id, open, onMove }: { id: string; open: boolean; onMove: (d: -1 | 1) => void }) {
  const t = useT();
  const b = useStore((s) => s.bundle)!;
  const lang = useStore((s) => s.lang);
  const p = b.pages.find((x) => x.id === id)!;
  const [edit, setEdit] = useState(false);
  const [title, setTitle] = useState(p.title[lang] ?? "");
  const [slug, setSlug] = useState(p.slug);
  const [msg, setMsg] = useState<string | null>(null);
  // Infra round: a published site's page that changes its address keeps the old one working (offered, on by default).
  const [keepOld, setKeepOld] = useState(true);
  const ui = useStore((s) => s.ui);
  const moving = p.slug !== "" && slug !== p.slug && b.site.live_version != null;
  const name = p.slug === "" ? t.home : i18nText(p.title, lang, b.site.default_lang) || p.slug;
  const save = async () => {
    setMsg(null);
    const nt: I18n = { ...p.title, [lang]: title.trim() };
    if (!title.trim()) delete nt[lang];
    const idx = b.pages.findIndex((x) => x.id === id);
    const v = validateSite(b.site, b.pages.map((x) => ({ slug: x.id === id ? slug : x.slug, kind: x.kind, title: x.id === id ? nt : x.title, draft: { v: 1 as const, sections: [] } })), b.languages)
      .errors.filter((e) => e.path.startsWith(`pages[${idx}].slug`) || e.path.startsWith(`pages[${idx}].title`));
    if (v.length) return setMsg(t.errCodes[v[0].code] ?? v[0].code);
    try {
      await flush();
      const st = getState();
      const cur = st.bundle!.pages.find((x) => x.id === id)!;
      const r = await savePage(id, { rev: cur.rev, draft: st.working[id] ?? cur.draft, title: nt, ...(p.slug !== "" ? { slug } : {}) });
      setState((s) => ({
        bundle: { ...s.bundle!, pages: s.bundle!.pages.map((x) => (x.id === id ? { ...x, rev: r.rev, title: r.title, slug: r.slug, draft: s.working[id] } : x)) },
        saved: { ...s.saved, [id]: s.working[id] },
      }));
      if (moving && keepOld && r.slug !== p.slug) {
        const home = getState().bundle!.pages.find((x) => x.slug === "");
        if (home) {
          editDraft(home.id, (x) => {
            const ps = { ...(x.page ?? {}) } as PageSettings;
            ps.redirects = addSlugMove(ps.redirects, p.slug, r.slug);
            return { ...x, page: ps };
          }, "page:redirects");
        }
      }
      setMsg(t.pageSaved);
      setEdit(false);
    } catch (e) {
      setMsg(t.errCodes[errText(e)] ?? errText(e));
    }
  };
  const duplicate = async () => {
    try {
      await flush();
      const st = getState();
      const d = st.working[id];
      const copy: PageDraftV2 = { schema: 2, sections: d.sections.map((s) => reMint(s, new Set())) };
      if (d.page) copy.page = structuredClone(d.page);
      let n = 2;
      const base = (p.slug || "home").slice(0, 34);
      while (st.bundle!.pages.some((x) => x.slug === `${base}-${n}`)) n++;
      const r = await addPage({ site_rev: st.bundle!.site.draft_rev, kind: p.kind === "landing" ? "landing" : "page", slug: `${base}-${n}`, title: p.title, draft: copy });
      addLocal(r, copy);
    } catch (e) {
      toast(`${t.failed} (${errText(e)})`, "warn");
    }
  };
  const remove = async () => {
    if (!(await askConfirm(t.confirmDelete, { danger: true }))) return;
    try {
      const st = getState();
      const r = await deletePage(id, st.bundle!.site.draft_rev);
      setState((s) => {
        const pages = s.bundle!.pages.filter((x) => x.id !== id);
        return { bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev }, pages }, pageId: s.pageId === id ? pages[0].id : s.pageId, selected: [] };
      });
    } catch (e) {
      toast(`${t.failed} (${errText(e)})`, "warn");
    }
  };
  return (
    <div className={"ed-page" + (open ? " on" : "")}>
      <div className="ed-page-row">
        <button type="button" className="ed-page-open" onClick={async () => { await flush(); setState({ pageId: id, selected: [], tab: "pages" }); }}>
          <Icon n={p.slug === "" ? "home" : p.kind === "landing" ? "offer" : "pages"} size={16} />
          <span>{name}</span><code dir="ltr">/{p.slug}</code>
        </button>
        <span className="ed-page-act">
          {p.slug !== "" ? (
            <>
              <button type="button" className="ed-iconbtn" title={t.up} aria-label={t.up} onClick={() => onMove(-1)}><Icon n="up" size={14} /></button>
              <button type="button" className="ed-iconbtn" title={t.down} aria-label={t.down} onClick={() => onMove(1)}><Icon n="down" size={14} /></button>
            </>
          ) : null}
          <button type="button" className="ed-iconbtn" title={t.rename} aria-label={t.rename} onClick={() => setEdit(!edit)}><Icon n="rename" size={14} /></button>
          <button type="button" className="ed-iconbtn" title={t.duplicatePage} aria-label={t.duplicatePage} onClick={duplicate}><Icon n="copy" size={14} /></button>
          {p.slug !== "" ? <button type="button" className="ed-iconbtn danger" title={t.deletePage} aria-label={t.deletePage} onClick={remove}><Icon n="trash" size={14} /></button> : null}
        </span>
      </div>
      {edit ? (
        <div className="ed-box">
          <Row label={t.title}><input className="ed-input" value={title} maxLength={80} onChange={(e) => setTitle(e.target.value)} /></Row>
          {p.slug !== "" ? <Row label={t.slug} hint={t.slugHint}><input className="ed-input" dir="ltr" value={slug} maxLength={40} onChange={(e) => setSlug(e.target.value.toLowerCase())} /></Row> : null}
          {moving ? (
            <label className="ed-check">
              <input type="checkbox" checked={keepOld} onChange={(e) => setKeepOld(e.target.checked)} />
              {ui === "en" ? `Send visitors of the old address /${p.slug}/ to the new one (301)` : `حوّل زوار العنوان القديم /${p.slug}/ للعنوان الجديد (301)`}
            </label>
          ) : null}
          <div className="ed-row"><button type="button" className="ed-btn sm primary" onClick={save}>{t.save}</button>
            <button type="button" className="ed-btn sm ghost" onClick={() => setEdit(false)}>{t.cancel}</button></div>
        </div>
      ) : null}
      {msg ? <p className="ed-hint small ed-pad">{msg}</p> : null}
    </div>
  );
}

function addLocal(r: { id: string; slug: string; kind: string; title: I18n; position: number; rev: number; site_rev: number }, draft: PageDraftV2, open = true) {
  setState((s) => ({
    bundle: { ...s.bundle!, site: { ...s.bundle!.site, draft_rev: r.site_rev },
      pages: [...s.bundle!.pages, { id: r.id, slug: r.slug, kind: r.kind as "page", title: r.title, position: r.position, draft, rev: r.rev }] },
    working: { ...s.working, [r.id]: draft },
    saved: { ...s.saved, [r.id]: draft },
    ...(open ? { pageId: r.id, selected: [] } : {}),
  }));
}

/**
 * The inner pages of a whole-site template (every page but home: about, services, doctors, contact, privacy…), each
 * added as a new page with fresh ids where the site has no page at that address yet, so the template's menu leads
 * somewhere. The open page stays open. Returns the number of pages added.
 */
export async function addTemplatePages(key: string): Promise<number> {
  const tpl = TEMPLATES[key];
  if (!tpl) return 0;
  await flush();
  let n = 0;
  for (const pg of tpl.pages.slice(1)) {
    const st = getState();
    if (!pg.slug || st.bundle!.pages.some((x) => x.slug === pg.slug)) continue;
    const d = pg.draft as unknown as PageDraftV2;
    const used = new Set<string>();
    const draft: PageDraftV2 = { schema: 2, sections: d.sections.map((x) => reMint(x, used)), ...(d.page ? { page: structuredClone(d.page) } : {}) };
    const r = await addPage({ site_rev: st.bundle!.site.draft_rev, kind: pg.kind === "landing" ? "landing" : "page", slug: pg.slug, title: pg.title, draft });
    addLocal(r, draft, false);
    n++;
  }
  return n;
}

/** Whole-page templates (Phase C): each is added as a new page with fresh ids; nothing else changes. */
function PageTemplates() {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const [busy, setBusy] = useState<string | null>(null);
  const lib = useStore((s) => s.library);
  const thumbOf = (key: string | undefined) => (key ? lib?.find((r) => r.key === key)?.thumb : undefined);
  const use = async (key: string) => {
    const tpl = PAGE_TEMPLATES.find((x) => x.key === key)!;
    setBusy(key);
    try {
      await flush();
      const st = getState();
      const used = new Set<string>();
      const draft: PageDraftV2 = { ...structuredClone(tpl.draft), sections: tpl.draft.sections.map((x) => reMint(x, used)) };
      let slug = tpl.slug, n = 2;
      while (st.bundle!.pages.some((x) => x.slug === slug)) slug = `${tpl.slug}-${n++}`;
      const r = await addPage({ site_rev: st.bundle!.site.draft_rev, kind: tpl.kind, slug, title: tpl.title, draft });
      addLocal(r, draft);
      setState({ tab: "build" });
    } catch (e) {
      toast(`${t.failed} (${errText(e)})`, "warn");
    }
    setBusy(null);
  };
  // Fix round 5 (CRITIQUE5 P0-A): landings the clinic can sell first; the others are listed apart as unavailable with
  // the reason (a warning — the owner may still add one; it publishes only once the clinic sells its service).
  const data = useStore((s) => s.bundle?.data);
  const isOff = (x: (typeof PAGE_TEMPLATES)[number]) => !!data && !!heldLanding(data, x.draft.page);
  const ok = PAGE_TEMPLATES.filter((x) => !isOff(x));
  const off = PAGE_TEMPLATES.filter(isOff);
  const item = (x: (typeof PAGE_TEMPLATES)[number], held: string[] | null) => (
    <div key={x.key} className={"ed-ptpl-item" + (held ? " is-off" : "")}>
      {thumbOf(x.keys[0]) ? <img src={thumbOf(x.keys[0])} alt="" loading="lazy" onError={(e) => { (e.target as HTMLImageElement).style.visibility = "hidden"; }} />
        : <span className="ed-ptpl-ph"><Icon n={x.kind === "landing" ? "spark" : "pages"} size={26} /></span>}
      <div>
        <strong>{x.name[ui]}</strong><p className="ed-hint small">{x.description[ui]}</p>
        {held ? <p className="ed-ptpl-why small">{tc.pageTplNeeds.replace("{what}", held.map((k) => serviceLabel(k, ui)).join(" / "))}</p> : null}
      </div>
      <button type="button" className="ed-btn sm" disabled={!!busy} onClick={() => void use(x.key)} aria-label={`${tc.usePage}: ${x.name[ui]}`}>{busy === x.key ? t.loading : tc.usePage}</button>
    </div>
  );
  return (
    <section className="ed-pages ed-pad">
      <h3>{tc.templatesPages}</h3>
      <p className="ed-hint small">{tc.pageTemplateHint}</p>
      <div className="ed-ptpl">{ok.map((x) => item(x, null))}</div>
      {off.length ? (
        <>
          <h4 className="ed-ptpl-off-h">{tc.pageTplOff}</h4>
          <p className="ed-hint small">{tc.pageTplOffHint}</p>
          <div className="ed-ptpl off">{off.map((x) => item(x, heldLanding(data, x.draft.page)))}</div>
        </>
      ) : null}
    </section>
  );
}

function AddPage({ kind, close }: { kind: "page" | "landing"; close: () => void }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const lang = useStore((s) => s.lang);
  const [title, setTitle] = useState("");
  const [slug, setSlug] = useState("");
  const [tpl, setTpl] = useState<string>(kind === "landing" ? "landing_offer" : "");
  const [msg, setMsg] = useState<string | null>(null);
  const [touched, setTouched] = useState(false);
  const create = async () => {
    setMsg(null);
    const draft: PageDraftV2 = tpl ? templateDraft(tpl, false) : (() => {
      const used = new Set<string>();
      const sec = newNode("section", () => mintId(used));
      const h = newNode("heading", () => mintId(used));
      h.props = { ...h.props, text: { [lang]: title || t.newPageTitle }, level: "h1" };
      sec.children![0].children![0].children = [h];
      return { schema: 2, sections: [sec] } as PageDraftV2;
    })();
    try {
      await flush();
      const st = getState();
      const r = await addPage({ site_rev: st.bundle!.site.draft_rev, kind, slug: slug.trim(), title: title ? { [lang]: title } : {}, draft });
      addLocal(r, draft);
      close();
      setState({ tab: "build" });
    } catch (e) {
      setMsg(t.errCodes[errText(e)] ?? errText(e));
    }
  };
  return (
    <div className="ed-box ed-pad">
      <h3>{kind === "landing" ? t.addLanding : t.addPage}</h3>
      <Row label={t.title}><input className="ed-input" value={title} maxLength={80} onChange={(e) => {
        setTitle(e.target.value);
        // Spec 030: an Arabic title gives an address too (written in Latin letters), unless the owner typed one.
        if (!touched) setSlug(e.target.value.trim() ? freeSlug(e.target.value, (x) => getState().bundle!.pages.some((p) => p.slug === x)) : "");
      }} /></Row>
      <Row label={t.slug} hint={t.slugHint}><input className="ed-input" dir="ltr" value={slug} maxLength={40} placeholder="offer-may" onChange={(e) => { setTouched(true); setSlug(slugOf(e.target.value.replace(/\s+$/, "-")) + (/-$/.test(e.target.value) ? "-" : "")); }} /></Row>
      <Row label={t.templateFrom}>
        <div className="ed-chips wrap">
          <button type="button" className={!tpl ? "on" : ""} onClick={() => setTpl("")}>{t.blank}</button>
          {Object.entries(TEMPLATES).map(([k, x]) => <button type="button" key={k} className={tpl === k ? "on" : ""} onClick={() => setTpl(k)}>{x.name[ui] ?? k}</button>)}
        </div>
      </Row>
      {msg ? <p className="ed-err small">{msg}</p> : null}
      <div className="ed-row"><button type="button" className="ed-btn primary" disabled={!/^[a-z0-9](?:[a-z0-9-]{0,38}[a-z0-9])?$/.test(slug)} onClick={create}>{t.createPage}</button>
        <button type="button" className="ed-btn ghost" onClick={close}>{t.cancel}</button></div>
    </div>
  );
}

function GlobalChrome() {
  const t = useT();
  const s = useStore((x) => x);
  const home = homePage(s);
  if (!home) return null;
  const d = s.working[home.id];
  const chromeSection = (type: "header" | "footer"): Node => {
    const used = forestIds({ sections: d.sections, header: d.header, footer: d.footer });
    const sec = newNode("section", () => mintId(used));
    sec.props = { ...sec.props, width: "wide" };
    sec.children![0].children![0].children = [newNode(type, () => mintId(used))];
    return sec;
  };
  const go = (id: string) => {
    setState({ tab: "build" });
    select(id);
    import("./engine.ts").then(({ engine }) => setTimeout(() => engine.reveal(id, false), 50));
  };
  return (
    <section className="ed-pages">
      <h3>{t.globalChrome}</h3>
      <div className="ed-row wrap ed-pad">
        {d.header ? <button type="button" className="ed-btn sm" onClick={() => go(d.header!.id)}><Icon n="header" size={15} />{t.editHeader}</button>
          : <button type="button" className="ed-btn sm" onClick={() => editDraft(home.id, (x) => ({ ...x, header: chromeSection("header") }))}><Icon n="plus" size={15} />{t.addHeader}</button>}
        {d.footer ? <button type="button" className="ed-btn sm" onClick={() => go(d.footer!.id)}><Icon n="footer" size={15} />{t.editFooter}</button>
          : <button type="button" className="ed-btn sm" onClick={() => editDraft(home.id, (x) => ({ ...x, footer: chromeSection("footer") }))}><Icon n="plus" size={15} />{t.addFooter}</button>}
      </div>
    </section>
  );
}

function PageSettingsBox() {
  const t = useT();
  const s = useStore((x) => x);
  const ui = s.ui;
  const page = currentPage(s);
  if (!page) return null;
  const d = s.working[page.id];
  const ps: PageSettings = d.page ?? {};
  const set = (k: keyof PageSettings, v: unknown) => editDraft(page.id, (x) => {
    const p = { ...(x.page ?? {}) } as Record<string, unknown>;
    if (v === undefined || v === "") delete p[k];
    else p[k] = v;
    const out: PageDraftV2 = { ...x, page: p as PageSettings };
    if (!Object.keys(p).length) delete out.page;
    return out;
  }, "page:" + k);
  const def = s.bundle!.site.default_lang;
  const clinic = i18nText(s.bundle!.data.clinic.name, s.lang, def);
  const ptitle = i18nText(page.title, s.lang, def);
  const title = i18nText(ps.seo_title, s.lang, def) || (page.slug === "" ? clinic : `${ptitle} | ${clinic}`);
  const desc = i18nText(ps.seo_desc, s.lang, def);
  const url = `${s.bundle!.site.subdomain}.${s.bundle!.site.root_domain}${page.slug ? " › " + page.slug : ""}`;
  return (
    <section className="ed-pages ed-pad">
      <h3>{t.seo} · {page.slug === "" ? t.home : ptitle || page.slug}</h3>
      <div className="ed-snippet" aria-label={t.snippet} dir={s.bundle!.languages.find((l) => l.code === s.lang)?.dir}>
        <span className="url" dir="ltr">{url}</span>
        <span className="title">{title.slice(0, 70)}</span>
        <span className="desc">{desc ? desc.slice(0, 160) : <em>{t.chk_seo}</em>}</span>
        {ps.noindex ? <span className="noidx"><Icon n="eyeOff" size={13} />{t.noindex}</span> : null}
      </div>
      <Row label={PAGE_SETTINGS.seo_title.label?.[ui] ?? ""}><I18nInput value={ps.seo_title} max={70} onChange={(v) => set("seo_title", v)} /></Row>
      <Row label={PAGE_SETTINGS.seo_desc.label?.[ui] ?? ""}><I18nInput value={ps.seo_desc} max={160} multiline onChange={(v) => set("seo_desc", v)} /></Row>
      <Row label={t.ogImage}><ImagePick value={ps.og_image} onChange={(v) => set("og_image", v)} /></Row>
      <Toggle label={t.noindex} value={ps.noindex === true} onChange={(v) => set("noindex", v || undefined)} />
      <Row label={t.chrome}>
        <Seg label={t.chrome} value={ps.chrome ?? (page.kind === "landing" ? "minimal" : "full")} values={["full", "minimal", "none"] as const}
          labels={(v) => (t as Record<string, unknown>)["chrome_" + v] as string} onChange={(v) => set("chrome", v)} />
      </Row>
      <Toggle label={t.dock} value={ps.dock !== false} onChange={(v) => set("dock", v ? undefined : false)} />
      {page.slug !== "" && page.kind === "page" ? <Toggle label={PAGE_SETTINGS.nav.label?.[ui] ?? "nav"} value={ps.nav !== false} onChange={(v) => set("nav", v ? undefined : false)} /> : null}
      {page.kind === "landing" || ps.sells_match || ps.sells_service ? <SoldService ps={ps} set={set} /> : null}
      <p className="ed-hint small">{valueLabel(page.kind, ui)}</p>
    </section>
  );
}


/**
 * Fix round 2 (critique P0-1): «الخدمة اللي الصفحة بتبيعها». The landing's hero shows «يبدأ من X ج.م» from this
 * service's price (when prices are shown) and its H1 talks about the price only then. «تلقائي» = the first service whose
 * name matches the template's keywords.
 */
function SoldService({ ps, set }: { ps: PageSettings; set: (k: keyof PageSettings, v: unknown) => void }) {
  const s = useStore((x) => x);
  const ar = s.ui !== "en";
  const data = s.bundle!.data;
  const def = s.bundle!.site.default_lang;
  const sold = soldService(data, ps);
  const auto = soldService(data, { sells_match: ps.sells_match, sells_vertical: ps.sells_vertical });
  const showPrices = data.show_prices !== false;
  const price = (v: { price?: number | null }) => (showPrices && v.price ? ` — ${v.price.toLocaleString("en")} ${ar ? "ج.م" : "EGP"}` : "");
  return (
    <div className="ed-sold">
      <Row label={ar ? "الخدمة اللي الصفحة بتبيعها" : "The service this page sells"}>
        <select className="ed-input" value={ps.sells_service ?? ""} onChange={(e) => set("sells_service", e.target.value || undefined)}>
          <option value="">{(ar ? "تلقائي: " : "Automatic: ") + (auto ? i18nText(auto.name, s.lang, def) : ar ? "مفيش خدمة مطابقة" : "no matching service")}</option>
          {(data.services ?? []).map((v) => <option key={v.id} value={v.id}>{i18nText(v.name, s.lang, def) + price(v)}</option>)}
        </select>
      </Row>
      <p className="ed-hint small">{ps.sells_bundle
        ? (ar ? "الصفحة دي باقة: سعرها هو سعر العرض اللي تكتبه أنت («ده عرضي»). من غيره الصفحة بتعرض اللي في الباقة من غير رقم." : "This page is a bundle: its price is the offer price you type («This is my offer»). Without it the page lists what is included, with no number.")
        : !sold
        ? (ar ? "اختار الخدمة اللي الصفحة بتبيعها: من غيرها الصفحة مش هتذكر سعر، والعنوان بيتكتب من غير اسم خدمة." : "Pick the service this page sells: without it the page states no price and the headline names no service.")
        : sold.price && showPrices
        ? (ar ? `أول الصفحة هيقول «يبدأ من ${sold.price.toLocaleString("en")} ج.م». أرقام العرض (السعر قبل، لحد إمتى، التقسيط) بتظهر بس لما تكتبها.` : `The top of the page says «from ${sold.price.toLocaleString("en")} EGP». Offer numbers show only once you type them.`)
        : (ar ? "الخدمة دي مالهاش سعر ظاهر — الصفحة هتتكلم من غير سعر. ضيف السعر في الخدمات لو عايزه يظهر." : "This service has no shown price — the page will not state one. Add a price in services to show it.")}</p>
    </div>
  );
}
