// Custom code element (spec 025 US7, T005; lazy): HTML / CSS / JS in CodeMirror 6 with highlighting, a live preview in
// a sandboxed frame on the site's separate code origin (`POST /_admin/code-preview`, 1 hour), the height modes and the
// sandbox note. Never shown when the platform switched custom code off or the member lacks `sites.custom_code`.

import { useEffect, useRef, useState } from "react";
import { EditorState } from "@codemirror/state";
import { EditorView, keymap, lineNumbers, highlightActiveLine, drawSelection } from "@codemirror/view";
import { defaultKeymap, history, historyKeymap, indentWithTab } from "@codemirror/commands";
import { bracketMatching, defaultHighlightStyle, indentOnInput, syntaxHighlighting } from "@codemirror/language";
import { html } from "@codemirror/lang-html";
import { css } from "@codemirror/lang-css";
import { javascript } from "@codemirror/lang-javascript";
import { CODE_MAX_BYTES, codeBytes } from "../../src/code.ts";
import type { Node } from "../../src/index.ts";
import { setNodeProps } from "./actions.ts";
import { ApiError, codeCheck, codePreview } from "./api.ts";
import { Icon } from "./icons.tsx";
import { useStore, useT } from "./state.ts";

const LANGS = { html: () => html(), css: () => css(), js: () => javascript() } as Record<string, () => ReturnType<typeof html>>;

export default function CodeField({ lang, value, onChange }: { lang: string; value: string; onChange: (v: string) => void }) {
  const box = useRef<HTMLDivElement>(null);
  const view = useRef<EditorView | null>(null);
  const cb = useRef(onChange);
  cb.current = onChange;
  useEffect(() => {
    const v = new EditorView({
      parent: box.current!,
      state: EditorState.create({
        doc: value,
        extensions: [
          lineNumbers(), history(), drawSelection(), highlightActiveLine(), indentOnInput(), bracketMatching(),
          syntaxHighlighting(defaultHighlightStyle), keymap.of([...defaultKeymap, ...historyKeymap, indentWithTab]),
          (LANGS[lang] ?? LANGS.html)(), EditorView.lineWrapping,
          EditorView.updateListener.of((u) => u.docChanged && cb.current(u.state.doc.toString())),
          EditorView.theme({ "&": { fontSize: "12.5px", maxHeight: "320px" }, ".cm-scroller": { fontFamily: "ui-monospace, Menlo, Consolas, monospace" } }),
        ],
      }),
    });
    view.current = v;
    return () => v.destroy();
  }, [lang]);
  // Outside changes (undo) reach the editor too.
  useEffect(() => {
    const v = view.current;
    if (v && v.state.doc.toString() !== value) v.dispatch({ changes: { from: 0, to: v.state.doc.length, insert: value } });
  }, [value]);
  return <div className="ed-cm" dir="ltr" ref={box} />;
}

export function CodePanel({ n }: { n: Node }) {
  const t = useT();
  const off = useStore((s) => (s.bundle?.site.settings as { custom_code?: string } | undefined)?.custom_code === "off");
  const p = (n.props ?? {}) as Record<string, string>;
  const [tab, setTab] = useState<"html" | "css" | "js">("html");
  const [url, setUrl] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);
  const [allowed, setAllowed] = useState<boolean | null>(null);
  useEffect(() => {
    codeCheck().then(() => setAllowed(true), (e) => { setAllowed(false); setErr(e instanceof ApiError && e.code === "custom_code_off" ? t.codeOff : t.codeNoPerm); });
  }, []);
  const bytes = codeBytes(p);
  const run = async () => {
    setErr(null);
    try {
      const r = await codePreview({ html: p.html ?? "", css: p.css ?? "", js: p.js ?? "" });
      setUrl(r.url);
    } catch (e) {
      setErr(e instanceof ApiError ? (e.code === "custom_code_off" ? t.codeOff : e.code === "not_allowed" ? t.codeNoPerm : `${t.failed} (${e.code})`) : t.failed);
    }
  };
  if (off) return <p className="ed-note warn"><Icon n="lock" size={14} />{t.codeOff}</p>;
  return (
    <div className="ed-codepanel">
      <p className="ed-note"><Icon n="lock" size={14} />{t.codeNote}</p>
      {allowed === false ? <p className="ed-err small">{err}</p> : null}
      <div className="ed-tabs small" role="tablist">
        {(["html", "css", "js"] as const).map((k) => (
          <button type="button" role="tab" key={k} aria-selected={tab === k} className={tab === k ? "on" : ""} onClick={() => setTab(k)}>{k.toUpperCase()}</button>
        ))}
        <span className={"ed-count" + (bytes > CODE_MAX_BYTES ? " over" : "")}>{(bytes / 1024).toFixed(1)} / {CODE_MAX_BYTES / 1024} KB</span>
      </div>
      <CodeField key={tab} lang={tab} value={p[tab] ?? ""} onChange={(v) => setNodeProps(n.id, { [tab]: v }, `code:${n.id}:${tab}`)} />
      <button type="button" className="ed-btn sm primary" disabled={allowed === false} onClick={run}><Icon n="video" size={14} />{t.codeRun}</button>
      {err && allowed !== false ? <p className="ed-err small" role="alert">{err}</p> : null}
      {url ? <iframe className="ed-code-frame" title={p.title ?? "code"} src={url} sandbox="allow-scripts allow-forms allow-popups" referrerPolicy="no-referrer" /> : null}
    </div>
  );
}
