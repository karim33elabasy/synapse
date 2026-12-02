// Custom code element (spec 025, owner decision 2026-12-02): the owner's HTML / CSS / JS is NEVER part of the clinic's
// page. Each element becomes its own small document, published as a static file of the version (`_code/<page>-<id>.html`)
// and served only from a SEPARATE origin, `https://<sub>--code.<root>/<version>/<file>` (the Worker refuses `_code/`
// on the site's own origin). The page holds a sandboxed iframe WITHOUT `allow-same-origin`, so the code runs in an
// opaque origin: no access to the parent page, its DOM, cookies or storage, no top navigation. The only message the
// parent accepts is the frame's height (from that frame's window, clamped). Response headers: CODE_HEADERS / codeCsp.
// The `--code` label can never be a clinic: subdomains may not contain `--` (SQL `sites_subdomain_check`, guards.ts).

import type { Node, PageDraftV2 } from "./catalog.ts";
import type { OutputFile } from "./types.ts";

/** Bytes of one element (HTML + CSS + JS together, UTF-8). */
export const CODE_MAX_BYTES = 60 * 1024;
/** Custom code elements on one page. */
export const CODE_MAX_PER_PAGE = 5;
/** Largest height the parent accepts from a frame (px). */
export const CODE_MAX_HEIGHT = 4000;
export const CODE_SANDBOX = "allow-scripts allow-forms allow-popups allow-popups-to-escape-sandbox";
/** A published code file: `index-<node>.html` (home) or `<slug>-<node>.html`. */
export const CODE_FILE = /^(?:index|[a-z0-9-]{1,40})-[a-z0-9]{1,12}\.html$/;

export const codeOrigin = (sub: string, root: string) => `https://${sub}--code.${root}`;
export const codeFile = (slug: string, id: string) => `${slug || "index"}-${id}.html`;

/** Policy of a code document: its own sandbox, anything over https, framed only by the clinic's site. */
export function codeCsp(siteOrigin: string): string {
  return `sandbox ${CODE_SANDBOX}; default-src 'none'; script-src 'unsafe-inline' https:; style-src 'unsafe-inline' https:; ` +
    "img-src https: data:; font-src https: data:; media-src https:; connect-src https:; frame-src https:; form-action https:; " +
    `base-uri 'none'; frame-ancestors ${siteOrigin}`;
}

/** Headers of a code document (no cookies are ever set on the code origin). */
export function codeHeaders(siteOrigin: string): Record<string, string> {
  return {
    "content-type": "text/html; charset=utf-8",
    "Content-Security-Policy": codeCsp(siteOrigin),
    "X-Content-Type-Options": "nosniff",
    "X-Robots-Tag": "noindex, nofollow",
    "Referrer-Policy": "no-referrer",
    "Cross-Origin-Resource-Policy": "cross-origin",
    "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=(), clipboard-read=()",
  };
}

/** The only script we add to a code document: it tells the parent its height. */
export const HEIGHT_SCRIPT = "(function(){var s=function(){try{var d=document.documentElement,b=document.body;" +
  "parent.postMessage({syn:\"h\",h:Math.max(d.scrollHeight,b?b.scrollHeight:0)},\"*\")}catch(e){}};" +
  "addEventListener(\"load\",s);if(window.ResizeObserver)new ResizeObserver(s).observe(document.documentElement);setTimeout(s,60)})();";

const str = (v: unknown) => (typeof v === "string" ? v.replace(/\u0000/g, "") : "");

/** UTF-8 bytes of an element's code. */
export function codeBytes(props: Record<string, unknown> | undefined): number {
  const enc = new TextEncoder();
  return ["html", "css", "js"].reduce((n, k) => n + enc.encode(str(props?.[k])).byteLength, 0);
}

/** The framed document of one element (the owner's code as written: it only ever runs in the sandbox). */
export function codeDoc(props: Record<string, unknown> | undefined, lang = "ar", dir = "rtl"): string {
  const css = str(props?.css), html = str(props?.html), js = str(props?.js);
  return `<!doctype html><html lang="${lang}" dir="${dir}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">` +
    `<meta name="robots" content="noindex"><script>${HEIGHT_SCRIPT}</script><style>html,body{margin:0}</style>` +
    (css ? `<style>${css}</style>` : "") + `</head><body>${html}` + (js ? `<script>${js}</script>` : "") + `</body></html>\n`;
}

function* codeNodes(list: (Node | undefined)[]): Generator<Node> {
  for (const n of list) {
    if (!n) continue;
    if (n.type === "code") yield n;
    yield* codeNodes(n.children ?? []);
  }
}

/** Code files of every page (`_code/…`, uploaded with the version; served by the code origin only). */
export function codeFiles(pages: { slug: string; draft: PageDraftV2 }[]): OutputFile[] {
  const out: OutputFile[] = [];
  for (const p of pages) {
    for (const n of codeNodes([p.draft.header, ...p.draft.sections, p.draft.footer])) {
      out.push({ path: `_code/${codeFile(p.slug, n.id)}`, type: "text/html; charset=utf-8", body: codeDoc(n.props) });
    }
  }
  return out;
}
