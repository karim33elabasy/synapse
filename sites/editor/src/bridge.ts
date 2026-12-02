// The JS bridge between the editor and the SYNAPSE app (FR-015, SEC-021). Contract: contracts/worker-http.md "Bridge".
//
// Editor → app: `window.flutter_inappwebview.callHandler("synapseEditor", msg)` when the editor runs in the app's
// WebView (flutter_inappwebview, all platforms); in a plain browser tab nothing is sent. Every message is
// `{v: 1, type, …}`:
//   {type: "ready", site}                     the editor loaded
//   {type: "saved", page, rev, at}            a draft was saved (autosave)
//   {type: "publish"}                         the member pressed Publish: the app publishes with its own JWT
//                                             (POST /_admin/publish) — the editor session cannot publish (FR-014)
//   {type: "close", saved}                    the member pressed Close (pending saves were flushed first)
//   {type: "rollback", number}                (spec 025 T304) roll the published site back to version `number`: the
//                                             app calls POST /_admin/rollback with its own JWT after a confirmation
// App → editor: the app calls `window.synapseEditorHost(msg)` (evaluateJavascript) with
//   {type: "published", number, url} | {type: "publish_failed", code} |
//   {type: "rolled_back", number, url} | {type: "rollback_failed", code}
// Nothing else crosses the bridge: no tokens, no data.

export type ToHost =
  | { type: "ready"; site: string }
  | { type: "saved"; page: string; rev: number; at: string }
  | { type: "publish" }
  | { type: "close"; saved: boolean }
  | { type: "rollback"; number: number };

export type FromHost = { type: "published"; number: number; url: string } | { type: "publish_failed"; code: string } |
  { type: "rolled_back"; number: number; url: string } | { type: "rollback_failed"; code: string };

interface FlutterBridge {
  callHandler(name: string, ...args: unknown[]): Promise<unknown>;
}

function flutter(): FlutterBridge | null {
  const w = window as unknown as { flutter_inappwebview?: FlutterBridge };
  return w.flutter_inappwebview && typeof w.flutter_inappwebview.callHandler === "function" ? w.flutter_inappwebview : null;
}

/** True when the editor runs inside the SYNAPSE app. */
export const inHost = () => flutter() !== null;

export function toHost(msg: ToHost): void {
  const f = flutter();
  const m = { v: 1, ...msg };
  if (f) f.callHandler("synapseEditor", m).catch(() => {});
  window.dispatchEvent(new CustomEvent("synapse-editor", { detail: m }));
}

const listeners = new Set<(m: FromHost) => void>();
export function onHost(fn: (m: FromHost) => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

(window as unknown as { synapseEditorHost: (m: unknown) => void }).synapseEditorHost = (m: unknown) => {
  if (!m || typeof m !== "object") return;
  const t = (m as { type?: unknown }).type;
  if (t !== "published" && t !== "publish_failed" && t !== "rolled_back" && t !== "rollback_failed") return;
  for (const fn of listeners) fn(m as FromHost);
};
