// Settings tab: the site's languages, storage used of the clinic's 100 MB (by kind), custom code and the platform
// strip notes, the editor's language and the keyboard shortcuts.

import { useEffect } from "react";
import { storageUsage } from "./api.ts";
import { fill } from "./i18n.ts";
import { Icon } from "./icons.tsx";
import { setState, useStore, useT } from "./state.ts";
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

export default function SettingsPanel() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const settings = (b.site.settings ?? {}) as { custom_code?: string; credit_footer?: string };
  const langs = [b.site.default_lang, ...b.site.extra_langs];
  return (
    <div className="ed-panel">
      <div className="ed-left-head"><h2>{t.tabSettings}</h2></div>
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
