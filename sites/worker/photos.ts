// In-editor photo search (spec 026 gaps): «صور جاهزة» in the media dialog searches Unsplash through the Worker, so the
// access key (Worker secret `UNSPLASH_ACCESS_KEY`) never reaches the browser.
//
//   GET  /_admin/photos/search?q=&orientation=&page=&people=   editor session → {ok, results: Stock[], total_pages}
//   POST /_admin/photos/use {id}                               editor session → {ok}: Unsplash's download tracking
//
// The chosen photo is stored as a hotlinked starter-photo reference (src/stock.ts): never copied, never counted in the
// clinic's 100 MB, credited to the photographer on the page. Arabic clinic words are translated to English search
// terms (Unsplash searches English best). "No people" (the default) drops photos whose description or tags show a
// person — a model must never pass for the clinic's doctor or patient.
//
// Rate limits. The demo key allows 50 requests an hour for the whole platform, so: every answer is cached at the edge
// for six hours per normalised query; each site may search 20 times per 10 minutes (per isolate); and when Unsplash
// says the hour is nearly used up (`X-Ratelimit-Remaining` ≤ 2) or refuses (403 / 429), a cool-down marker in the
// edge cache answers `try_later` until the next hour, which the editor shows as «جرّب بعد شوية». Production needs the
// key approved by Unsplash (5 000 requests an hour): see sites/README.md § Photo search.

import type { Stock } from "../src/stock.ts";
import { isStock } from "../src/stock.ts";

export interface PhotoEnv {
  UNSPLASH_ACCESS_KEY?: string;
}

const API = "https://api.unsplash.com";
const ID_RE = /^[A-Za-z0-9_-]{6,40}$/;
export const SEARCH_TTL = 6 * 3600;
const PER_SITE = 20;
const PER_SITE_WINDOW = 10 * 60_000;

/** Arabic (and Egyptian) clinic words → English search terms. Unknown words pass through as typed. */
export const AR_EN: Record<string, string> = {
  "عيادة": "clinic", "عياده": "clinic", "عيادات": "clinic", "مستشفى": "hospital", "مركز": "medical center", "مركز طبي": "medical center",
  "أسنان": "dental", "اسنان": "dental", "سنان": "dental", "ضرس": "tooth", "سنة": "tooth", "تقويم": "braces orthodontics", "زراعة": "dental implant",
  "تبييض": "teeth whitening", "ابتسامة": "smile", "ابتسامه": "smile", "حشو": "dental filling", "عصب": "root canal",
  "جلدية": "dermatology skincare", "جلديه": "dermatology skincare", "بشرة": "skincare", "بشره": "skincare", "تجميل": "aesthetic clinic", "ليزر": "laser treatment",
  "عيون": "ophthalmology eye", "عين": "eye", "نظارة": "glasses", "نضارة": "glasses",
  "أطفال": "pediatric", "اطفال": "pediatric", "طفل": "child", "رضيع": "baby", "نساء": "gynecology", "ولادة": "maternity", "حمل": "pregnancy",
  "عظام": "orthopedic", "علاج طبيعي": "physiotherapy", "طبيعي": "physiotherapy", "قلب": "cardiology heart", "باطنة": "internal medicine",
  "معمل": "laboratory", "تحاليل": "medical laboratory", "أشعة": "radiology x-ray", "اشعة": "radiology x-ray", "صيدلية": "pharmacy",
  "دكتور": "doctor", "دكتورة": "doctor", "طبيب": "doctor", "طبيبة": "doctor", "ممرضة": "nurse", "مريض": "patient",
  "استقبال": "reception", "ريسبشن": "reception lobby", "انتظار": "waiting room", "غرفة": "room", "كرسي": "chair", "جهاز": "medical equipment", "أجهزة": "medical equipment",
  "أدوات": "instruments", "ادوات": "instruments", "تعقيم": "sterilization", "نظافة": "clean", "مبنى": "building", "واجهة": "building facade",
  "ديكور": "interior", "تصميم": "interior design", "مكتب": "office", "نبات": "plant", "نباتات": "plants", "ضوء": "light", "نور": "light",
  "أبيض": "white", "ابيض": "white", "أزرق": "blue", "ازرق": "blue", "أخضر": "green", "اخضر": "green", "خشب": "wood", "رخام": "marble",
  "هادي": "calm", "هادئ": "calm", "حديث": "modern", "فاخر": "luxury", "بسيط": "minimal", "مودرن": "modern",
};

/** The English query for what the owner typed (longest Arabic phrases first; Arabic-Indic digits to Latin). */
export function toEnglish(q: string): string {
  let s = q.normalize("NFKC").replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x660)).replace(/[ً-ْـ]/g, "").trim().toLowerCase();
  const keys = Object.keys(AR_EN).sort((a, b) => b.length - a.length);
  for (const k of keys) s = s.split(k).join(` ${AR_EN[k]} `);
  s = s.replace(/[؀-ۿ]+/g, " ");
  return s.replace(/[^a-z0-9 -]/g, " ").replace(/\s+/g, " ").trim().slice(0, 80);
}

const PERSON = /\b(person|people|man|men|woman|women|girl|boy|child|children|kid|kids|baby|doctor|nurse|patient|dentist|surgeon|portrait|face|smiling|smile|selfie|couple|family|human|model|hands?|crowd|team)\b/i;

interface Raw {
  id?: unknown; width?: unknown; height?: unknown; description?: unknown; alt_description?: unknown; color?: unknown;
  urls?: { raw?: unknown; small?: unknown; thumb?: unknown };
  links?: { html?: unknown };
  user?: { name?: unknown; links?: { html?: unknown } };
  tags?: { title?: unknown }[];
}

/** One search result as a starter-photo reference plus the thumbnail and colour the grid needs; null when unusable. */
export function toStock(r: Raw): (Stock & { thumb: string; color: string | null; alt: string }) | null {
  if (!r || typeof r.id !== "string" || !ID_RE.test(r.id)) return null;
  const raw = typeof r.urls?.raw === "string" ? r.urls.raw.split("?")[0] : "";
  const words = [r.description, r.alt_description, ...(Array.isArray(r.tags) ? r.tags.map((t) => t?.title) : [])].filter((x) => typeof x === "string").join(" ");
  const st: Stock = {
    provider: "unsplash",
    id: r.id,
    url: raw,
    author: typeof r.user?.name === "string" ? r.user.name.replace(/[\u0000-\u001f<>]/g, "").trim().slice(0, 80) : "",
    author_url: typeof r.user?.links?.html === "string" ? r.user.links.html : "",
    source_url: typeof r.links?.html === "string" ? r.links.html.split("?")[0] : "",
    ...(typeof r.width === "number" && Number.isInteger(r.width) && r.width > 0 && r.width <= 20000 ? { w: r.width } : {}),
    ...(typeof r.height === "number" && Number.isInteger(r.height) && r.height > 0 && r.height <= 20000 ? { h: r.height } : {}),
    people: PERSON.test(words),
  };
  if (!isStock(st)) return null;
  return { ...st, thumb: `${raw}?w=400&fit=max&auto=format&q=60`, color: typeof r.color === "string" && /^#[0-9a-fA-F]{6}$/.test(r.color) ? r.color : null,
    alt: typeof r.alt_description === "string" ? r.alt_description.slice(0, 140) : "" };
}

/** Normalised search input, or null when it is not a search. */
export function searchInput(u: URLSearchParams): { q: string; en: string; orientation: string | null; page: number; people: boolean } | null {
  const q = (u.get("q") ?? "").trim().slice(0, 80);
  const en = toEnglish(q);
  if (!en) return null;
  const o = u.get("orientation");
  const orientation = o === "landscape" || o === "portrait" || o === "squarish" ? o : null;
  const page = Math.min(Math.max(Number.parseInt(u.get("page") ?? "1", 10) || 1, 1), 10);
  return { q, en, orientation, page, people: u.get("people") === "1" };
}

const hits = new Map<string, number[]>();
/** Per-site search allowance in this isolate (20 per 10 minutes). */
export function siteOver(host: string, now = Date.now()): boolean {
  const h = (hits.get(host) ?? []).filter((t) => t > now - PER_SITE_WINDOW);
  if (h.length >= PER_SITE) {
    hits.set(host, h);
    return true;
  }
  h.push(now);
  hits.set(host, h);
  if (hits.size > 5000) hits.clear();
  return false;
}

/** The edge cache (`caches.default` in Workers). */
const edge = (): Cache => (caches as unknown as { default: Cache }).default;

const COOL = "https://photos.synapse.internal/cooldown";
type Out = { status: number; data: Record<string, unknown> };

async function cooling(): Promise<boolean> {
  return !!(await edge().match(new Request(COOL)));
}
async function coolDown(ctxWait: (p: Promise<unknown>) => void): Promise<void> {
  const left = 3600 - (Math.floor(Date.now() / 1000) % 3600) + 30;
  ctxWait(edge().put(new Request(COOL), new Response("1", { headers: { "cache-control": `public, max-age=${left}` } })));
}

/** `GET /_admin/photos/search`: cached answer, else Unsplash (when not cooling down and the site has searches left). */
export async function photoSearch(env: PhotoEnv, host: string, u: URLSearchParams, wait: (p: Promise<unknown>) => void, fetcher: typeof fetch = fetch): Promise<Out> {
  const inp = searchInput(u);
  if (!inp) return { status: 400, data: { code: "invalid_value" } };
  if (!env.UNSPLASH_ACCESS_KEY) return { status: 503, data: { code: "photos_off" } };
  const key = new Request(`https://photos.synapse.internal/search?q=${encodeURIComponent(inp.en)}&o=${inp.orientation ?? ""}&p=${inp.page}`);
  let body: { results?: Raw[]; total_pages?: number } | null = null;
  const hit = await edge().match(key);
  if (hit) body = await hit.json();
  else {
    if (await cooling()) return { status: 429, data: { code: "try_later" } };
    if (siteOver(host)) return { status: 429, data: { code: "try_later" } };
    const q = new URLSearchParams({ query: inp.en, page: String(inp.page), per_page: "24", content_filter: "high" });
    if (inp.orientation) q.set("orientation", inp.orientation);
    const r = await fetcher(`${API}/search/photos?${q}`, { headers: { authorization: `Client-ID ${env.UNSPLASH_ACCESS_KEY}`, "accept-version": "v1" } });
    const left = Number(r.headers.get("x-ratelimit-remaining") ?? "99");
    if (r.status === 403 || r.status === 429 || (Number.isFinite(left) && left <= 2)) await coolDown(wait);
    if (!r.ok) return { status: r.status === 403 || r.status === 429 ? 429 : 502, data: { code: r.status === 403 || r.status === 429 ? "try_later" : "server_error" } };
    body = await r.json().catch(() => null);
    if (!body) return { status: 502, data: { code: "server_error" } };
    const keep = { results: Array.isArray(body.results) ? body.results : [], total_pages: typeof body.total_pages === "number" ? body.total_pages : 1 };
    wait(edge().put(key, new Response(JSON.stringify(keep), { headers: { "content-type": "application/json", "cache-control": `public, max-age=${SEARCH_TTL}` } })));
  }
  const all = (body?.results ?? []).map(toStock).filter((x): x is NonNullable<ReturnType<typeof toStock>> => !!x);
  const results = inp.people ? all : all.filter((x) => !x.people);
  return { status: 200, data: { ok: true, q: inp.q, en: inp.en, results, hidden: all.length - results.length, total_pages: Math.min(body?.total_pages ?? 1, 10) } };
}

/** `POST /_admin/photos/use {id}`: Unsplash's download tracking for the chosen photo (API guideline). */
export async function photoUse(env: PhotoEnv, id: unknown, fetcher: typeof fetch = fetch): Promise<Out> {
  if (typeof id !== "string" || !ID_RE.test(id)) return { status: 400, data: { code: "invalid_value" } };
  if (!env.UNSPLASH_ACCESS_KEY) return { status: 503, data: { code: "photos_off" } };
  if (await cooling()) return { status: 200, data: { ok: true, tracked: false } };
  const r = await fetcher(`${API}/photos/${id}/download`, { headers: { authorization: `Client-ID ${env.UNSPLASH_ACCESS_KEY}`, "accept-version": "v1" } }).catch(() => null);
  return { status: 200, data: { ok: true, tracked: !!r?.ok } };
}
