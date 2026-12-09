// Shared loader for the big generated bundles that are too large to deploy inline (sites-ai: AI check and design data,
// platform-admin: the site schema check). Each bundle is a content-hashed platform file in R2
// (`synapse-sites/platform/edge/<name>.<hash16>.js`), served byte-exact by the Worker at https://static.bondxtech.com/_edge/.
// The function ships only a tiny generated module (URL, SHA-256, size); the fetched bytes are used ONLY when size and
// SHA-256 match, so the remote copy can never run anything other than the build that produced the function. Anything
// else (network, timeout, other bytes, a bundle without the expected exports) -> EdgeAssetUnavailable; never a fallback.
// ASCII only.

export class EdgeAssetUnavailable extends Error {
  constructor(public reason: string) {
    super(`edge_asset_unavailable: ${reason}`);
  }
}

export type AssetRef = { url: string; sha256: string; bytes: number };

export type LoadOptions = {
  url?: string;
  sha256?: string;
  bytes?: number;
  fetch?: typeof fetch;
  timeoutMs?: number;
  tries?: number;
};

const hex = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

/** The bundle's bytes, checked: exact size and SHA-256, valid UTF-8. 5 s timeout, one retry by default. */
export async function fetchChecked(ref: AssetRef, o: LoadOptions = {}): Promise<string> {
  const url = o.url ?? ref.url;
  const want = o.sha256 ?? ref.sha256;
  const size = o.bytes ?? ref.bytes;
  const get = o.fetch ?? fetch;
  let reason = "unknown";
  for (let i = 0; i < (o.tries ?? 2); i++) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), o.timeoutMs ?? 5000);
    try {
      const res = await get(url, { signal: ctrl.signal, redirect: "error" });
      if (res.status !== 200) {
        await res.body?.cancel().catch(() => {});
        reason = `http_${res.status}`;
        continue;
      }
      const buf = await res.arrayBuffer();
      if (buf.byteLength !== size) {
        reason = "size_mismatch";
        continue;
      }
      if (hex(await crypto.subtle.digest("SHA-256", buf)) !== want) {
        reason = "hash_mismatch";
        continue;
      }
      return new TextDecoder("utf-8", { fatal: true }).decode(buf);
    } catch (e) {
      reason = e instanceof DOMException && e.name === "AbortError" ? "timeout" : e instanceof TypeError ? "network" : "decode";
    } finally {
      clearTimeout(timer);
    }
  }
  throw new EdgeAssetUnavailable(reason);
}

/**
 * Runs the verified bundle (esbuild IIFE with global `globalName`) and returns its exports. `new Function` first; if this
 * runtime refuses code from strings, the same verified text is imported as a data: module instead.
 */
export async function evaluateBundle(
  text: string,
  globalName: string,
  exportNames: readonly string[],
): Promise<{ mod: Record<string, unknown>; via: string }> {
  let mod: unknown;
  let via = "function";
  try {
    mod = new Function(`"use strict";\n${text}\n;return ${globalName};`)();
  } catch (e) {
    if (!(e instanceof EvalError)) throw new EdgeAssetUnavailable("bundle_error");
    via = "data_import";
    const bytes = new TextEncoder().encode(`${text}\n;export default ${globalName};`);
    let bin = "";
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    try {
      mod = (await import(`data:text/javascript;base64,${btoa(bin)}`)).default;
    } catch {
      throw new EdgeAssetUnavailable("no_eval");
    }
  }
  const m = mod as Record<string, unknown> | null;
  if (!m || typeof m !== "object" || exportNames.some((k) => !(k in m) || m[k] === undefined)) {
    throw new EdgeAssetUnavailable("bad_exports");
  }
  return { mod: m, via };
}

/** One lazy, per-isolate cached bundle: fetched on first use; a failure is not cached (the next call retries). */
export function lazyBundle<T>(
  at: string,
  ref: AssetRef,
  globalName: string,
  exportNames: readonly string[],
  o: LoadOptions = {},
): () => Promise<T> {
  let cached: Promise<T> | null = null;
  return () => {
    if (!cached) {
      const started = Date.now();
      cached = fetchChecked(ref, o).then((t) => evaluateBundle(t, globalName, exportNames)).then(({ mod, via }) => {
        console.log(JSON.stringify({ at, asset: "ok", sha: ref.sha256.slice(0, 16), via, ms: Date.now() - started }));
        return mod as T;
      }, (e) => {
        cached = null;
        const reason = e instanceof EdgeAssetUnavailable ? e.reason : "unknown";
        console.error(JSON.stringify({ at, asset: "unavailable", sha: ref.sha256.slice(0, 16), reason }));
        throw e instanceof EdgeAssetUnavailable ? e : new EdgeAssetUnavailable(reason);
      });
    }
    return cached;
  };
}
