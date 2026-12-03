// Settings tab: the site's languages, storage used of the clinic's 100 MB (by kind), custom code and the platform
// strip notes, the editor's language and the keyboard shortcuts.

import { useEffect } from "react";
import { storageUsage } from "./api.ts";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { clinicVertical, VERTICALS } from "../../src/index.ts";
import type { I18n, Node, PageDraftV2 } from "../../src/index.ts";
import { I18nInput, Row } from "./controls.tsx";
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
