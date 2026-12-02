// Rich text of builder v2 (spec 025): a small, safe markup kept as a plain string per language, so text maps,
// translation fallback, the AI and the length limits work exactly as for plain text. It is parsed by this module only
// and becomes a fixed set of tags; every character of the owner's text is escaped. No HTML is ever accepted.
//
//   blank line            new paragraph            single new line   line break
//   - item / • item       bullet list              1. item           numbered list
//   **bold**  *italic*  __underline__              [label](link)     link (links.ts rules: https, tel, mailto,
//   {accent:text}         theme colour (primary, accent, muted, …)                     /slug, #anchor, @book…)
//   \*  \_  \[  \]  \{  \}  \(  \)  \\              the character itself

import { escHtml } from "./escape.ts";

export const RICH_COLORS = ["primary", "accent", "muted", "text", "white"] as const;

export type LinkResolver = (link: string) => { href: string; ext: boolean } | null;

interface Ctx {
  link: LinkResolver;
  /** Links the resolver refused (validation mode). */
  bad: string[];
  depth: number;
}

const ESCAPABLE = /\\([*_[\]{}()\\`#\-.!])/g;

function findClose(s: string, from: number, tok: string): number {
  for (let i = from; i <= s.length - tok.length; i++) {
    if (s[i] === "\\") {
      i++;
      continue;
    }
    if (s.startsWith(tok, i)) return i;
  }
  return -1;
}

/** Inline markup → escaped HTML. */
function inline(s: string, c: Ctx): string {
  if (c.depth > 6) return escHtml(s.replace(ESCAPABLE, "$1"));
  c.depth++;
  let out = "";
  let i = 0;
  let plain = "";
  const flush = () => {
    out += escHtml(plain);
    plain = "";
  };
  while (i < s.length) {
    const ch = s[i];
    if (ch === "\\" && i + 1 < s.length && /[*_[\]{}()\\`#\-.!]/.test(s[i + 1])) {
      plain += s[i + 1];
      i += 2;
      continue;
    }
    if (s.startsWith("**", i)) {
      const end = findClose(s, i + 2, "**");
      if (end > i + 2) {
        flush();
        out += `<strong>${inline(s.slice(i + 2, end), c)}</strong>`;
        i = end + 2;
        continue;
      }
    }
    if (s.startsWith("__", i)) {
      const end = findClose(s, i + 2, "__");
      if (end > i + 2) {
        flush();
        out += `<u>${inline(s.slice(i + 2, end), c)}</u>`;
        i = end + 2;
        continue;
      }
    }
    if (ch === "*" && s[i + 1] !== "*") {
      const end = findClose(s, i + 1, "*");
      if (end > i + 1 && s[end + 1] !== "*") {
        flush();
        out += `<em>${inline(s.slice(i + 1, end), c)}</em>`;
        i = end + 1;
        continue;
      }
    }
    if (ch === "[") {
      const close = findClose(s, i + 1, "](");
      // The target ends at the ")" that balances "(" (links may hold parentheses).
      let end = -1;
      if (close > 0) {
        for (let k = close + 2, depth = 0; k < s.length; k++) {
          if (s[k] === "\\") { k++; continue; }
          if (s[k] === "(") depth++;
          else if (s[k] === ")") { if (depth === 0) { end = k; break; } depth--; }
        }
      }
      if (close > i + 1 && end > close + 2) {
        const label = s.slice(i + 1, close);
        const target = s.slice(close + 2, end).trim();
        const r = c.link(target);
        flush();
        if (r) {
          out += `<a href="${escHtml(r.href)}"${r.ext ? ' rel="noopener" target="_blank"' : ""}>${inline(label, c)}</a>`;
        } else {
          c.bad.push(target);
          out += inline(label, c);
        }
        i = end + 1;
        continue;
      }
    }
    if (ch === "{") {
      const m = /^\{(primary|accent|muted|text|white):/.exec(s.slice(i, i + 12));
      if (m) {
        const end = findClose(s, i + m[0].length, "}");
        if (end > i + m[0].length) {
          flush();
          out += `<span class="tc-${m[1]}">${inline(s.slice(i + m[0].length, end), c)}</span>`;
          i = end + 1;
          continue;
        }
      }
    }
    plain += ch;
    i++;
  }
  flush();
  c.depth--;
  return out;
}

const BULLET = /^\s*(?:[-•]\s+)(.*)$/;
const NUMBER = /^\s*(?:\d{1,3}[.)]|[٠-٩]{1,3}[.)])\s+(.*)$/;

/** Rich markup → HTML (paragraphs, lists, inline tags). Unsafe links become plain text. */
export function richHtml(src: string, link: LinkResolver): string {
  return richParse(src, link).html;
}

/** Parses and reports the links that were refused (the validator uses it: `bad_link`). */
export function richParse(src: string, link: LinkResolver): { html: string; bad: string[] } {
  const c: Ctx = { link, bad: [], depth: 0 };
  const blocks = String(src).replace(/\r\n?/g, "\n").split(/\n{2,}/);
  let html = "";
  for (const raw of blocks) {
    const lines = raw.split("\n").filter((l) => l.trim() !== "");
    if (!lines.length) continue;
    let i = 0;
    let para: string[] = [];
    const flushPara = () => {
      if (para.length) html += `<p>${para.map((l) => inline(l.trim(), c)).join("<br>")}</p>`;
      para = [];
    };
    while (i < lines.length) {
      const bl = BULLET.exec(lines[i]);
      const nm = NUMBER.exec(lines[i]);
      if (bl || nm) {
        flushPara();
        const re = bl ? BULLET : NUMBER;
        const items: string[] = [];
        while (i < lines.length && re.test(lines[i])) items.push(re.exec(lines[i++])![1]);
        const tag = bl ? "ul" : "ol";
        html += `<${tag}>${items.map((x) => `<li>${inline(x.trim(), c)}</li>`).join("")}</${tag}>`;
        continue;
      }
      para.push(lines[i]);
      i++;
    }
    flushPara();
  }
  return { html, bad: c.bad };
}

/** Plain text of rich markup (meta descriptions, the AI, search): markers removed. */
export function richPlain(src: string): string {
  return String(src)
    .replace(/\[([^\]]*)\]\([^)]*\)/g, "$1")
    .replace(/\{(?:primary|accent|muted|text|white):([^}]*)\}/g, "$1")
    .replace(/\*\*|__|\*/g, "")
    .replace(/^\s*(?:[-•]|\d{1,3}[.)])\s+/gm, "")
    .replace(ESCAPABLE, "$1");
}

/** Escapes a plain text so it reads the same as rich markup (the v1 → v2 upgrade of multiline texts). */
export function richEscape(plain: string): string {
  // `{clinic}`, `{phone}`, `{branch}` stay tokens: only a brace that would open a colour span is escaped.
  return String(plain)
    .replace(/([\\*_[\]()])/g, "\\$1")
    .replace(/\{(?=(?:primary|accent|muted|text|white):)/g, "\\{")
    .replace(/^(\s*)([-•])(\s)/gm, "$1\\$2$3")
    .replace(/^(\s*\d{1,3})([.)])(\s)/gm, "$1\\$2$3");
}
