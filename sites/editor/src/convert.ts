// Our page JSON (contracts/section-schema.md) ⇄ Puck data. One Puck component per section type; Puck's own id is
// `<type>-<section id>`; the section id stays stable (`sid`) and a duplicated section gets a fresh one.

import { LIBRARY } from "../../src/index.ts";
import type { Field, PageDraft, Section } from "../../src/index.ts";

export interface PuckItem {
  type: string;
  props: Record<string, unknown> & { id: string };
}
export interface PuckData {
  root: { props: Record<string, unknown> };
  content: PuckItem[];
  zones?: Record<string, PuckItem[]>;
}

export function toPuck(draft: PageDraft): PuckData {
  return {
    root: { props: {} },
    content: draft.sections.filter((s) => Object.hasOwn(LIBRARY, s.type)).map((s) => ({
      type: s.type,
      props: { ...(s.content as Record<string, unknown>), id: `${s.type}-${s.id}`, sid: s.id, layout: s.settings ?? {} },
    })),
  };
}

function hashId(s: string): string {
  let h1 = 0x811c9dc5, h2 = 0x01000193;
  for (let i = 0; i < s.length; i++) {
    h1 = Math.imul(h1 ^ s.charCodeAt(i), 16777619) >>> 0;
    h2 = Math.imul(h2 ^ s.charCodeAt(i), 2246822519) >>> 0;
  }
  return ("s" + h1.toString(36) + h2.toString(36)).slice(0, 10);
}

function cleanText(v: unknown): unknown {
  if (!v || typeof v !== "object" || Array.isArray(v)) return v;
  const out: Record<string, unknown> = {};
  for (const [k, x] of Object.entries(v)) if (!(typeof x === "string" && x === "")) out[k] = x;
  return out;
}

function cleanValue(v: unknown, f: Field): unknown {
  if (f.k === "text") return cleanText(v);
  if (f.k === "list") {
    if (!Array.isArray(v)) return v;
    return v.map((it) => {
      if (!it || typeof it !== "object") return it;
      const o: Record<string, unknown> = {};
      for (const [k, sub] of Object.entries(f.of)) {
        const x = (it as Record<string, unknown>)[k];
        if (x !== undefined && x !== null && x !== "") o[k] = cleanValue(x, sub);
      }
      return o;
    });
  }
  return v;
}

function cleanLayout(v: unknown): Section["settings"] | undefined {
  if (!v || typeof v !== "object") return undefined;
  const out: Record<string, Record<string, unknown>> = {};
  for (const bp of ["desktop", "tablet", "mobile"]) {
    const b = (v as Record<string, unknown>)[bp];
    if (!b || typeof b !== "object") continue;
    const o: Record<string, unknown> = {};
    for (const [k, x] of Object.entries(b)) if (x !== undefined && x !== null && x !== "" && x !== false) o[k] = x;
    if (Object.keys(o).length) out[bp] = o;
  }
  return Object.keys(out).length ? (out as Section["settings"]) : undefined;
}

export function fromPuck(data: PuckData): PageDraft {
  const used = new Set<string>();
  const sections: Section[] = [];
  for (const item of data.content ?? []) {
    const spec = LIBRARY[item.type];
    if (!spec) continue;
    const p = item.props;
    let id = typeof p.sid === "string" && /^[a-z0-9]{1,12}$/.test(p.sid) ? p.sid : hashId(p.id);
    if (used.has(id)) id = hashId(p.id);
    while (used.has(id)) id = hashId(id + "x");
    used.add(id);
    const content: Record<string, unknown> = {};
    for (const [k, f] of Object.entries(spec.fields)) {
      const v = p[k];
      if (v === undefined || v === null || v === "") continue;
      content[k] = cleanValue(v, f);
    }
    const s: Section = { id, type: item.type, version: spec.version, content };
    const settings = cleanLayout(p.layout);
    if (settings) s.settings = settings;
    sections.push(s);
  }
  return { v: 1, sections };
}
