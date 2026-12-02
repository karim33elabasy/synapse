// Inline rich text editing (spec 025 T105): the renderer's rich markup (sites/src/rich.ts) ⇄ the editable DOM of the
// canvas. Entering edit mode shows the markup as HTML with every link kept as written (`@book`, `/offers`, `#faq`);
// leaving it turns the edited DOM back into markup: bold, italic, underline, links, lists, line breaks, paragraphs and
// theme colour spans. Anything else the browser inserted (spans with inline styles, fonts, pasted markup) is reduced
// to its text. Pure: works on a minimal node interface so it is unit-tested without a browser.

import { richEscape, richHtml, RICH_COLORS } from "../../src/index.ts";

export interface MiniNode {
  nodeType: number; // 1 element, 3 text
  nodeName: string;
  textContent: string | null;
  childNodes: ArrayLike<MiniNode>;
  getAttribute?(name: string): string | null;
}

/** Markup → HTML for editing (links keep their raw target in `href`). */
export const richForEdit = (src: string) => richHtml(src, (l) => ({ href: l, ext: false }));

const BLOCKS = new Set(["P", "DIV", "UL", "OL", "LI", "H1", "H2", "H3", "H4", "H5", "H6", "BLOCKQUOTE", "SECTION"]);
const kids = (n: MiniNode) => Array.from(n.childNodes);

function colorOf(n: MiniNode): string | null {
  const cls = n.getAttribute?.("class") ?? "";
  const m = /(?:^|\s)tc-([a-z]+)(?:\s|$)/.exec(cls);
  return m && (RICH_COLORS as readonly string[]).includes(m[1]) ? m[1] : null;
}

function wrap(mark: string, inner: string, close = mark): string {
  // Markers around whitespace-only or empty text would read as literal characters: keep the text.
  if (!inner.trim()) return inner;
  // Keep surrounding spaces outside the markers ("** bold**" is not bold).
  const lead = /^\s*/.exec(inner)![0], tail = /\s*$/.exec(inner)![0];
  return lead + mark + inner.trim() + close + tail;
}

/** Inline content of a node (no block structure): text escaped, inline tags as markers. */
function inline(n: MiniNode): string {
  let out = "";
  for (const c of kids(n)) {
    if (c.nodeType === 3) {
      out += richEscape((c.textContent ?? "").replace(/ /g, " ").replace(/\n/g, " "));
      continue;
    }
    if (c.nodeType !== 1) continue;
    const tag = c.nodeName.toUpperCase();
    if (tag === "BR") {
      out += "\n";
      continue;
    }
    const inner = inline(c);
    const style = (c.getAttribute?.("style") ?? "").toLowerCase();
    if (tag === "STRONG" || tag === "B" || /font-weight:\s*(bold|[6-9]00)/.test(style)) out += wrap("**", inner);
    else if (tag === "EM" || tag === "I" || /font-style:\s*italic/.test(style)) out += wrap("*", inner);
    else if (tag === "U" || /text-decoration[^;]*underline/.test(style)) out += wrap("__", inner);
    else if (tag === "A") {
      const href = (c.getAttribute?.("href") ?? "").trim();
      out += href && inner.trim() ? `[${inner.trim()}](${href})` : inner;
    } else if (tag === "SPAN" && colorOf(c)) out += wrap(`{${colorOf(c)}:`, inner, "}");
    else if (BLOCKS.has(tag)) out += (out && !out.endsWith("\n") ? "\n" : "") + inner;
    else out += inner;
  }
  return out;
}

/** The edited DOM → rich markup. */
export function htmlToRich(root: MiniNode): string {
  const blocks: string[] = [];
  let para = "";
  const flush = () => {
    const t = para.replace(/[ \t]+\n/g, "\n").replace(/\n{2,}/g, "\n").trim();
    if (t) blocks.push(t);
    para = "";
  };
  for (const c of kids(root)) {
    if (c.nodeType === 3) {
      para += richEscape((c.textContent ?? "").replace(/ /g, " "));
      continue;
    }
    if (c.nodeType !== 1) continue;
    const tag = c.nodeName.toUpperCase();
    if (tag === "UL" || tag === "OL") {
      flush();
      const items = kids(c).filter((x) => x.nodeType === 1 && x.nodeName.toUpperCase() === "LI")
        .map((li) => inline(li).replace(/\n+/g, " ").trim()).filter(Boolean);
      if (items.length) blocks.push(items.map((x, i) => (tag === "UL" ? "- " : `${i + 1}. `) + x).join("\n"));
      continue;
    }
    if (tag === "BR") {
      para += "\n";
      continue;
    }
    if (BLOCKS.has(tag)) {
      // A paragraph (or the div Chrome makes for a new line): its own block; nested lists inside are flattened.
      flush();
      const hasList = kids(c).some((x) => x.nodeType === 1 && /^(UL|OL)$/i.test(x.nodeName));
      if (hasList) {
        const sub = htmlToRich(c);
        if (sub) blocks.push(sub);
      } else {
        para = inline(c);
        flush();
      }
      continue;
    }
    para += inline({ nodeType: 1, nodeName: "SPAN", textContent: null, childNodes: [c] });
  }
  flush();
  return blocks.join("\n\n");
}

/** Plain text of an edited heading / label (no markup: these fields are plain). */
export function plainOf(text: string | null): string {
  return (text ?? "").replace(/ /g, " ").replace(/\s*\n\s*/g, " ").replace(/\s{2,}/g, " ").trim();
}
