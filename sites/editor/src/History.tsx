// Version history of the open page (spec 025 T304; lazy): saved drafts (autosave snapshots every 10 minutes and named
// checkpoints, `site_draft_history`) and the site's published versions (last 20, who / when, which one is live). Pick
// one to compare it side by side with what you are editing, at the same device width; restore a draft (an ordinary
// edit: undo brings the current one back) or ask the app to roll the published site back (`POST /_admin/rollback`
// with the member's JWT; the editor session cannot publish).

import { useEffect, useMemo, useRef, useState } from "react";
import { BP_DEVICE, upgradePages } from "../../src/index.ts";
import type { Node, PageDraft, PageDraftV2 } from "../../src/index.ts";
import { ApiError, historyGet, historyList, historySave, versionPage } from "./api.ts";
import type { HistoryList } from "./api.ts";
import { inHost, onHost, toHost } from "./bridge.ts";
import { ROLLBACK_TIMEOUT_MS, rollbackOutcome } from "./rollback.ts";
import { previewDoc } from "./Dialogs.tsx";
import { fill } from "./i18n.ts";
import { useTC } from "./i18n_c.ts";
import { Icon } from "./icons.tsx";
import { flush } from "./save.ts";
import { currentPage, editDraft, setState, toast, useStore, useT } from "./state.ts";
import { fmtBytes } from "./util.ts";

type Pick = { kind: "draft"; id: string } | { kind: "version"; number: number };
interface Loaded { draft: PageDraftV2; header?: Node; footer?: Node; found: boolean; label: string }

const asV2 = (d: unknown, slug: string, kind: string, style?: string): PageDraftV2 => {
  const [p] = upgradePages([{ id: "x", slug, kind: kind as "home", draft: d as PageDraft }], style);
  return p.draft as PageDraftV2;
};

export default function HistoryDialog() {
  const t = useT();
  const tc = useTC();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle)!;
  const working = useStore((s) => s.working);
  const pageId = useStore((s) => s.pageId)!;
  const lang = useStore((s) => s.lang);
  const device = useStore((s) => s.device);
  const page = currentPage()!;
  const [list, setList] = useState<HistoryList | null>(null);
  const [off, setOff] = useState(false);
  const [pick, setPick] = useState<Pick | null>(null);
  const [loaded, setLoaded] = useState<Loaded | null>(null);
  const [name, setName] = useState("");
  const [width, setWidth] = useState(BP_DEVICE[device]);
  const close = () => setState({ dialog: null });
  const style = (b.site.theme as { style?: string } | undefined)?.style;
  const reload = () => historyList(pageId).then(setList).catch((e) => { setOff(e instanceof ApiError && (e.code === "not_found" || e.status === 404)); setList({ drafts: [], versions: [], live_version: null, state: "" }); });
  useEffect(() => {
    void flush().then(reload);
  }, [pageId]);
  // One rollback request at a time: the app's answer (or its silence for ROLLBACK_TIMEOUT_MS) ends it.
  const [pending, setPending] = useState<number | null>(null);
  const timer = useRef<number>(0);
  const settle = () => { window.clearTimeout(timer.current); setPending(null); };
  useEffect(() => () => window.clearTimeout(timer.current), []);
  useEffect(() => onHost((m) => {
    const out = rollbackOutcome(m);
    if (!out) return;
    settle();
    if (out === "done" && m.type === "rolled_back") { toast(`${tc.live}: ${m.number}`, "ok"); void reload(); }
    if (out === "failed" && m.type === "rollback_failed") toast(`${t.failed} (${m.code})`, "warn");
    // "quiet": the owner cancelled in the app; nothing to say.
  }), []);
  useEffect(() => {
    if (!pick) return setLoaded(null);
    const fail = () => setLoaded(null);
    if (pick.kind === "draft") {
      historyGet(pick.id).then((r) => setLoaded({ draft: asV2(r.draft, page.slug, page.kind, style), found: true, label: r.name || (r.kind === "auto" ? tc.auto : tc.checkpoint) })).catch(fail);
    } else {
      versionPage(pick.number, page.slug).then((r) => setLoaded({
        draft: r.found ? asV2(r.draft, page.slug, r.kind ?? page.kind, style) : { schema: 2, sections: [] },
        header: (r.header ?? undefined) as Node | undefined, footer: (r.footer ?? undefined) as Node | undefined, found: r.found, label: `#${pick.number}`,
      })).catch(fail);
    }
  }, [pick]);
  const docs = useMemo(() => {
    const mk = (d: PageDraftV2, chrome?: { header?: Node; footer?: Node }) => {
      const pages = b.pages.map((p) => {
        let dr = (p.id === pageId ? d : working[p.id] ?? p.draft) as PageDraftV2;
        if (chrome && p.slug === "" && (chrome.header || chrome.footer)) dr = { ...dr, header: chrome.header ?? dr.header, footer: chrome.footer ?? dr.footer };
        return { slug: p.slug, kind: p.kind, title: p.title, draft: dr };
      });
      return previewDoc(b, pages, page.slug, lang);
    };
    return { now: mk(working[pageId]), then: loaded ? mk(loaded.draft, loaded) : "" };
  }, [loaded, working, lang, pageId]);
  const checkpoint = async () => {
    await flush();
    try {
      await historySave(pageId, "checkpoint", name.trim());
      setName("");
      toast(tc.checkpointSaved, "ok");
      void reload();
    } catch (e) {
      toast(e instanceof ApiError && e.status === 404 ? tc.historyOff : t.failed, "warn");
    }
  };
  const restore = () => {
    if (!loaded?.found) return;
    const d = structuredClone(loaded.draft);
    editDraft(pageId, () => d, "restore:" + JSON.stringify(pick));
    toast(tc.restored, "ok");
    close();
  };
  const rollback = (n: number) => {
    if (!inHost()) return toast(fill(tc.rollbackAsk, { n }) + " — " + t.publishHint, "info");
    if (pending !== null) return;
    toHost({ type: "rollback", number: n });
    setPending(n);
    window.clearTimeout(timer.current);
    timer.current = window.setTimeout(() => { setPending(null); toast(tc.rollbackNoAnswer, "warn"); }, ROLLBACK_TIMEOUT_MS);
    toast(fill(tc.rollbackAsk, { n }), "info");
  };
  const when = (at: string) => new Date(at).toLocaleString(ui === "ar" ? "ar-EG" : "en-GB", { dateStyle: "medium", timeStyle: "short" });
  const [boxW, setBoxW] = useState(520);
  const cmp = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = cmp.current;
    if (!el) return;
    const ro = new ResizeObserver(() => setBoxW(Math.max(200, (el.clientWidth - 14) / 2)));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  const scale = Math.min(1, boxW / width);
  return (
    <div className="ed-dialog" role="dialog" aria-modal="true" aria-label={tc.historyTitle} onKeyDown={(e) => e.key === "Escape" && close()}>
      <div className="ed-dialog-card history">
        <div className="ed-dialog-head">
          <h2><Icon n="history" />{tc.historyTitle}</h2>
          <form className="ed-row" onSubmit={(e) => { e.preventDefault(); void checkpoint(); }}>
            <input className="ed-input" value={name} maxLength={60} placeholder={tc.checkpointName} aria-label={tc.checkpointName} onChange={(e) => setName(e.target.value)} />
            <button type="submit" className="ed-btn primary"><Icon n="flag" size={15} />{tc.checkpoint}</button>
          </form>
          <div className="ed-seg icons" role="group" aria-label={t.screen}>
            {(["desktop", "tablet", "phone"] as const).map((d) => (
              <button type="button" key={d} aria-pressed={width === BP_DEVICE[d]} className={width === BP_DEVICE[d] ? "on" : ""} aria-label={t[d]} title={t[d]} onClick={() => setWidth(BP_DEVICE[d])}><Icon n={d} size={16} /></button>
            ))}
          </div>
          <button type="button" className="ed-iconbtn" aria-label={t.close} onClick={close}><Icon n="close" /></button>
        </div>
        <div className="ed-history-body">
          <nav className="ed-history-list" aria-label={tc.historyTitle}>
            {!list ? <p className="ed-hint">{t.loading}</p> : off ? <p className="ed-hint">{tc.historyOff}</p> : null}
            {list ? (
              <>
                <h3 className="ed-side-h">{tc.drafts}</h3>
                {!list.drafts.length ? <p className="ed-hint small">{tc.noHistory}</p> : null}
                {list.drafts.map((h) => (
                  <button type="button" key={h.id} className={"ed-hist" + (pick?.kind === "draft" && pick.id === h.id ? " on" : "")} aria-pressed={pick?.kind === "draft" && pick.id === h.id}
                    onClick={() => setPick({ kind: "draft", id: h.id })}>
                    <Icon n={h.kind === "checkpoint" ? "flag" : "save"} size={15} />
                    <span><strong>{h.name || (h.kind === "auto" ? tc.auto : tc.checkpoint)}</strong><em>{fill(tc.byAt, { by: h.by ?? "—", at: when(h.at) })} · {fmtBytes(h.bytes, ui)}</em></span>
                  </button>
                ))}
                <h3 className="ed-side-h">{tc.versions}</h3>
                {list.versions.map((v) => (
                  <button type="button" key={v.number} className={"ed-hist" + (pick?.kind === "version" && pick.number === v.number ? " on" : "")} aria-pressed={pick?.kind === "version" && pick.number === v.number}
                    onClick={() => setPick({ kind: "version", number: v.number })} disabled={!v.has_page}>
                    <Icon n="pages" size={15} />
                    <span><strong>#{v.number}{v.live ? <b className="ed-live"> · {tc.live}</b> : null}</strong><em>{fill(tc.byAt, { by: v.by ?? "—", at: when(v.at) })}{v.has_page ? "" : " · " + tc.pageMissing}</em></span>
                  </button>
                ))}
              </>
            ) : null}
          </nav>
          <div className="ed-compare" ref={cmp}>
            <figure>
              <figcaption>{loaded ? <><Icon n="compare" size={14} />{loaded.label}</> : tc.compare}</figcaption>
              <div className="ed-compare-frame" style={{ height: 540 }}>
                {loaded ? <iframe title={loaded.label} sandbox="allow-same-origin" srcDoc={docs.then} style={{ width, height: 540 / scale, transform: `scale(${scale})`, left: Math.max(0, (boxW - width * scale) / 2) }} /> : <p className="ed-hint">{tc.noHistory}</p>}
              </div>
              {loaded ? (
                <div className="ed-row wrap">
                  {pick?.kind === "draft" || loaded.found ? <button type="button" className="ed-btn primary sm" onClick={restore}><Icon n="undo" size={14} />{tc.restore}</button> : null}
                  {pick?.kind === "version" && !list?.versions.find((v) => v.number === pick.number)?.live ? (
                    <button type="button" className="ed-btn sm" disabled={pending !== null} aria-busy={pending !== null} onClick={() => rollback(pick.number)}><Icon n="history" size={14} />{pending !== null ? tc.rollbackWaiting : tc.rollback}</button>
                  ) : null}
                </div>
              ) : null}
            </figure>
            <figure>
              <figcaption><Icon n="eye" size={14} />{tc.nowLabel}</figcaption>
              <div className="ed-compare-frame" style={{ height: 540 }}>
                <iframe title={tc.nowLabel} sandbox="allow-same-origin" srcDoc={docs.now} style={{ width, height: 540 / scale, transform: `scale(${scale})`, left: Math.max(0, (boxW - width * scale) / 2) }} />
              </div>
            </figure>
          </div>
        </div>
      </div>
    </div>
  );
}

