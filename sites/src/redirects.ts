// Redirects of a clinic site (infra round): the owner's "old address → new address" list, kept in the home page's
// settings (`draft.page.redirects`, saved and published with the home page like the favicon and GA4) and written into
// each published version as `_redirects.json`. The Worker answers a matching request before it looks for a page.
//
// One rule: `{from, to, code}`.
//   from  a path of this site: starts with `/`, at most 200 characters, no query / fragment / spaces / `..` / `//`;
//         never a system path (`/_api`, `/_editor`, `/_files`, `/_admin`, … every `/_…`, `/media/`, `/assets/`,
//         `/q/`, `/robots.txt`, `/sitemap.xml`) and never the home page `/` itself.
//   to    a path of this site (same shape, the home page allowed) or an absolute `https://` URL.
//   code  301 (moved for good) or 302 (for now).
// At most 100 rules; no two with the same `from` (compared normalised: case, trailing slash, percent-encoding); no
// loop (a rule leading back to its own `from` through other rules, or to itself).
//
// Pure: no I/O. Used by the validator (schema2.ts), the renderer (render.ts), the editor and the Worker.

export interface Redirect {
  from: string;
  to: string;
  code: 301 | 302;
}

export const REDIRECTS_MAX = 100;
const PATH_MAX = 200;
const URL_MAX = 500;

/** System paths a redirect may never take over (the Worker serves them itself). */
export const REDIRECT_RESERVED = [/^\/_/, /^\/media(\/|$)/, /^\/assets(\/|$)/, /^\/q(\/|$)/, /^\/robots\.txt$/i, /^\/sitemap\.xml$/i];

/** A path's comparable form: decoded, lower case, no trailing slash (the home page stays `/`). */
export function normPath(p: string): string {
  let x = p;
  try {
    x = decodeURI(p);
  } catch { /* keep as typed */ }
  x = x.toLowerCase();
  if (x.length > 1) x = x.replace(/\/+$/, "");
  return x || "/";
}

function pathShape(p: unknown): boolean {
  return typeof p === "string" && p.length >= 1 && p.length <= PATH_MAX && p.startsWith("/") && !p.startsWith("//") &&
    !/[\s?#\\<>"'`\u0000-\u001f]/.test(p) && !p.includes("..") && !p.includes("//");
}

export function isReservedPath(p: string): boolean {
  const n = normPath(p);
  return REDIRECT_RESERVED.some((r) => r.test(n));
}

/** `to` as an absolute https URL (no credentials, a real host), else null. */
function httpsTarget(v: string): URL | null {
  if (v.length > URL_MAX || !/^https:\/\//i.test(v) || /[\s<>"'`\\]/.test(v)) return null;
  try {
    const u = new URL(v);
    if (u.protocol !== "https:" || u.username || u.password || !/^[a-z0-9.-]+\.[a-z]{2,}$/i.test(u.hostname)) return null;
    return u;
  } catch {
    return null;
  }
}

export type RedirectCode =
  | "not_list" | "too_many" | "not_object" | "bad_from" | "reserved_from" | "home_from" | "bad_to" | "bad_code"
  | "duplicate" | "loop" | "same";

/**
 * Errors of a redirect list, each `{i, code}` (i = index of the rule). `host` (optional): the site's own host(s);
 * an absolute URL to one of them is treated as a path for the loop check.
 */
export function redirectErrors(v: unknown, hosts: string[] = []): { i: number; code: RedirectCode }[] {
  if (!Array.isArray(v)) return [{ i: -1, code: "not_list" }];
  const out: { i: number; code: RedirectCode }[] = [];
  if (v.length > REDIRECTS_MAX) out.push({ i: -1, code: "too_many" });
  const seen = new Map<string, number>();
  const edges = new Map<string, string>();
  v.slice(0, REDIRECTS_MAX + 1).forEach((r, i) => {
    if (!r || typeof r !== "object" || Array.isArray(r)) return void out.push({ i, code: "not_object" });
    const keys = Object.keys(r);
    if (keys.some((k) => !["from", "to", "code"].includes(k))) return void out.push({ i, code: "not_object" });
    const { from, to, code } = r as Record<string, unknown>;
    if (!pathShape(from)) return void out.push({ i, code: "bad_from" });
    const f = normPath(from as string);
    if (f === "/") return void out.push({ i, code: "home_from" });
    if (isReservedPath(from as string)) return void out.push({ i, code: "reserved_from" });
    if (code !== 301 && code !== 302) out.push({ i, code: "bad_code" });
    let target: string | null = null;
    if (typeof to === "string" && pathShape(to)) target = normPath(to);
    else if (typeof to === "string") {
      const u = httpsTarget(to);
      if (!u) return void out.push({ i, code: "bad_to" });
      if (hosts.includes(u.hostname.toLowerCase())) target = normPath(u.pathname);
    } else return void out.push({ i, code: "bad_to" });
    if (seen.has(f)) return void out.push({ i, code: "duplicate" });
    seen.set(f, i);
    if (target !== null) {
      if (target === f) return void out.push({ i, code: "same" });
      edges.set(f, target);
    }
  });
  // A loop: following the rules from a `from` comes back to it.
  for (const [start, i] of seen) {
    let at = edges.get(start);
    let n = 0;
    while (at !== undefined && n++ <= REDIRECTS_MAX) {
      if (at === start) {
        if (!out.some((e) => e.i === i)) out.push({ i, code: "loop" });
        break;
      }
      at = edges.get(at);
    }
  }
  return out.sort((a, b) => a.i - b.i);
}

/** The valid rules of a list (anything invalid dropped), ready for `_redirects.json`. */
export function cleanRedirects(v: unknown, hosts: string[] = []): Redirect[] {
  if (!Array.isArray(v)) return [];
  const bad = new Set(redirectErrors(v.slice(0, REDIRECTS_MAX), hosts).map((e) => e.i));
  return v.slice(0, REDIRECTS_MAX).flatMap((r, i) => (bad.has(i) ? [] : [{ from: r.from, to: r.to, code: r.code } as Redirect]));
}

/** The compiled table the Worker keeps per version: normalised `from` → rule. */
export type RedirectTable = Map<string, Redirect>;
export function redirectTable(list: unknown): RedirectTable {
  const m: RedirectTable = new Map();
  if (!Array.isArray(list)) return m;
  for (const r of list.slice(0, REDIRECTS_MAX)) {
    if (r && typeof r === "object" && pathShape(r.from) && (r.code === 301 || r.code === 302) && typeof r.to === "string" &&
      (pathShape(r.to) || httpsTarget(r.to)) && !isReservedPath(r.from) && normPath(r.from) !== "/") {
      const k = normPath(r.from);
      if (!m.has(k)) m.set(k, { from: r.from, to: r.to, code: r.code });
    }
  }
  return m;
}

/**
 * The redirect for a request path (and its query) or null. The visitor's query string is kept when the target has
 * none (campaign tags survive a moved landing page).
 */
export function matchRedirect(t: RedirectTable, path: string, search = ""): { location: string; code: 301 | 302 } | null {
  if (!t.size || isReservedPath(path)) return null;
  const r = t.get(normPath(path));
  if (!r) return null;
  const q = search && search !== "?" ? (search.startsWith("?") ? search : "?" + search) : "";
  const location = r.to.includes("?") || !q ? r.to : r.to.replace(/#.*$/, "") + q + (r.to.includes("#") ? r.to.slice(r.to.indexOf("#")) : "");
  return { location, code: r.code };
}

/**
 * After a page's address changes from `oldSlug` to `newSlug`: the list with `/old/ → /new/` (301) added, rules that
 * pointed at the old address pointed at the new one (no chains), and a rule taking the new address away dropped.
 */
export function addSlugMove(list: Redirect[] | undefined, oldSlug: string, newSlug: string): Redirect[] {
  const from = `/${oldSlug}/`, to = `/${newSlug}/`;
  const nf = normPath(from), nt = normPath(to);
  const out = (list ?? [])
    .filter((r) => normPath(r.from) !== nt && normPath(r.from) !== nf)
    .map((r) => (pathShape(r.to) && normPath(r.to) === nf ? { ...r, to } : r));
  return out.length >= REDIRECTS_MAX ? out : [...out, { from, to, code: 301 }];
}

/**
 * Warnings for the pre-publish check (never a block): a rule whose `from` is the address of a page of the site (the
 * page can no longer be reached there), and a rule to a page address the site does not have. `slugs`: the site's page
 * slugs (home = ""); `langs`: its extra language prefixes.
 */
export function redirectWarnings(list: unknown, slugs: string[], langs: string[] = []): { i: number; kind: "hides_page" | "to_missing"; slug: string }[] {
  if (!Array.isArray(list)) return [];
  const pages = new Set<string>();
  for (const s of slugs) {
    pages.add(normPath("/" + s));
    for (const l of langs) pages.add(normPath(`/${l}/${s}`));
  }
  const froms = new Set(list.flatMap((x: { from?: unknown }) => (x && typeof x.from === "string" ? [normPath(x.from)] : [])));
  const out: { i: number; kind: "hides_page" | "to_missing"; slug: string }[] = [];
  list.slice(0, REDIRECTS_MAX).forEach((r, i) => {
    if (!r || typeof r !== "object") return;
    if (typeof r.from === "string" && pages.has(normPath(r.from))) out.push({ i, kind: "hides_page", slug: normPath(r.from) });
    // Only a one-level path can be a page of this builder (`/slug/` or `/<lang>/slug/`); deeper paths are left alone.
    if (typeof r.to === "string" && pathShape(r.to)) {
      const n = normPath(r.to);
      const parts = n.split("/").filter(Boolean);
      const pageLike = parts.length === 1 || (parts.length === 2 && langs.includes(parts[0]));
      if (pageLike && !pages.has(n) && !froms.has(n)) out.push({ i, kind: "to_missing", slug: n });
    }
  });
  return out;
}
