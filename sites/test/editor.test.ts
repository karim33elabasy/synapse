// Editor tree operations and inline rich text (spec 025 Phase B): insert / move / wrap rules, copy / paste id
// re-minting, per-breakpoint style merge, rich markup round trip. Run with the renderer tests: `deno test -A test/`.

import nodeAssert from "node:assert/strict";

const assert = (v: unknown, msg?: string) => nodeAssert.ok(v, msg);
const assertEquals = (a: unknown, b: unknown, msg?: string) => nodeAssert.deepStrictEqual(a, b, msg);
const assertNotEquals = (a: unknown, b: unknown, msg?: string) => nodeAssert.notDeepStrictEqual(a, b, msg);
import { NODES, newNode, validateSite } from "../src/index.ts";
import type { Node, PageDraftV2 } from "../src/index.ts";
import {
  collectIds, defaultTarget, duplicate, effective, find, flatten, forestIds, insert, kindOf, mintId, move, nudge, reMint, remove,
  resetBreakpoint, resolveTarget, ROOT, setLayout, setProps, setStyle, sourceOf, withStyle,
} from "../editor/src/tree.ts";
import type { Forest } from "../editor/src/tree.ts";
import { htmlToRich, richForEdit } from "../editor/src/richedit.ts";
import type { MiniNode } from "../editor/src/richedit.ts";

let seq = 0;
const ids = () => `n${(seq++).toString(36)}`;
const used = () => new Set<string>();

function page(): Forest {
  seq = 0;
  const s = newNode("section", ids, "1-1");
  s.children![0].children![0].children!.push(newNode("heading", ids));
  s.children![0].children![1].children!.push(newNode("text", ids), newNode("button", ids));
  return { sections: [s] };
}

/** The forest as a home page draft, checked by the same validator as the Worker. */
function valid(f: Forest): string[] {
  const draft: PageDraftV2 = { schema: 2, sections: f.sections, ...(f.header ? { header: f.header } : {}), ...(f.footer ? { footer: f.footer } : {}) };
  const r = validateSite({ subdomain: "test", default_lang: "ar", extra_langs: ["en"] }, [{ slug: "", kind: "home", title: {}, draft }]);
  return r.errors.map((e) => `${e.path} ${e.code}`);
}

Deno.test("editor tree: an element dropped on an empty page gets a section, a row and a column", () => {
  const f: Forest = { sections: [] };
  const h = newNode("heading", ids);
  const r = insert(f, h, { parent: ROOT, index: 0 }, forestIds(f));
  assertEquals(r.forest.sections.length, 1);
  const s = r.forest.sections[0];
  assertEquals([s.type, s.children![0].type, s.children![0].children![0].type], ["section", "row", "column"]);
  assertEquals(s.children![0].children![0].children![0].id, h.id);
  assertEquals(r.select, h.id);
  assertEquals(valid(r.forest), []);
});

Deno.test("editor tree: an element dropped on a section becomes a new row; a row dropped in a column is lifted after it", () => {
  const f = page();
  const sec = f.sections[0];
  const r1 = insert(f, newNode("image", ids), { parent: sec.id, index: 1 });
  assertEquals(r1.forest.sections[0].children!.length, 2);
  assertEquals(r1.forest.sections[0].children![1].type, "row");
  const col = sec.children![0].children![0];
  const row = newNode("row", ids, "1-1-1");
  const at = resolveTarget(f, "row", { parent: col.id, index: 0 });
  assertEquals(at, { parent: sec.id, index: 1 });
  const r2 = insert(f, row, { parent: col.id, index: 0 });
  assertEquals(r2.forest.sections[0].children![1].id, row.id);
  // A section dropped into a column lands after that column's section.
  const r3 = insert(f, newNode("section", ids), { parent: col.id, index: 0 });
  assertEquals(r3.forest.sections.length, 2);
  assertEquals(r3.forest.sections[0].id, sec.id);
  for (const r of [r1, r2, r3]) assertEquals(valid(r.forest), []);
});

Deno.test("editor tree: every catalogue tile can be dropped anywhere and the page stays valid", () => {
  const types = Object.values(NODES).filter((d) => d.type !== "column" && d.type !== "code").map((d) => d.type);
  for (const t of types) {
    for (const target of ["root", "section", "row", "column", "item"]) {
      const f = page();
      const sec = f.sections[0], row = sec.children![0], col = row.children![1], item = col.children![0];
      const parent = { root: ROOT, section: sec.id, row: row.id, column: col.id, item: item.id }[target]!;
      const r = insert(f, newNode(t, ids), { parent, index: 0 });
      const bad = valid(r.forest).filter((e) => !/alt_missing|bad_link|bad_id|bad_value|bad_date|too_long/.test(e));
      assertEquals(bad, [], `${t} into ${target}`);
      assert(!valid(r.forest).some((e) => /bad_nesting|bad_layout|empty_section/.test(e)), `${t} into ${target}`);
    }
  }
});

Deno.test("editor tree: move keeps the rules, removes emptied containers and never moves into itself", () => {
  const f = page();
  const sec = f.sections[0];
  const [c1, c2] = sec.children![0].children!;
  const heading = c1.children![0];
  // Move the heading to the second column, first place.
  const r = move(f, heading.id, { parent: c2.id, index: 0 });
  assertEquals(find(r.forest, heading.id)!.parent!.id, c2.id);
  assertEquals(find(r.forest, heading.id)!.index, 0);
  assertEquals(find(r.forest, c1.id)!.node.children!.length, 0);
  // A section cannot move into its own column.
  const self = move(f, sec.id, { parent: c1.id, index: 0 });
  assertEquals(self.forest, f);
  // Moving the only item of a one-section page to a new section at the top: the old section stays (it has rows).
  const g = insert({ sections: [] }, newNode("heading", ids), { parent: ROOT, index: 0 });
  const h = g.select!;
  const two = insert(g.forest, newNode("text", ids), { parent: ROOT, index: 1 });
  const m = move(two.forest, h, { parent: ROOT, index: 2 });
  assertEquals(m.forest.sections.length, 2);
  assertEquals(m.forest.sections[1].children![0].children![0].children![0].id, h);
  assertEquals(valid(m.forest), []);
  // Reorder sections: down and up.
  const three = insert(two.forest, newNode("section", ids), { parent: ROOT, index: 2 }).forest;
  const first = three.sections[0].id;
  const down = move(three, first, { parent: ROOT, index: 3 });
  assertEquals(down.forest.sections[2].id, first);
  const up = nudge(down.forest, first, -1);
  assertEquals(up.forest.sections[1].id, first);
});

Deno.test("editor tree: removing the last column removes the row, the last row removes the section; layouts follow", () => {
  const f = page();
  const sec = f.sections[0];
  const [c1, c2] = sec.children![0].children!;
  const one = remove(f, [c1.id]);
  assertEquals(one.sections[0].children![0].props!.layout, "1");
  assertEquals(valid(one), []);
  const none = remove(one, [c2.id]);
  assertEquals(none.sections.length, 0);
  // Layout change: 1-1 → 1-1-1 adds an empty column; → 1 moves items into the remaining column.
  const three = setLayout(f, sec.children![0].id, "1-1-1");
  assertEquals(three.sections[0].children![0].children!.length, 3);
  const single = setLayout(f, sec.children![0].id, "1");
  assertEquals(single.sections[0].children![0].children![0].children!.length, 3);
  assertEquals(valid(three), []);
  assertEquals(valid(single), []);
});

Deno.test("editor tree: duplicate and paste re-mint every id; columns duplicate inside their row up to four", () => {
  const f = page();
  const sec = f.sections[0];
  const d = duplicate(f, sec.id);
  assertEquals(d.forest.sections.length, 2);
  const a = collectIds(d.forest.sections[0]), b = collectIds(d.forest.sections[1]);
  assertEquals([...a].filter((x) => b.has(x)), []);
  assertEquals(valid(d.forest), []);
  const col = sec.children![0].children![0];
  const dc = duplicate(f, col.id);
  assertEquals(dc.forest.sections[0].children![0].children!.length, 3);
  assertEquals(dc.forest.sections[0].children![0].props!.layout, "1-1-1");
  assertEquals(valid(dc.forest), []);
  // Copy / paste between pages: the clipboard copy gets ids unused on the target page.
  const target = page();
  const pasted = reMint(sec, forestIds(target));
  const ins = insert(target, pasted, { parent: ROOT, index: 1 });
  assertEquals(valid(ins.forest), []);
  const all = flatten(ins.forest).map((x) => x.node.id);
  assertEquals(new Set(all).size, all.length);
  // Minted ids follow the schema.
  const u = used();
  for (let i = 0; i < 200; i++) assert(/^[a-z][a-z0-9]{7}$/.test(mintId(u)));
  assertEquals(u.size, 200);
});

Deno.test("editor tree: style per breakpoint cascades desktop → tablet → phone and resets", () => {
  let st = withStyle(undefined, "desktop", "pt", 6);
  st = withStyle(st, "desktop", "cols", 3);
  st = withStyle(st, "tablet", "pt", 4);
  st = withStyle(st, "phone", "hide", true);
  assertEquals(effective(st, "desktop"), { pt: 6, cols: 3 });
  assertEquals(effective(st, "tablet"), { pt: 4 });
  assertEquals(effective(st, "phone"), { pt: 4, hide: true });
  assertEquals(sourceOf(st, "phone", "pt"), "tablet");
  assertEquals(sourceOf(st, "tablet", "cols"), null);
  assertEquals(sourceOf(st, "desktop", "cols"), "desktop");
  // Clearing the only key of a breakpoint drops the breakpoint; an empty style disappears.
  assertEquals(withStyle(withStyle(undefined, "phone", "hide", true), "phone", "hide", undefined), undefined);
  const f = page();
  const h = f.sections[0].children![0].children![0].children![0];
  let g = setStyle(f, h.id, "phone", "fs", "sm");
  g = setStyle(g, h.id, "tablet", "fs", "lg");
  assertEquals(find(g, h.id)!.node.style, { phone: { fs: "sm" }, tablet: { fs: "lg" } });
  g = resetBreakpoint(g, h.id, "phone");
  assertEquals(find(g, h.id)!.node.style, { tablet: { fs: "lg" } });
  assertEquals(valid(g), []);
  // Unknown keys are ignored (never reach the validator).
  assertEquals(withStyle(undefined, "desktop", "position", "fixed"), undefined);
});

Deno.test("editor tree: props, defaults, kinds and the default insertion point", () => {
  const f = page();
  const h = f.sections[0].children![0].children![0].children![0];
  const g = setProps(f, h.id, { text: { ar: "أهلًا" }, level: "h1" });
  assertEquals(find(g, h.id)!.node.props, { text: { ar: "أهلًا" }, level: "h1" });
  const cleared = setProps(g, h.id, { level: undefined });
  assertEquals(find(cleared, h.id)!.node.props, { text: { ar: "أهلًا" } });
  assertEquals(kindOf("doctors"), "item");
  assertEquals(kindOf("row"), "row");
  assertEquals(defaultTarget(f, h.id), { parent: f.sections[0].children![0].children![0].id, index: 1 });
  assertEquals(defaultTarget(f, null), { parent: ROOT, index: 1 });
  assertNotEquals(g, f);
});

Deno.test("editor tree: the site header and footer are edited in place but never removed or moved", () => {
  const f: Forest = { ...page(), header: newNode("section", ids), footer: newNode("section", ids) };
  const hcol = f.header!.children![0].children![0];
  const r = insert(f, newNode("logo", ids), { parent: hcol.id, index: 0 });
  assertEquals(r.forest.header!.children![0].children![0].children!.length, 1);
  assertEquals(remove(f, [f.header!.id]).header, f.header);
  assertEquals(move(f, f.footer!.id, { parent: ROOT, index: 0 }).forest, f);
  // A section dropped into the header lands at the top of the page.
  const s = insert(f, newNode("section", ids), { parent: hcol.id, index: 0 });
  assertEquals(s.forest.sections.length, 2);
  assertEquals(s.forest.sections[0].children!.length, 1);
});

// ------------------------------------------------------------------------------------------------ rich text
function el(name: string, children: (MiniNode | string)[] = [], attrs: Record<string, string> = {}): MiniNode {
  const kids = children.map((c) => (typeof c === "string" ? { nodeType: 3, nodeName: "#text", textContent: c, childNodes: [] } : c));
  return { nodeType: 1, nodeName: name, textContent: null, childNodes: kids, getAttribute: (k) => attrs[k] ?? null };
}

Deno.test("editor rich text: edited DOM → markup (bold, italic, underline, links, colour, lists, paragraphs)", () => {
  const root = el("DIV", [
    el("P", ["أهلًا ", el("STRONG", ["بيك"]), " في ", el("A", ["{clinic}"], { href: "@book" })]),
    el("P", [el("EM", ["مائل"]), el("BR"), el("U", ["تحته"]), " ", el("SPAN", ["ملوّن"], { class: "tc-primary" })]),
    el("UL", [el("LI", ["أول"]), el("LI", ["تاني *نجمة*"])]),
    el("OL", [el("LI", ["one"]), el("LI", ["two"])]),
    el("DIV", ["سطر من كروم"]),
    el("P", [el("SPAN", ["عريض"], { style: "font-weight: 700" }), el("STRONG", [" "])]),
  ]);
  assertEquals(htmlToRich(root),
    "أهلًا **بيك** في [{clinic}](@book)\n\n*مائل*\n__تحته__ {primary:ملوّن}\n\n- أول\n- تاني \\*نجمة\\*\n\n1. one\n2. two\n\nسطر من كروم\n\n**عريض**");
});

Deno.test("editor rich text: markup → editable HTML → markup is stable", () => {
  const src = "مرحبًا **بالعالم** و*كمان* __خط__ [احجز](@book) و{accent:لون}\nسطر\n\n- بند\n- بند ٢";
  const html = richForEdit(src);
  assert(html.includes('href="@book"'));
  // Parse the HTML back with a tiny tokenizer (no DOM in Deno): good enough for the renderer's fixed tag set.
  const root = parse(html);
  assertEquals(htmlToRich(root), src);
});

/** A minimal HTML parser for the renderer's own output (fixed tags, quoted attributes, escaped text). */
function parse(html: string): MiniNode {
  const root = el("DIV");
  const stack: MiniNode[] = [root];
  const re = /<\/?([a-z0-9]+)([^>]*)>|([^<]+)/gi;
  const un = (s: string) => s.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, "&");
  for (const m of html.matchAll(re)) {
    const top = stack[stack.length - 1];
    const list = top.childNodes as MiniNode[];
    if (m[3]) list.push({ nodeType: 3, nodeName: "#text", textContent: un(m[3]), childNodes: [] });
    else if (m[0].startsWith("</")) stack.pop();
    else {
      const attrs: Record<string, string> = {};
      for (const a of m[2].matchAll(/([a-z-]+)="([^"]*)"/g)) attrs[a[1]] = un(a[2]);
      const n = el(m[1].toUpperCase(), [], attrs);
      list.push(n);
      if (m[1].toLowerCase() !== "br") stack.push(n);
    }
  }
  return root;
}

Deno.test("editor: every tile's new node passes the validator inside a column", () => {
  for (const d of Object.values(NODES)) {
    if (d.type === "column") continue;
    const f = insert({ sections: [] }, newNode(d.type, ids), { parent: ROOT, index: 0 }).forest;
    const errs = valid(f).filter((e) => !/alt_missing/.test(e));
    // Widgets that need a choice (a doctor, a code, a date) start without it: only those fields may complain.
    const ok = errs.every((e) => /props\.(doctor|code|until|vid|query)/.test(e));
    assert(ok, `${d.type}: ${errs.join(", ")}`);
  }
  void (null as unknown as Node);
});

Deno.test("editor tree: a section inserted with an anchor already on the page gets a free one", () => {
  const f = page();
  const a = { ...newNode("section", ids), props: { anchor: "hero", width: "boxed" } };
  const one = insert(f, a, { parent: ROOT, index: 0 }).forest;
  const b = { ...reMint(a, forestIds(one)) };
  const two = insert(one, b, { parent: ROOT, index: 0 }).forest;
  assertEquals(two.sections.map((s) => s.props?.anchor).filter(Boolean), ["hero-2", "hero"]);
  assertEquals(valid(two), []);
  const three = duplicate(two, two.sections[0].id).forest;
  assertEquals(three.sections.map((s) => s.props?.anchor).filter(Boolean), ["hero-2", "hero-3", "hero"]);
});
