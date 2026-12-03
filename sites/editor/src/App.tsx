// The editor page (spec 025 Phase B): a slim top bar, the dark left panel, the canvas and the context inspector, plus
// the dialogs. Keyboard shortcuts and the bridge to the SYNAPSE app live here.

import { lazy, Suspense, useEffect, useState } from "react";
import { BP_DEVICE, examplesIn } from "../../src/index.ts";
import type { Bp } from "../../src/index.ts";
import { copySelected, duplicateSelected, nudgeSelected, paste, removeSelected, selectRelative } from "./actions.ts";
import { endSession } from "./api.ts";
import { inHost, onHost, toHost } from "./bridge.ts";
import { Canvas } from "./Canvas.tsx";
import { AskDialog, askConfirm } from "./ask.tsx";
import { BlockDialog, Conflict, Preview, Templates, ToastLine } from "./Dialogs.tsx";
import { engine } from "./engine.ts";
import { fill } from "./i18n.ts";
import { useTC } from "./i18n_c.ts";
import { Icon } from "./icons.tsx";
import { Inspector } from "./Inspector.tsx";
import { LeftPanel } from "./Left.tsx";
import { flush, hasUnsaved } from "./save.ts";
import type { Tab } from "./state.ts";
import { forestOf, getState, redo, select, setState, toast, undo, useStore, useT } from "./state.ts";
import { find } from "./tree.ts";
import { i18nText, isTyping } from "./util.ts";

/** Every example value still on the site, one line each: «page — price: title — 2,400». */
function examplesOnSite(): string[] {
  const s = getState();
  const b = s.bundle;
  if (!b) return [];
  const t = s.ui === "en";
  const kind = { price: t ? "Price" : "سعر", quote: t ? "Review" : "رأي", payer: t ? "Payer / way to pay" : "جهة دفع" };
  const home = b.pages.find((p) => p.slug === "");
  const hd = home ? s.working[home.id] : undefined;
  return b.pages.flatMap((p) => {
    const d = s.working[p.id];
    if (!d) return [];
    const name = i18nText(p.title, s.ui, "ar") || (p.slug ? "/" + p.slug : t ? "Home" : "الرئيسية");
    const chrome = p.slug === "" ? [hd?.header, hd?.footer] : [];
    return [...new Set(examplesIn([chrome[0], ...(d.sections ?? []), chrome[1]]).map((x) => `${name} — ${kind[x.kind]}${x.label ? ": " + x.label : ""}`))];
  });
}

const MediaDialog = lazy(() => import("./MediaDialog.tsx"));
const AiDialog = lazy(() => import("./ai.tsx"));
const HistoryDialog = lazy(() => import("./History.tsx"));
const HelpDialog = lazy(() => import("./Help.tsx"));

function SaveNote() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const save = useStore((s) => s.save);
  const at = useStore((s) => s.savedAt);
  const errs = useStore((s) => Object.values(s.errors).reduce((a, e) => a + e.length, 0));
  const time = at ? at.toLocaleTimeString(ui === "ar" ? "ar-EG" : "en-GB", { hour: "2-digit", minute: "2-digit" }) : "";
  const text = save === "saved" ? (at ? fill(t.savedAt, { t: time }) : "") : save === "saving" ? t.saving : save === "dirty" ? t.dirty :
    save === "invalid" ? fill(t.invalid, { n: errs }) : save === "offline" ? t.offline : t.failed;
  return (
    <button type="button" className={"ed-save is-" + save} aria-live="polite" disabled={save !== "failed" && save !== "invalid"}
      onClick={() => (save === "invalid" ? (select(null), setState({ tab: "build" })) : void flush())} title={text}>
      <span className="dot" aria-hidden="true" />{text}
    </button>
  );
}

function TopBar() {
  const t = useT();
  const tc = useTC();
  const s = useStore((x) => x);
  const b = s.bundle!;
  const [pub, setPub] = useState<string | null>(null);
  useEffect(() => onHost((m) => setPub(m.type === "published" ? t.published : `${t.publishFailed} (${m.code})`)), [t]);
  const tabs: [Tab, string, string][] = [["build", t.tabBuild, "blocks"], ["pages", t.tabPages, "pages"], ["theme", t.tabTheme, "palette"], ["clinic", s.ui === "ar" ? "العيادة" : "Clinic", "doctor"], ["settings", t.tabSettings, "gear"]];
  const device = (d: Bp) => setState({ device: d, width: null });
  const close = async () => {
    await flush();
    toHost({ type: "close", saved: !hasUnsaved() });
    if (!inHost()) {
      await endSession().catch(() => null);
      setState({ ended: true, notice: t.closeHint });
    }
  };
  const publish = async () => {
    await flush();
    if (hasUnsaved() && getState().save === "invalid") {
      toast(fill(t.invalid, { n: Object.values(getState().errors).reduce((a, e) => a + e.length, 0) }), "warn");
      return;
    }
    // Example values from a template (prices, quotes, payers) still unchanged: a warning with the list, never a block.
    const ex = examplesOnSite();
    if (ex.length && !(await askConfirm(t.examplesLeft, { list: ex, ok: t.examplesPublish, cancel: t.examplesEdit }))) return;
    setPub(t.publishing);
    toHost({ type: "publish" });
    if (!inHost()) {
      toast(t.publishHint, "info");
      setTimeout(() => setPub(null), 1800);
    }
  };
  return (
    <header className="ed-top">
      <div className="ed-top-g start">
        <span className="ed-brandmark" aria-hidden="true">S</span>
        <select className="ed-pagepick" aria-label={t.page} value={s.pageId ?? ""}
          onChange={async (e) => { await flush(); setState({ pageId: e.target.value, selected: [], editing: null }); }}>
          {b.pages.map((p) => <option key={p.id} value={p.id}>{p.slug === "" ? t.home : i18nText(p.title, s.lang, b.site.default_lang) || p.slug}</option>)}
        </select>
      </div>
      <nav className="ed-tabbar" role="tablist" aria-label={t.tabBuild}>
        {tabs.map(([k, label, icon]) => (
          <button type="button" role="tab" key={k} aria-selected={s.tab === k} className={s.tab === k ? "on" : ""} onClick={() => setState({ tab: k })}>
            <Icon n={icon} size={16} /><span>{label}</span></button>
        ))}
      </nav>
      <div className="ed-top-g end">
        <div className="ed-seg icons" role="group" aria-label={t.screen}>
          {(["desktop", "tablet", "phone"] as Bp[]).map((d) => (
            <button type="button" key={d} className={s.device === d && !s.width ? "on" : s.device === d ? "on half" : ""} aria-pressed={s.device === d}
              title={`${t[d]} · ${BP_DEVICE[d]}px`} aria-label={t[d]} onClick={() => device(d)}><Icon n={d} size={17} /></button>
          ))}
        </div>
        <div className="ed-seg icons" role="group">
          <button type="button" title={`${t.undo} (Ctrl+Z)`} aria-label={t.undo} disabled={!s.history.past} onClick={undo}><Icon n="undo" size={17} /></button>
          <button type="button" title={`${t.redo} (Ctrl+Shift+Z)`} aria-label={t.redo} disabled={!s.history.future} onClick={redo}><Icon n="redo" size={17} /></button>
        </div>
        {b.languages.length > 1 && b.site.extra_langs.length ? (
          <div className="ed-seg" role="group" aria-label={t.language}>
            {[b.site.default_lang, ...b.site.extra_langs].map((code) => (
              <button type="button" key={code} lang={code} className={s.lang === code ? "on" : ""} aria-pressed={s.lang === code}
                onClick={() => { engine.endEdit(true); setState({ lang: code }); }}>{code.toUpperCase()}</button>
            ))}
          </div>
        ) : null}
        <SaveNote />
        <button type="button" className="ed-iconbtn" title={tc.history} aria-label={tc.history} onClick={() => setState({ dialog: "history" })}><Icon n="history" size={17} /></button>
        <button type="button" className="ed-iconbtn" title={`${tc.help} (?)`} aria-label={tc.help} onClick={() => setState({ dialog: "help" })}><Icon n="help" size={17} /></button>
        <button type="button" className="ed-btn ghost" onClick={() => setState({ dialog: "preview" })}><Icon n="eye" size={16} />{t.preview}</button>
        <button type="button" className="ed-btn publish" onClick={publish}>{pub ?? t.publish}</button>
        <button type="button" className="ed-iconbtn" title={t.uiLang} aria-label={t.uiLang} onClick={() => setState({ ui: s.ui === "ar" ? "en" : "ar" })}>{s.ui === "ar" ? "EN" : "ع"}</button>
        <button type="button" className="ed-iconbtn" title={t.close} aria-label={t.close} onClick={close}><Icon n="close" size={17} /></button>
      </div>
    </header>
  );
}

function useShortcuts() {
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      const s = getState();
      if (!s.bundle || s.dialog || s.editing || s.ask) return;
      if (isTyping(e.target)) return;
      const mod = e.ctrlKey || e.metaKey;
      const k = e.key.toLowerCase();
      const rtl = s.ui === "ar";
      if (mod && k === "z" && !e.shiftKey) { e.preventDefault(); undo(); return; }
      if (mod && ((k === "z" && e.shiftKey) || k === "y")) { e.preventDefault(); redo(); return; }
      if (mod && k === "s") { e.preventDefault(); void flush(); return; }
      // Ctrl+K: the element search of the left panel; "?": help and shortcuts.
      if (mod && k === "k") {
        e.preventDefault();
        setState({ tab: "build", left: "palette" });
        setTimeout(() => document.querySelector<HTMLInputElement>(".ed-left .ed-search input")?.focus(), 30);
        return;
      }
      if (e.key === "?" && !mod) { e.preventDefault(); setState({ dialog: "help" }); return; }
      if (mod && k === "v") { e.preventDefault(); paste(e.shiftKey); return; }
      if (!s.selected.length) {
        if (e.key === "ArrowDown" || e.key === "ArrowUp") { e.preventDefault(); selectRelative("next"); }
        return;
      }
      if (mod && k === "c") { e.preventDefault(); copySelected(); return; }
      if (mod && k === "x") { e.preventDefault(); copySelected(true); return; }
      if (mod && k === "d") { e.preventDefault(); duplicateSelected(); return; }
      if (e.key === "Delete" || e.key === "Backspace") { e.preventDefault(); removeSelected(); return; }
      if (e.key === "Escape") {
        e.preventDefault();
        const r = find(forestOf(), s.selected[0]);
        select(r?.parent?.id ?? null);
        return;
      }
      if (e.key === "Enter") {
        e.preventDefault();
        engine.startEdit(s.selected[0]);
        return;
      }
      if (e.key === "ArrowUp" || e.key === "ArrowDown") {
        e.preventDefault();
        if (e.altKey) nudgeSelected(e.key === "ArrowUp" ? -1 : 1);
        else selectRelative(e.key === "ArrowUp" ? "prev" : "next");
        return;
      }
      if (e.key === "ArrowLeft" || e.key === "ArrowRight") {
        e.preventDefault();
        const out = (e.key === "ArrowRight") === rtl;
        selectRelative(out ? "parent" : "child");
      }
    };
    window.addEventListener("keydown", key);
    return () => window.removeEventListener("keydown", key);
  }, []);
}

export function App() {
  const t = useT();
  const ui = useStore((s) => s.ui);
  const b = useStore((s) => s.bundle);
  const dialog = useStore((s) => s.dialog);
  const conflict = useStore((s) => s.conflict);
  const ended = useStore((s) => s.ended);
  const notice = useStore((s) => s.notice);
  const tab = useStore((s) => s.tab);
  const left = useStore((s) => s.left);
  useShortcuts();
  useEffect(() => {
    document.documentElement.lang = ui;
    document.documentElement.dir = ui === "ar" ? "rtl" : "ltr";
  }, [ui]);
  useEffect(() => {
    const warn = (e: BeforeUnloadEvent) => {
      if (hasUnsaved()) e.preventDefault();
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, []);
  if (ended) return <main className="ed-ended"><p>{notice ?? t.sessionEnded}</p></main>;
  if (!b) return <main className="ed-ended"><span className="ed-spin" /><p>{t.loading}</p></main>;
  return (
    <div className={"ed-shell tab-" + tab + (tab === "build" && left === "library" ? " lib-open" : "")} dir={ui === "ar" ? "rtl" : "ltr"} lang={ui}>
      <TopBar />
      <div className="ed-body">
        <LeftPanel />
        <main className="ed-main"><Canvas /></main>
        <Inspector />
      </div>
      <Suspense fallback={null}>
        {dialog === "media" ? <MediaDialog /> : null}
        {dialog === "ai" ? <AiDialog /> : null}
        {dialog === "history" ? <HistoryDialog /> : null}
        {dialog === "help" ? <HelpDialog /> : null}
      </Suspense>
      {dialog === "preview" ? <Preview /> : null}
      {dialog === "templates" ? <Templates /> : null}
      {dialog === "block" ? <BlockDialog /> : null}
      {conflict ? <Conflict /> : null}
      <AskDialog />
      <ToastLine />
    </div>
  );
}
