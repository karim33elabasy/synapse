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
//   {type: "caps"}                            what can the app do? (answered as the handler's return value)
//   {type: "pick", id, accept, multiple}      open the device's own file picker (the editor never opens an
//                                             <input type=file> inside the app: macOS crashed on it)
// App → editor: the app calls `window.synapseEditorHost(msg)` (evaluateJavascript) with
//   {type: "published", number, url} | {type: "publish_failed", code} |
//   {type: "rolled_back", number, url} | {type: "rollback_failed", code} |
//   {type: "host", v, caps: {pick, maxBytes, maxFiles}, platform}   right after "ready" (and as the answer to "caps")
//   {type: "picked", id, index, total, name, mime, size, seq, chunks, last, skipped, chunk}  one base64 piece of file
//                                             `index` of `total`; pieces arrive in order, the last one has last: true
//   {type: "pick_cancelled", id} | {type: "pick_failed", id, code}   code: too_large | not_allowed | busy |
//                                             unavailable | unreadable
// Nothing else crosses the bridge: no tokens, no data but the files the member picked.

export type ToHost =
  | { type: "ready"; site: string }
  | { type: "saved"; page: string; rev: number; at: string }
  | { type: "publish" }
  | { type: "close"; saved: boolean }
  | { type: "rollback"; number: number };

export type FromHost = { type: "published"; number: number; url: string } | { type: "publish_failed"; code: string } |
  { type: "rolled_back"; number: number; url: string } | { type: "rollback_failed"; code: string };

/** What the app said it can do (`{type: "host"}`). */
export interface HostCaps { pick?: boolean; maxBytes?: number; maxFiles?: number }

/** One piece of a picked file (`{type: "picked"}`). */
export interface PickedPiece {
  type: "picked"; id: string; index: number; total: number; name: string; mime: string; size?: number;
  seq: number; chunks: number; last: boolean; skipped?: number; chunk: string;
}
export type PickMessage = PickedPiece | { type: "pick_cancelled"; id: string } | { type: "pick_failed"; id: string; code: string };

interface FlutterBridge {
  callHandler(name: string, ...args: unknown[]): Promise<unknown>;
}

// `globalThis` is `window` in the page; the unit tests (Deno) run without a window and install a fake bridge.
const G = globalThis as unknown as {
  flutter_inappwebview?: FlutterBridge;
  synapseEditorHost?: (m: unknown) => void;
  dispatchEvent?: (e: Event) => boolean;
};

function flutter(): FlutterBridge | null {
  return G.flutter_inappwebview && typeof G.flutter_inappwebview.callHandler === "function" ? G.flutter_inappwebview : null;
}

/** True when the editor runs inside the SYNAPSE app. */
export const inHost = () => flutter() !== null;

export function toHost(msg: ToHost): void {
  const f = flutter();
  const m = { v: 1, ...msg };
  if (f) f.callHandler("synapseEditor", m).catch(() => {});
  if (typeof G.dispatchEvent === "function" && typeof CustomEvent === "function") G.dispatchEvent(new CustomEvent("synapse-editor", { detail: m }));
}

const listeners = new Set<(m: FromHost) => void>();
export function onHost(fn: (m: FromHost) => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

// ------------------------------------------------------------------------------------------------ capabilities
let caps: HostCaps | null = null;
let platform: string | null = null;

function takeCaps(m: unknown): boolean {
  if (!m || typeof m !== "object" || (m as { type?: unknown }).type !== "host") return false;
  const c = (m as { caps?: unknown }).caps;
  if (!c || typeof c !== "object") return false;
  const o = c as Record<string, unknown>;
  caps = {
    pick: o.pick === true,
    maxBytes: typeof o.maxBytes === "number" ? o.maxBytes : undefined,
    maxFiles: typeof o.maxFiles === "number" ? o.maxFiles : undefined,
  };
  const p = (m as { platform?: unknown }).platform;
  platform = typeof p === "string" ? p : null;
  return true;
}

/** The app's capabilities: from its `host` message, else asked once (`caps`); null in a browser or an older app. */
export async function hostCaps(timeoutMs = 1500): Promise<HostCaps | null> {
  const f = flutter();
  if (!f) return null;
  if (caps) return caps;
  try {
    const r = await Promise.race([
      f.callHandler("synapseEditor", { v: 1, type: "caps" }),
      new Promise((res) => setTimeout(() => res(null), timeoutMs)),
    ]);
    takeCaps(r);
  } catch {
    // An older app has no "caps": it answers nothing.
  }
  return caps;
}

/** The app's platform from its `host` message (windows, macos, android, ios, linux), if it said. */
export const hostPlatform = () => platform;

/** Tests: forget what the app said. */
export function resetHost(): void {
  caps = null;
  platform = null;
  for (const [id, p] of pending) p.fail("reset", id);
}

// ------------------------------------------------------------------------------------------------ picking files
/** Why a pick through the app gave no files. `cancelled` is quiet. */
export class PickError extends Error {
  constructor(readonly code: string) {
    super(code);
  }
}

/** The files of one pick, put together from the app's pieces (pure, unit-tested). */
export class PickAssembly {
  private parts: Uint8Array[][] = [];
  private done: (File | undefined)[] = [];
  private next: number[] = [];
  skipped = 0;
  total = -1;

  /** Adds a piece; returns the finished files when this was the last piece of the last file, else null. */
  add(p: PickedPiece): File[] | null {
    if (!Number.isInteger(p.total) || p.total < 1 || p.total > 50) throw new PickError("bad_piece");
    if (this.total === -1) this.total = p.total;
    if (p.total !== this.total || !Number.isInteger(p.index) || p.index < 0 || p.index >= this.total) throw new PickError("bad_piece");
    if (this.done[p.index]) throw new PickError("bad_piece");
    const want = this.next[p.index] ?? 0;
    if (p.seq !== want) throw new PickError("bad_piece");
    this.next[p.index] = want + 1;
    (this.parts[p.index] ??= []).push(decode(p.chunk));
    this.skipped = typeof p.skipped === "number" ? p.skipped : this.skipped;
    if (p.last) {
      if (want + 1 !== p.chunks) throw new PickError("bad_piece");
      const name = String(p.name || `picture-${p.index + 1}`).slice(0, 200);
      this.done[p.index] = new File(this.parts[p.index] as BlobPart[], name, { type: String(p.mime || "") });
      this.parts[p.index] = [];
    }
    if (this.done.filter(Boolean).length === this.total) return this.done as File[];
    return null;
  }
}

function decode(b64: string): Uint8Array {
  const s = atob(typeof b64 === "string" ? b64 : "");
  const out = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
  return out;
}

/** A piece that does not come within this long (after the request was taken) fails the pick. */
export const PICK_STALL_MS = 30_000;

interface Pending {
  asm: PickAssembly;
  resolve: (r: { files: File[]; skipped: number }) => void;
  fail: (code: string, id: string) => void;
  timer: ReturnType<typeof setTimeout> | null;
  started: boolean;
}
const pending = new Map<string, Pending>();

/**
 * Asks the app to open the device's own picker. Resolves with the files (and how many the app left out: too big, not
 * an allowed type, over the count); rejects with a PickError (`cancelled`, `unsupported`, a host code).
 */
export function requestPick(opts: { accept: string[]; multiple: boolean }): Promise<{ files: File[]; skipped: number }> {
  const f = flutter();
  if (!f) return Promise.reject(new PickError("unsupported"));
  const id = "p" + Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
  return new Promise((resolve, reject) => {
    const p: Pending = {
      asm: new PickAssembly(),
      resolve: (r) => {
        end(id);
        resolve(r);
      },
      fail: (code) => {
        end(id);
        reject(new PickError(code));
      },
      timer: null,
      started: false,
    };
    pending.set(id, p);
    f.callHandler("synapseEditor", { v: 1, type: "pick", id, accept: opts.accept, multiple: opts.multiple })
      .then((r) => {
        // The app takes the request at once and answers with pieces later; an older app answers nothing.
        if (!r || typeof r !== "object" || (r as { accepted?: unknown }).accepted !== true) p.fail("unsupported", id);
      })
      .catch(() => p.fail("unsupported", id));
  });
}

function end(id: string): void {
  const p = pending.get(id);
  if (p?.timer) clearTimeout(p.timer);
  pending.delete(id);
}

function armStall(id: string, p: Pending): void {
  if (p.timer) clearTimeout(p.timer);
  p.timer = setTimeout(() => p.fail("stalled", id), PICK_STALL_MS);
}

function onPick(m: PickMessage): void {
  const p = pending.get(m.id);
  if (!p) return;
  if (m.type === "pick_cancelled") return p.fail("cancelled", m.id);
  if (m.type === "pick_failed") return p.fail(typeof m.code === "string" ? m.code : "unavailable", m.id);
  try {
    const files = p.asm.add(m);
    if (files) p.resolve({ files, skipped: p.asm.skipped });
    else armStall(m.id, p);
  } catch (e) {
    p.fail(e instanceof PickError ? e.code : "bad_piece", m.id);
  }
}

G.synapseEditorHost = (m: unknown) => {
  if (!m || typeof m !== "object") return;
  const t = (m as { type?: unknown }).type;
  if (t === "host") {
    takeCaps(m);
    return;
  }
  if (t === "picked" || t === "pick_cancelled" || t === "pick_failed") {
    if (typeof (m as { id?: unknown }).id === "string") onPick(m as PickMessage);
    return;
  }
  if (t !== "published" && t !== "publish_failed" && t !== "rolled_back" && t !== "rollback_failed") return;
  for (const fn of listeners) fn(m as FromHost);
};
