// Builder v2 validation (spec 025, contracts/builder-v2.md): one page draft `{schema: 2, …}` checked against the
// catalogue (catalog.ts). Called by `validateSite` (schema.ts) for every page whose draft says `schema: 2`, so the
// Worker, the editor, the AI check, platform-admin and the renderer all use the same rules. Unknown fields are refused;
// limits: depth (fixed by the tree rules), nodes per page, text lengths, style value ranges.

import type { SchemaError } from "./types.ts";
import type { Field2, NodeDef } from "./catalog.ts";
import {
  ANIMATIONS, BG_KEYS, BG_SIZES, CLASSES, COLOR_TOKENS, HEX, ICON_NAMES, LAYOUTS, LIMITS, NODES, PAGE_KEYS2, PAGE_SETTINGS,
  SPACE, STYLE_KEYS, STYLE_TOP, SWATCH_REF,
} from "./catalog.ts";
import type { Field } from "./library1.ts";
import { checkField, checkI18n, isObj, unknownKeys } from "./schema.ts";
import { richParse } from "./rich.ts";
import { ANCHOR, isLink, parseLink } from "./links.ts";
import { EMBEDS } from "./catalog.ts";
import { stockError } from "./stock.ts";
import { isEmbedUrl } from "./embed.ts";
import { redirectErrors } from "./redirects.ts";
import { CODE_MAX_BYTES, CODE_MAX_PER_PAGE, codeBytes } from "./code.ts";
import { isFactKey, VERTICALS } from "./honesty.ts";

/** Fix round (honesty.ts): props every node accepts — sample content, editor notes, data requirements, verticals. */
export const COMMON_PROPS = ["example", "hint", "requires", "vertical", "by_vertical", "by_fact", "collapse"] as const;
const VERTICAL_RE = new RegExp(`^!?(${VERTICALS.join("|")})$`);

function checkCommon(def: NodeDef, props: Record<string, unknown>, w: Walk, path: string): void {
  if (props.example !== undefined && typeof props.example !== "boolean") w.errs.push({ path: `${path}.example`, code: "not_bool" });
  if (props.hint !== undefined && typeof props.hint !== "boolean") checkI18n(props.hint, { max: 300, multiline: true }, w.langs, `${path}.hint`, w.errs);
  if (props.requires !== undefined) {
    const list = typeof props.requires === "string" ? [props.requires] : props.requires;
    if (!Array.isArray(list) || list.length > 6 || !list.every(isFactKey)) w.errs.push({ path: `${path}.requires`, code: "bad_value" });
  }
  if (props.vertical !== undefined) {
    const list = typeof props.vertical === "string" ? [props.vertical] : props.vertical;
    if (!Array.isArray(list) || list.length > 8 || !list.every((x) => typeof x === "string" && VERTICAL_RE.test(x))) w.errs.push({ path: `${path}.vertical`, code: "bad_value" });
  }
  if (props.by_vertical !== undefined) {
    const bv = props.by_vertical;
    if (!isObj(bv)) w.errs.push({ path: `${path}.by_vertical`, code: "not_object" });
    else {
      for (const [k, over] of Object.entries(bv)) {
        const p = `${path}.by_vertical.${k}`;
        if (k !== "other" && !(VERTICALS as readonly string[]).includes(k)) w.errs.push({ path: p, code: "unknown_field" });
        else if (!isObj(over)) w.errs.push({ path: p, code: "not_object" });
        else {
          unknownKeys(over, Object.keys(def.props), p, w.errs);
          for (const [kk, f] of Object.entries(def.props)) if (kk in over) checkField2(over[kk], f, w.langs, `${p}.${kk}`, w.errs);
        }
      }
    }
  }
  // Fix round 2: prop overrides by the clinic's facts, `{ "sold_price": {...}, "!doctors:2+services:2": {...} }`.
  if (props.by_fact !== undefined) {
    const bf = props.by_fact;
    if (!isObj(bf) || Object.keys(bf).length > 6) w.errs.push({ path: `${path}.by_fact`, code: "not_object" });
    else {
      for (const [k, over] of Object.entries(bf)) {
        const p = `${path}.by_fact.${k}`;
        if (!k.split("+").every(isFactKey)) w.errs.push({ path: p, code: "unknown_field" });
        else if (!isObj(over)) w.errs.push({ path: p, code: "not_object" });
        else {
          unknownKeys(over, Object.keys(def.props), p, w.errs);
          for (const [kk, f] of Object.entries(def.props)) if (kk in over) checkField2(over[kk], f, w.langs, `${p}.${kk}`, w.errs);
        }
      }
    }
  }
  if (props.collapse !== undefined && props.collapse !== "never" && props.collapse !== "auto") w.errs.push({ path: `${path}.collapse`, code: "bad_value" });
}

export const NODE_ID = /^[a-z0-9]{1,12}$/;
const NODE_KEYS = ["id", "type", "props", "style", "children"];
const REF_ID = /^[A-Za-z0-9_-]{1,64}$/;
const DATETIME = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])T([01]\d|2[0-3]):[0-5]\d$/;
const VID = /^[A-Za-z0-9_-]{6,20}$/;
const CODE = /^[a-z0-9-]{3,24}$/;

export const isColor = (v: unknown): v is string =>
  typeof v === "string" && ((COLOR_TOKENS as readonly string[]).includes(v) || HEX.test(v) || SWATCH_REF.test(v));

interface Walk {
  /** Custom code allowed here (false: templates without the platform's consent). */
  code: boolean;
  codes: number;
  langs: string[];
  errs: SchemaError[];
  ids: Set<string>;
  anchors: Set<string>;
  count: number;
}

/** One field of an element / widget / page setting (v1 kinds through schema.ts, v2 kinds here). */
export function checkField2(v: unknown, f: Field2, langs: string[], path: string, errs: SchemaError[]): void {
  switch (f.k) {
    case "rich": {
      checkI18n(v, { max: f.max, multiline: true }, langs, path, errs);
      if (isObj(v)) {
        for (const [lang, s] of Object.entries(v)) {
          if (typeof s !== "string" || !langs.includes(lang)) continue;
          if (richParse(s, (l) => (isLink(l) ? { href: "#", ext: false } : null)).bad.length) errs.push({ path: `${path}.${lang}`, code: "bad_link" });
        }
      }
      return;
    }
    case "int":
      if (typeof v !== "number" || !Number.isInteger(v) || v < f.min || v > f.max) errs.push({ path, code: "bad_value" });
      return;
    case "ref":
      if (typeof v !== "string" || !REF_ID.test(v)) errs.push({ path, code: "bad_id" });
      return;
    case "stock": {
      const e = stockError(v);
      if (e) errs.push({ path, code: e });
      return;
    }
    case "datetime":
      if (typeof v !== "string" || !DATETIME.test(v)) errs.push({ path, code: "bad_date" });
      return;
    case "embed":
      if (!isEmbedUrl(v)) errs.push({ path, code: "bad_link" });
      return;
    case "link":
      if (!isLink(v)) errs.push({ path, code: "bad_link" });
      return;
    case "color":
      if (!isColor(v)) errs.push({ path, code: "bad_color" });
      return;
    case "icon":
      if (typeof v !== "string" || !(ICON_NAMES as readonly string[]).includes(v)) errs.push({ path, code: "bad_value" });
      return;
    case "vid":
      if (typeof v !== "string" || !VID.test(v)) errs.push({ path, code: "bad_value" });
      return;
    case "code":
      if (typeof v !== "string" || !CODE.test(v)) errs.push({ path, code: "bad_value" });
      return;
    case "anchor":
      if (typeof v !== "string" || !ANCHOR.test(v)) errs.push({ path, code: "bad_anchor" });
      return;
    case "redirects":
      for (const e of redirectErrors(v)) errs.push({ path: e.i < 0 ? path : `${path}[${e.i}]`, code: e.code });
      return;
    case "plain":
      if (typeof v !== "string") errs.push({ path, code: "not_string" });
      else if (v.includes("\u0000")) errs.push({ path, code: "bad_character" });
      else if ([...v].length > f.max) errs.push({ path, code: "too_long" });
      else if (f.pattern && !new RegExp(f.pattern).test(v)) errs.push({ path, code: "bad_value" });
      return;
    case "list":
      if (!Array.isArray(v)) return void errs.push({ path, code: "not_list" });
      if (v.length > f.max) errs.push({ path, code: "too_many" });
      v.forEach((item, i) => {
        const p = `${path}[${i}]`;
        if (!isObj(item)) {
          errs.push({ path: p, code: "not_object" });
          return;
        }
        // Fix round: any list item may be a template example (honesty.ts); fix round 2: or bound to clinic data
        // (`requires`, e.g. a promise) or to verticals.
        unknownKeys(item, [...Object.keys(f.of), "example", "requires", "vertical"], p, errs);
        if (item.example !== undefined && typeof item.example !== "boolean") errs.push({ path: `${p}.example`, code: "not_bool" });
        if (item.requires !== undefined) {
          const rl = typeof item.requires === "string" ? [item.requires] : item.requires;
          if (!Array.isArray(rl) || rl.length > 4 || !rl.every(isFactKey)) errs.push({ path: `${p}.requires`, code: "bad_value" });
        }
        if (item.vertical !== undefined) {
          const vl = typeof item.vertical === "string" ? [item.vertical] : item.vertical;
          if (!Array.isArray(vl) || vl.length > 8 || !vl.every((x) => typeof x === "string" && VERTICAL_RE.test(x))) errs.push({ path: `${p}.vertical`, code: "bad_value" });
        }
        for (const [k, sub] of Object.entries(f.of)) if (k in item && k !== "example") checkField2(item[k], sub as Field2, langs, `${p}.${k}`, errs);
      });
      return;
    default:
      checkField(v, f as Field, langs, path, errs);
  }
}

function checkBg(v: unknown, path: string, errs: SchemaError[]): void {
  if (!isObj(v)) return void errs.push({ path, code: "not_object" });
  unknownKeys(v, BG_KEYS, path, errs);
  if (v.color !== undefined && !isColor(v.color)) errs.push({ path: `${path}.color`, code: "bad_color" });
  if (v.grad !== undefined) {
    const g = v.grad;
    if (!isObj(g)) errs.push({ path: `${path}.grad`, code: "not_object" });
    else {
      unknownKeys(g, ["from", "to", "angle"], `${path}.grad`, errs);
      if (!isColor(g.from) || !isColor(g.to)) errs.push({ path: `${path}.grad`, code: "bad_color" });
      if (typeof g.angle !== "number" || !Number.isInteger(g.angle) || g.angle < 0 || g.angle > 359) errs.push({ path: `${path}.grad.angle`, code: "bad_value" });
    }
  }
  if (v.img !== undefined) checkField(v.img, { k: "image" }, [], `${path}.img`, errs);
  if (v.stock !== undefined && stockError(v.stock)) errs.push({ path: `${path}.stock`, code: stockError(v.stock)! });
  for (const k of ["fx", "fy"]) {
    if (v[k] !== undefined && (typeof v[k] !== "number" || !Number.isInteger(v[k]) || (v[k] as number) < 0 || (v[k] as number) > 100)) {
      errs.push({ path: `${path}.${k}`, code: "bad_value" });
    }
  }
  if (v.size !== undefined && !(BG_SIZES as readonly unknown[]).includes(v.size)) errs.push({ path: `${path}.size`, code: "bad_value" });
  if (v.fixed !== undefined && typeof v.fixed !== "boolean") errs.push({ path: `${path}.fixed`, code: "not_bool" });
  if (v.overlay !== undefined && !isColor(v.overlay)) errs.push({ path: `${path}.overlay`, code: "bad_color" });
  if (v.ov !== undefined && (typeof v.ov !== "number" || !Number.isInteger(v.ov) || v.ov < 0 || v.ov > 90)) errs.push({ path: `${path}.ov`, code: "bad_value" });
}

/** The typed style object of a node. */
export function checkStyle(v: unknown, path: string, errs: SchemaError[], isSection: boolean): void {
  if (!isObj(v)) return void errs.push({ path, code: "not_object" });
  unknownKeys(v, STYLE_TOP, path, errs);
  for (const bp of ["desktop", "tablet", "phone"]) {
    const s = v[bp];
    if (s === undefined) continue;
    const p = `${path}.${bp}`;
    if (!isObj(s)) {
      errs.push({ path: p, code: "not_object" });
      continue;
    }
    for (const [k, x] of Object.entries(s)) {
      const c = STYLE_KEYS[k];
      const kp = `${p}.${k}`;
      if (!c) {
        errs.push({ path: kp, code: "unknown_field" });
        continue;
      }
      const intIn = (min: number, max: number) => typeof x === "number" && Number.isInteger(x) && x >= min && x <= max;
      switch (c.k) {
        case "step":
          if (!intIn(0, SPACE.length - 1)) errs.push({ path: kp, code: "bad_value" });
          break;
        case "int":
          if (!intIn(c.min, c.max)) errs.push({ path: kp, code: "bad_value" });
          break;
        case "enum":
          if (!c.values.includes(x as string | number)) errs.push({ path: kp, code: "bad_value" });
          break;
        case "bool":
          if (typeof x !== "boolean") errs.push({ path: kp, code: "not_bool" });
          break;
        case "color":
          if (!isColor(x)) errs.push({ path: kp, code: "bad_color" });
          break;
        case "width":
          if (!(x === "auto" || x === "full" || intIn(10, 100))) errs.push({ path: kp, code: "bad_value" });
          break;
        case "bg":
          checkBg(x, kp, errs);
          break;
      }
    }
  }
  if (v.anim !== undefined && !(ANIMATIONS as readonly unknown[]).includes(v.anim)) errs.push({ path: `${path}.anim`, code: "bad_value" });
  if (v.delay !== undefined && (typeof v.delay !== "number" || !Number.isInteger(v.delay) || v.delay < 0 || v.delay > 1200)) {
    errs.push({ path: `${path}.delay`, code: "bad_value" });
  }
  if (v.cls !== undefined) {
    if (!Array.isArray(v.cls) || v.cls.length > 4 || new Set(v.cls).size !== v.cls.length ||
      v.cls.some((c) => !(CLASSES as readonly unknown[]).includes(c))) errs.push({ path: `${path}.cls`, code: "bad_value" });
  }
  if (v.sticky !== undefined && (typeof v.sticky !== "boolean" || !isSection)) errs.push({ path: `${path}.sticky`, code: "bad_value" });
}

function checkProps(def: NodeDef, props: unknown, w: Walk, path: string): void {
  if (props === undefined) return;
  if (!isObj(props)) return void w.errs.push({ path, code: "not_object" });
  unknownKeys(props, [...Object.keys(def.props), ...COMMON_PROPS], path, w.errs);
  for (const [k, f] of Object.entries(def.props)) if (k in props && !(COMMON_PROPS as readonly string[]).includes(k)) checkField2(props[k], f, w.langs, `${path}.${k}`, w.errs);
  checkCommon(def, props, w, path);
  // Rules across fields.
  if (def.type === "video" && typeof props.vid === "string") {
    const prov = props.provider === "vimeo" ? "vimeo" : "youtube";
    if (!EMBEDS[prov].id.test(props.vid)) w.errs.push({ path: `${path}.vid`, code: "bad_value" });
  }
  // Spec 030: a picture without a description is a warning of the editor's checks («صورة من غير وصف»), never an error:
  // it used to stop the whole page from saving the moment a picture was added. The page renders it with alt="".
  if (def.type === "social" && Array.isArray(props.items)) {
    props.items.forEach((it, i) => {
      if (isObj(it) && it.url !== undefined && parseLink(it.url)?.kind !== "url") w.errs.push({ path: `${path}.items[${i}].url`, code: "bad_link" });
    });
  }
  if (def.type === "code") {
    if (!w.code) w.errs.push({ path, code: "not_allowed" });
    if (codeBytes(props) > CODE_MAX_BYTES) w.errs.push({ path, code: "too_large" });
    if (++w.codes > CODE_MAX_PER_PAGE) w.errs.push({ path, code: "too_many" });
  }
  if (def.type === "section" && typeof props.anchor === "string") {
    if (w.anchors.has(props.anchor)) w.errs.push({ path: `${path}.anchor`, code: "duplicate_anchor" });
    w.anchors.add(props.anchor);
  }
}

function checkNode(n: unknown, expect: "section" | "row" | "column" | "item", w: Walk, path: string): void {
  if (!isObj(n)) return void w.errs.push({ path, code: "not_object" });
  w.count++;
  unknownKeys(n, NODE_KEYS, path, w.errs);
  if (typeof n.id !== "string" || !NODE_ID.test(n.id)) w.errs.push({ path: `${path}.id`, code: "bad_id" });
  else if (w.ids.has(n.id)) w.errs.push({ path: `${path}.id`, code: "duplicate_id" });
  else w.ids.add(n.id);
  const def = typeof n.type === "string" && Object.hasOwn(NODES, n.type) ? NODES[n.type] : null;
  const kindOk = def && (expect === "item" ? def.kind === "element" || def.kind === "widget" : def.kind === expect);
  if (!def || !kindOk) {
    w.errs.push({ path: `${path}.type`, code: def ? "bad_nesting" : "unknown_type" });
    return;
  }
  checkProps(def, n.props, w, `${path}.props`);
  if (n.style !== undefined) checkStyle(n.style, `${path}.style`, w.errs, def.kind === "section");
  const kids = n.children;
  if (def.kind === "element" || def.kind === "widget") {
    if (kids !== undefined) w.errs.push({ path: `${path}.children`, code: "unknown_field" });
    return;
  }
  if (!Array.isArray(kids)) return void w.errs.push({ path: `${path}.children`, code: "not_list" });
  if (def.kind === "section") {
    if (kids.length === 0) w.errs.push({ path: `${path}.children`, code: "empty_section" });
    if (kids.length > LIMITS.rowsPerSection) w.errs.push({ path: `${path}.children`, code: "too_many" });
    kids.forEach((k, i) => checkNode(k, "row", w, `${path}.children[${i}]`));
  } else if (def.kind === "row") {
    const layout = isObj(n.props) && typeof n.props.layout === "string" ? n.props.layout : "1";
    const cols = LAYOUTS[layout];
    if (cols && kids.length !== cols.length) w.errs.push({ path: `${path}.children`, code: "bad_layout" });
    kids.slice(0, 4).forEach((k, i) => checkNode(k, "column", w, `${path}.children[${i}]`));
  } else {
    if (kids.length > LIMITS.itemsPerColumn) w.errs.push({ path: `${path}.children`, code: "too_many" });
    kids.forEach((k, i) => checkNode(k, "item", w, `${path}.children[${i}]`));
  }
  if (w.count > LIMITS.nodesPerPage && !w.errs.some((e) => e.code === "too_many_nodes")) {
    w.errs.push({ path, code: "too_many_nodes" });
  }
}

/** A v2 page draft. `home`: only the home page carries the site's header and footer. */
export function validateDraftV2(d: Record<string, unknown>, langs: string[], path: string, errs: SchemaError[], home: boolean, code = true): void {
  unknownKeys(d, PAGE_KEYS2, path, errs);
  if (d.schema !== 2) errs.push({ path: `${path}.schema`, code: "unknown_version" });
  const w: Walk = { code, codes: 0, langs, errs, ids: new Set(), anchors: new Set(), count: 0 };
  if (d.page !== undefined) {
    if (!isObj(d.page)) errs.push({ path: `${path}.page`, code: "not_object" });
    else {
      unknownKeys(d.page, Object.keys(PAGE_SETTINGS), `${path}.page`, errs);
      for (const [k, f] of Object.entries(PAGE_SETTINGS)) if (k in d.page) checkField2(d.page[k], f, langs, `${path}.page.${k}`, errs);
      // Redirects are site-wide: only the home page carries them.
      if (!home && "redirects" in d.page) errs.push({ path: `${path}.page.redirects`, code: "not_allowed" });
    }
  }
  for (const k of ["header", "footer"] as const) {
    if (d[k] === undefined) continue;
    if (!home) errs.push({ path: `${path}.${k}`, code: "not_allowed" });
    else checkNode(d[k], "section", w, `${path}.${k}`);
  }
  if (!Array.isArray(d.sections)) return void errs.push({ path: `${path}.sections`, code: "not_list" });
  if (d.sections.length > LIMITS.sections) errs.push({ path: `${path}.sections`, code: "too_many" });
  d.sections.forEach((s, i) => checkNode(s, "section", w, `${path}.sections[${i}]`));
  try {
    if (new TextEncoder().encode(JSON.stringify(d)).byteLength > LIMITS.draftBytes) errs.push({ path, code: "too_large" });
  } catch {
    errs.push({ path, code: "not_object" });
  }
}

/** Every node of a v2 draft (header, sections, footer) in document order, with its parent section. */
export function* walkNodes(d: { sections?: unknown; header?: unknown; footer?: unknown }): Generator<{ node: Record<string, unknown>; section: Record<string, unknown> }> {
  const tops = [d.header, ...(Array.isArray(d.sections) ? d.sections : []), d.footer].filter(isObj);
  for (const s of tops) {
    // Depth first, children in order (document order).
    const stack: Record<string, unknown>[] = [s];
    while (stack.length) {
      const n = stack.pop()!;
      yield { node: n, section: s };
      if (Array.isArray(n.children)) for (const c of [...n.children].reverse()) if (isObj(c)) stack.push(c);
    }
  }
}
