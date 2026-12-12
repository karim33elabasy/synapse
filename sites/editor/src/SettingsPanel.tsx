// Settings tab: the site's languages, storage used of the clinic's 100 MB (by kind), custom code and the platform
// strip notes, the editor's language and the keyboard shortcuts.

import { useEffect, useState } from "react";
import { storageUsage } from "./api.ts";
import DomainPanel from "./DomainPanel.tsx";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { clinicVertical, GA4_ID, PAGE_SETTINGS, redirectErrors, REDIRECTS_MAX, redirectWarnings, VERTICALS } from "../../src/index.ts";
import type { I18n, Node, PageDraftV2, PageSettings } from "../../src/index.ts";
import { I18nInput, ImagePick, Row } from "./controls.tsx";
import { editDraft, homePage, setState, useStore, useT } from "./state.ts";
import { fmtBytes } from "./util.ts";

export function StorageMeter({ compact = false }: { compact?: boolean }) {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const st = useStore((s) => s.storage);
  useEffect(() => {
    if (!st) storageUsage().then((r) => setState({ storage: r })).catch(() => null);
  }, [st]);
  if (!st) return <p className="ed-hint small">{t.loading}</p>;
  const pct = Math.min(100, Math.round((st.total / Math.max(1, st.limit)) * 100));
  const kinds = ["site_media", "bill_photos", "brand", "other"] as const;
  return (
    <div className={"ed-meter" + (st.over ? " over" : pct > 85 ? " high" : "")}>
      <div className="ed-meter-bar" role="meter" aria-valuemin={0} aria-valuemax={st.limit} aria-valuenow={st.total} aria-label={t.storage}>
        {kinds.map((k) => <span key={k} className={"k-" + k} style={{ width: `${(st[k] / Math.max(1, st.limit)) * 100}%` }} />)}
      </div>
      <p className="ed-meter-t"><strong>{fill(t.storageOf, { used: fmtBytes(st.total, ui), limit: fmtBytes(st.limit, ui) })}</strong> · {pct}%</p>
      {!compact ? (
        <ul className="ed-meter-legend">
          {kinds.map((k) => <li key={k}><span className={"sw k-" + k} />{(t as Record<string, unknown>)["storage_" + k] as string}<em>{fmtBytes(st[k], ui)}</em></li>)}
        </ul>
      ) : null}
      {st.over ? <p className="ed-err small">{t.quotaErr}</p> : null}
    </div>
  );
}

const V_LABEL: Record<string, [string, string]> = {
  dental: ["أسنان", "Dental"], derma: ["جلدية وليزر", "Dermatology & laser"], pediatrics: ["أطفال", "Paediatrics"], physio: ["علاج طبيعي", "Physiotherapy"],
  eye: ["عيون", "Eye care"], ivf: ["خصوبة وحقن مجهري", "Fertility / IVF"], general: ["طب عام وباطنة", "General & internal medicine"], polyclinic: ["مجمع عيادات", "Polyclinic"],
};

/** The header element of the site (in the home page's header block), if any. */
function headerEl(d: PageDraftV2 | undefined): Node | null {
  const walk = (n: Node | undefined): Node | null => (!n ? null : n.type === "header" ? n : (n.children ?? []).map(walk).find(Boolean) ?? null);
  return walk(d?.header);
}

/**
 * Fix round: the clinic's specialty (template copy, pictures and claims follow it; inferred from the services and
 * doctors when not set) and the short name the header shows on phones (kept on the header block).
 */
function ClinicIdentity() {
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const working = useStore((s) => s.working);
  const home = homePage();
  if (!home) return null;
  const d = working[home.id];
  const set = (d?.page as { vertical?: string } | undefined)?.vertical;
  const guessed = clinicVertical(b.data, undefined);
  const hd = headerEl(d);
  const ar = ui !== "en";
  const setVertical = (v: string) => editDraft(home.id, (x) => {
    const p = { ...(x.page ?? {}) } as Record<string, unknown>;
    if (!v) delete p.vertical;
    else p.vertical = v;
    const out: PageDraftV2 = { ...x, page: p as PageDraftV2["page"] };
    if (!Object.keys(p).length) delete out.page;
    return out;
  }, "page:vertical");
  const setShort = (v: I18n | undefined) => editDraft(home.id, (x) => {
    const map = (n: Node): Node => {
      if (n.id !== hd?.id) return n.children ? { ...n, children: n.children.map(map) } : n;
      const props = { ...(n.props ?? {}) } as Record<string, unknown>;
      if (v) props.short_name = v;
      else delete props.short_name;
      return { ...n, props: props as Node["props"] };
    };
    return x.header ? { ...x, header: map(x.header) } : x;
  }, "header:short_name");
  return (
    <section className="ed-pages ed-pad">
      <h3>{ar ? "العيادة على الموقع" : "The clinic on the site"}</h3>
      <Row label={ar ? "تخصص العيادة" : "Clinic specialty"} hint={ar ? "الكلام والصور والوعود في القوالب بتمشي على التخصص ده." : "Template copy, pictures and claims follow it."}>
        <select className="ed-input" value={set ?? ""} onChange={(e) => setVertical(e.target.value)}>
          <option value="">{(ar ? "تلقائي: " : "Automatic: ") + V_LABEL[guessed][ar ? 0 : 1]}</option>
          {VERTICALS.map((v) => <option key={v} value={v}>{V_LABEL[v][ar ? 0 : 1]}</option>)}
        </select>
      </Row>
      {hd ? (
        <Row label={ar ? "اسم مختصر للموبايل" : "Short name on phones"} hint={ar ? "بيظهر في الهيدر على الموبايل بدل الاسم الطويل (مثلًا «هالة للجلدية»)." : "Shown in the phone header instead of the long name."}>
          <I18nInput value={(hd.props as Record<string, unknown> | undefined)?.short_name} max={24} onChange={setShort} />
        </Row>
      ) : null}
    </section>
  );
}

/**
 * Spec 030: what the whole site carries — the browser-tab icon, Google Analytics, Google Search Console. Kept in the
 * home page's settings (saved and published with it); the Meta pixel stays in the app (Sites › Tracking).
 */
function SiteWide() {
  const s = useStore((x) => x);
  const ar = s.ui !== "en";
  const home = homePage(s);
  if (!home) return null;
  const ps = (s.working[home.id]?.page ?? {}) as PageSettings;
  const set = (k: keyof PageSettings, v: unknown) => editDraft(home.id, (x) => {
    const p = { ...(x.page ?? {}) } as Record<string, unknown>;
    if (v === undefined || v === "") delete p[k];
    else p[k] = v;
    const out = { ...x, page: p as PageSettings };
    if (!Object.keys(p).length) delete out.page;
    return out;
  }, "page:" + k);
  return (
    <section className="ed-pages ed-pad">
      <h3>{ar ? "الموقع كله" : "Whole site"}</h3>
      <Row label={PAGE_SETTINGS.favicon.label?.[s.ui] ?? "favicon"} hint={ar ? "صورة مربعة صغيرة بتظهر في تبويب المتصفح. من غيرها بنستخدم اللوجو." : "A small square picture shown on the browser tab. Without it the logo is used."}>
        <ImagePick value={ps.favicon} onChange={(v) => set("favicon", v)} />
      </Row>
      <CodeLine label="Google Analytics 4" placeholder="G-XXXXXXXXXX" value={ps.ga4} ok={GA4_ID} up
        hint={ar ? "رقم القياس من Google Analytics › Admin › Data streams. بيشتغل على الموقع المنشور بس (مش المعاينة)." : "The measurement id from Google Analytics › Admin › Data streams. Runs on the published site only (not the preview)."}
        bad={ar ? "الشكل الصحيح: G- وبعدها حروف وأرقام" : "Expected: G- followed by letters and digits"} onChange={(v) => set("ga4", v)} />
      <CodeLine label="Google Search Console" placeholder='<meta name="google-site-verification" content="…">' value={ps.gsc} ok={/^[A-Za-z0-9_-]{20,100}$/}
        hint={ar ? "الصق كود التأكيد (أو التاج كله) من Search Console › HTML tag، وانشر، وبعدين دوس Verify هناك." : "Paste the verification code (or the whole tag) from Search Console › HTML tag, publish, then press Verify there."}
        bad={ar ? "الصق الكود اللي جوه content=\"…\"" : "Paste the code inside content=\"…\""} onChange={(v) => set("gsc", v)} />
      <p className="ed-hint small">{ar ? "بيكسل ميتا وربطه بالإعلانات: من التطبيق › الموقع › التتبع." : "Meta pixel and ads: in the app › Site › Tracking."}</p>
    </section>
  );
}

/** Infra round: the error words of a redirect rule (src/redirects.ts codes). */
export const REDIRECT_ERR: Record<string, [string, string]> = {
  bad_from: ["لازم يبدأ بـ / ومن غير مسافات أو ? أو #", "Must start with / — no spaces, ? or #"],
  reserved_from: ["ده عنوان خاص بالنظام (/_… أو /media أو /assets أو /q) ومينفعش يتحوّل", "A system address (/_…, /media, /assets, /q) cannot be redirected"],
  home_from: ["مينفعش تحوّل الصفحة الرئيسية", "The home page cannot be redirected"],
  bad_to: ["اكتب عنوان في الموقع (يبدأ بـ /) أو رابط كامل يبدأ بـ https://", "A site address (starting with /) or a full https:// link"],
  bad_code: ["اختار 301 أو 302", "Pick 301 or 302"],
  duplicate: ["العنوان القديم ده متكرر", "This old address is listed twice"],
  loop: ["التحويلات دي بتلف في دايرة", "These redirects go round in a loop"],
  same: ["العنوان القديم هو هو الجديد", "The old and new address are the same"],
  too_many: ["أقصى حاجة 100 تحويل", "At most 100 redirects"],
  not_object: ["سطر مش مفهوم", "Unreadable rule"],
};

/**
 * Infra round: redirects — an old address of the site goes to a new one (a page, or a full https link), 301 for good or
 * 302 for now. Kept in the home page's settings and published with it; the Worker answers them before any page.
 */
function Redirects() {
  const s = useStore((x) => x);
  const ar = s.ui !== "en";
  const home = homePage(s);
  if (!home) return null;
  const list = ((s.working[home.id]?.page ?? {}) as PageSettings).redirects ?? [];
  const b = s.bundle!;
  const errs = redirectErrors(list, [`${b.site.subdomain}.${b.site.root_domain}`]);
  const warns = redirectWarnings(list, b.pages.map((p) => p.slug), b.site.extra_langs);
  const put = (next: NonNullable<PageSettings["redirects"]>) => editDraft(home.id, (x) => {
    const p = { ...(x.page ?? {}) } as Record<string, unknown>;
    if (next.length) p.redirects = next;
    else delete p.redirects;
    const out = { ...x, page: p as PageSettings };
    if (!Object.keys(p).length) delete out.page;
    return out;
  }, "page:redirects");
  const setRow = (i: number, patch: Partial<{ from: string; to: string; code: 301 | 302 }>) => put(list.map((r, j) => (j === i ? { ...r, ...patch } : r)));
  return (
    <section className="ed-pages ed-pad" data-k="redirects">
      <h3>{ar ? "تحويل العناوين" : "Redirects"}</h3>
      <p className="ed-hint small">{ar
        ? "لو عنوان صفحة اتغيّر أو عندك روابط قديمة متنشرة، حوّل الزائر للعنوان الجديد. 301 = نقل دائم (جوجل بينقل الترتيب)، 302 = مؤقت."
        : "When a page moved or old links are still out there, send visitors to the new address. 301 = moved for good (Google moves the ranking), 302 = for now."}</p>
      {list.length ? (
        <ul className="ed-redirects">
          {list.map((r, i) => {
            const e = errs.find((x) => x.i === i);
            const w = warns.filter((x) => x.i === i);
            return (
              <li key={i} className={e ? "bad" : ""}>
                <div className="ed-row">
                  <input className="ed-input" dir="ltr" aria-label={ar ? "العنوان القديم" : "Old address"} placeholder="/old-page" value={r.from} maxLength={200}
                    onChange={(ev) => setRow(i, { from: ev.target.value.trim() })} />
                  <span aria-hidden="true">{ar ? "←" : "→"}</span>
                  <input className="ed-input" dir="ltr" aria-label={ar ? "العنوان الجديد" : "New address"} placeholder="/new-page/ or https://…" value={r.to} maxLength={500}
                    onChange={(ev) => setRow(i, { to: ev.target.value.trim() })} />
                  <select className="ed-input" aria-label={ar ? "نوع التحويل" : "Kind"} value={r.code} onChange={(ev) => setRow(i, { code: Number(ev.target.value) === 302 ? 302 : 301 })}>
                    <option value={301}>301</option>
                    <option value={302}>302</option>
                  </select>
                  <button type="button" className="ed-iconbtn danger" title={ar ? "شيل" : "Remove"} aria-label={ar ? "شيل التحويل" : "Remove redirect"}
                    onClick={() => put(list.filter((_, j) => j !== i))}><Icon n="trash" size={14} /></button>
                </div>
                {e ? <p className="ed-err small">{(REDIRECT_ERR[e.code] ?? [e.code, e.code])[ar ? 0 : 1]}</p> : null}
                {w.map((x) => <p key={x.kind} className="ed-hint small">{x.kind === "hides_page"
                  ? (ar ? `فيه صفحة على ${x.slug} — التحويل هيغطي عليها` : `A page lives at ${x.slug} — the redirect hides it`)
                  : (ar ? `مفيش صفحة على ${x.slug}` : `No page at ${x.slug}`)}</p>)}
              </li>
            );
          })}
        </ul>
      ) : <p className="ed-hint small">{ar ? "مفيش تحويلات." : "No redirects."}</p>}
      <button type="button" className="ed-btn sm" disabled={list.length >= REDIRECTS_MAX}
        onClick={() => put([...list, { from: "", to: "/", code: 301 }])}><Icon n="plus" size={15} />{ar ? "ضيف تحويل" : "Add a redirect"}</button>
      {list.length >= REDIRECTS_MAX ? <p className="ed-hint small">{ar ? "وصلت لأقصى عدد (100)." : "The limit (100) is reached."}</p> : null}
    </section>
  );
}

/** A short code typed by hand: stored only when it has the right shape (the text stays here meanwhile). */
function CodeLine({ label, placeholder, value, ok, up, hint, bad, onChange }: { label: string; placeholder: string; value: string | undefined; ok: RegExp; up?: boolean; hint: string; bad: string; onChange: (v: string | undefined) => void }) {
  const [text, setText] = useState(value ?? "");
  const clean = (v: string) => {
    const m = /content\s*=\s*["']([^"']+)["']/.exec(v);
    const x = (m ? m[1] : v).trim();
    return up ? x.toUpperCase() : x;
  };
  const cur = clean(text);
  const wrong = cur !== "" && !ok.test(cur);
  return (
    <Row label={label} hint={wrong ? null : hint} err={wrong ? bad : null}>
      <input className={"ed-input" + (wrong ? " bad" : "")} dir="ltr" value={text} placeholder={placeholder} maxLength={300}
        onChange={(e) => {
          setText(e.target.value);
          const c = clean(e.target.value);
          if (!c) onChange(undefined);
          else if (ok.test(c)) onChange(c);
        }} onBlur={() => { if (!wrong) setText(cur); }} />
    </Row>
  );
}

export default function SettingsPanel() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const settings = (b.site.settings ?? {}) as { custom_code?: string; credit_footer?: string };
  const langs = [b.site.default_lang, ...b.site.extra_langs];
  return (
    <div className="ed-panel">
      <div className="ed-left-head"><h2>{t.tabSettings}</h2></div>
      <ClinicIdentity />
      <SiteWide />
      <Redirects />
      <DomainPanel />
      <section className="ed-pages ed-pad">
        <h3>{t.languages}</h3>
        <ul className="ed-langs">
          {langs.map((c) => {
            const l = b.languages.find((x) => x.code === c);
            return <li key={c}><Icon n="lang_switch" size={15} /><span lang={c}>{l?.name ?? c}</span><code dir="ltr">{c}</code>{c === b.site.default_lang ? <em>★</em> : null}</li>;
          })}
        </ul>
        <p className="ed-hint small">{t.langNote}</p>
      </section>
      <section className="ed-pages ed-pad">
        <h3>{t.storage}</h3>
        <StorageMeter />
        <button type="button" className="ed-btn sm" onClick={() => setState({ dialog: "media", mediaPick: null })}><Icon n="image" size={15} />{t.media}</button>
      </section>
      <section className="ed-pages ed-pad">
        <h3>{t.customCode}</h3>
        <p className="ed-note"><Icon n="code" size={14} />{settings.custom_code === "off" ? t.codeOff : t.customCodeNote}</p>
      </section>
      <section className="ed-pages ed-pad">
        <h3>{t.creditStrip}</h3>
        <p className="ed-note"><Icon n="lock" size={14} />{t.creditNote}</p>
      </section>
      <section className="ed-pages ed-pad">
        <h3>{t.uiLang}</h3>
        <div className="ed-seg">
          <button type="button" className={ui === "ar" ? "on" : ""} onClick={() => setState({ ui: "ar" })}>العربية</button>
          <button type="button" className={ui === "en" ? "on" : ""} onClick={() => setState({ ui: "en" })}>English</button>
        </div>
      </section>
      <section className="ed-pages ed-pad">
        <h3>{t.keyboard}</h3>
        <p className="ed-hint small">{t.shortcuts}</p>
      </section>
    </div>
  );
}
