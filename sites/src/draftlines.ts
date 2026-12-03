// Fix round 3 (CRITIQUE3 P0-2): every text line of a page tree with its binding. A line is BOUND when it (or a node /
// list item above it) carries `example`, `hint` or a positive `requires`, or it sits in a `by_fact` override whose
// condition has a positive fact. Vertical filters do not bind (a derma line still has to be true for the derma clinic).
// Used by the library's authoring audit (library/audit.ts, test/fix3.test.ts) and the editor's pre-publish check.
type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => !!v && typeof v === "object" && !Array.isArray(v);
const positive = (rq: unknown) => (typeof rq === "string" ? [rq] : Array.isArray(rq) ? rq : []).some((k) => typeof k === "string" && !k.startsWith("!"));
const bindsHere = (o: Obj) => o.example === true || o.hint === true || isObj(o.hint) || positive(o.requires);
/** Prop keys that never hold visible copy. */
const SKIP = new Set(["alt", "link", "icon", "style", "anchor", "stock", "src", "cta_link", "menu", "sells_match", "query", "url", "network", "plate", "letter"]);

export interface LibLine { where: string; path: string; lang: string; text: string; bound: boolean }

function* texts(v: unknown, path: string, bound: boolean): Generator<{ path: string; lang: string; text: string; bound: boolean }> {
  if (Array.isArray(v)) {
    for (let i = 0; i < v.length; i++) yield* texts(v[i], `${path}[${i}]`, bound || (isObj(v[i]) && bindsHere(v[i] as Obj)));
    return;
  }
  if (!isObj(v)) return;
  if (typeof v.ar === "string" || typeof v.en === "string") {
    for (const l of ["ar", "en"]) if (typeof v[l] === "string" && (v[l] as string).trim()) yield { path, lang: l, text: v[l] as string, bound };
    if (isObj(v.v)) for (const [vk, vv] of Object.entries(v.v)) yield* texts(vv, `${path}.v.${vk}`, bound);
    return;
  }
  for (const [k, x] of Object.entries(v)) {
    if (SKIP.has(k)) continue;
    if (k === "by_fact" && isObj(x)) {
      for (const [cond, over] of Object.entries(x)) yield* texts(over, `${path}.by_fact[${cond}]`, bound || cond.split("+").some((c) => !c.startsWith("!")) || (isObj(over) && bindsHere(over)));
      continue;
    }
    if (k === "by_vertical" && isObj(x)) {
      for (const [vk, over] of Object.entries(x)) yield* texts(over, `${path}.by_vertical.${vk}`, bound || (isObj(over) && bindsHere(over)));
      continue;
    }
    yield* texts(x, `${path}.${k}`, bound);
  }
}

/** Core's mechanical marks (library/index.ts markExamples) that hold for any text: testimonials and insurance items are
 * examples, an offer with a typed price is an example, a counter / countdown is an example. */
const mechanical = (type: unknown, p: Obj) => type === "testimonials" || type === "insurance" || type === "counter" || type === "countdown" ||
  (type === "offer" && typeof p.price === "number" && p.offer_example !== true);

export function* walk(n: unknown, where: string, path: string, bound: boolean): Generator<LibLine> {
  if (!isObj(n)) return;
  const p = isObj(n.props) ? n.props : {};
  const b = bound || bindsHere(p) || mechanical(n.type, p);
  const id = typeof n.id === "string" ? n.id : String(n.type ?? "?");
  for (const t of texts(p, `${path}/${id}`, b)) yield { where, ...t };
  for (const c of Array.isArray(n.children) ? n.children : []) yield* walk(c, where, `${path}/${id}`, b);
}

/** The lines of one page draft (header, sections, footer). */
export function* draftLines(draft: unknown, where = ""): Generator<LibLine> {
  const o = (isObj(draft) ? draft : {}) as Obj;
  for (const s of [o.header, ...(Array.isArray(o.sections) ? o.sections : []), o.footer]) yield* walk(s, where, "", false);
}
