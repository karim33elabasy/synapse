// The editor's own confirm / prompt, in place of window.confirm / window.prompt: those open native panels of the web
// view (an NSAlert on macOS, a WebView2 dialog on Windows, an Android dialog), which differ per platform, block the
// page and are one more native path that can misbehave inside the app. One question at a time.

import { useState } from "react";
import { setState, useStore, useT } from "./state.ts";

export interface Ask {
  text: string;
  /** A text answer is asked for when set (its starting value). */
  value?: string;
  danger?: boolean;
  /** Lines listed under the question (what the confirm is about). */
  list?: string[];
  /** Labels of the confirm / cancel buttons (default OK / Cancel). */
  ok?: string;
  cancel?: string;
  done: (answer: string | boolean | null) => void;
}

/** Resolves true when the member confirms (Enter / the button), false otherwise (Escape, Cancel). */
export function askConfirm(text: string, opts: { danger?: boolean; list?: string[]; ok?: string; cancel?: string } = {}): Promise<boolean> {
  return new Promise((resolve) => {
    setState({ ask: { text, ...opts, done: (a) => resolve(a === true) } });
  });
}

/** Resolves with the text typed, or null when cancelled. */
export function askText(text: string, value = ""): Promise<string | null> {
  return new Promise((resolve) => {
    setState({ ask: { text, value, done: (a) => resolve(typeof a === "string" ? a : null) } });
  });
}

export function AskDialog() {
  const ask = useStore((s) => s.ask);
  const t = useT();
  const [val, setVal] = useState<string | null>(null);
  if (!ask) return null;
  const text = ask.value !== undefined;
  const cur = val ?? ask.value ?? "";
  const finish = (a: string | boolean | null) => {
    setState({ ask: null });
    setVal(null);
    ask.done(a);
  };
  return (
    <div className="ed-dialog" role="alertdialog" aria-modal="true" aria-label={ask.text}
      onKeyDown={(e) => { if (e.key === "Escape") { e.stopPropagation(); finish(text ? null : false); } }}>
      <form className="ed-dialog-card narrow ed-ask" onSubmit={(e) => { e.preventDefault(); finish(text ? cur : true); }}>
        <p>{ask.text}</p>
        {ask.list?.length ? <ul className="ed-ask-list">{ask.list.map((x, i) => <li key={i}>{x}</li>)}</ul> : null}
        {text ? <input className="ed-input" dir="ltr" autoFocus value={cur} maxLength={500} aria-label={ask.text} onChange={(e) => setVal(e.target.value)} /> : null}
        <div className="ed-row">
          <button type="submit" className={"ed-btn " + (ask.danger ? "danger" : "primary")} autoFocus={!text}>{ask.ok ?? t.ok}</button>
          <button type="button" className="ed-btn" onClick={() => finish(text ? null : false)}>{ask.cancel ?? t.cancel}</button>
        </div>
      </form>
    </div>
  );
}
