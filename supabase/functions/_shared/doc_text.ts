// Text out of uploaded documents and public web pages, for the knowledge of Bo (and the clinics' knowledge base, which
// shares fileKind / pdfPages / docxText). PDF text is read by the model (Gemini inlineData) through a callback so tests
// need no network; DOCX is unzipped with fflate; TXT / MD / CSV are decoded; a web page is fetched (public https only)
// and reduced to its visible text.

export const MAX_FILE = 5 * 1024 * 1024;
export const MAX_DOCX_XML = 8 * 1024 * 1024;
export const MAX_PDF_PAGES = 60;
/** Characters kept per file (site_chat_files.content allows 300 000). */
export const MAX_TEXT = 200_000;
export const MAX_PAGE_BYTES = 2 * 1024 * 1024;
export const FILE_EXTS = ["pdf", "docx", "txt", "md", "csv"] as const;

/** What the bytes are: "pdf", "docx" (a zip), "text" (UTF-8 without NUL) or "unknown". */
export function fileKind(b: Uint8Array): string {
  if (b.length >= 5 && b[0] === 0x25 && b[1] === 0x50 && b[2] === 0x44 && b[3] === 0x46 && b[4] === 0x2d) return "pdf";
  if (b.length >= 4 && b[0] === 0x50 && b[1] === 0x4b && b[2] === 0x03 && b[3] === 0x04) return "docx";
  if (b.includes(0)) return "unknown";
  try {
    new TextDecoder("utf-8", { fatal: true }).decode(b);
    return "text";
  } catch {
    return "unknown";
  }
}

/** Rough page count of a PDF (the /Type /Page objects). */
export function pdfPages(b: Uint8Array): number {
  const s = new TextDecoder("latin1").decode(b);
  return (s.match(/\/Type\s*\/Page(?![s\w])/g) ?? []).length;
}

export async function docxText(bytes: Uint8Array): Promise<string> {
  const { unzipSync, strFromU8 } = await import("npm:fflate@0.8.2");
  // Inflate limit: a zip bomb is refused before it is expanded.
  const files = unzipSync(bytes, { filter: (f: { name: string; originalSize: number }) =>
    f.name === "word/document.xml" && f.originalSize <= MAX_DOCX_XML });
  const xml = files["word/document.xml"];
  if (!xml) throw new Error("docx_unreadable");
  return decodeEntities(strFromU8(xml).replace(/<\/w:p>/g, "\n").replace(/<w:tab\/>/g, " ").replace(/<[^>]+>/g, ""));
}

export function decodeEntities(s: string): string {
  return s.replace(/&nbsp;/g, " ").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'")
    .replace(/&#(\d{1,6});/g, (_, n) => String.fromCodePoint(Math.min(0x10ffff, Number(n)) || 32)).replace(/&amp;/g, "&");
}

/** Visible text of an HTML page: scripts, styles and markup removed, line breaks kept at block ends. */
export function htmlToText(html: string): string {
  const t = html.replace(/<(script|style|noscript|svg|template|title|head)[\s\S]*?<\/\1>/gi, " ").replace(/<!--[\s\S]*?-->/g, " ")
    .replace(/<\/(p|div|li|h[1-6]|tr|section|article|br)\s*>|<br\s*\/?>/gi, "\n").replace(/<[^>]+>/g, " ");
  return decodeEntities(t).split("\n").map((l) => l.replace(/\s+/g, " ").trim()).filter(Boolean).join("\n");
}

export const cleanText = (t: string) => t.replace(/\u0000/g, "").replace(/[ \t]+\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim().slice(0, MAX_TEXT);

export type Extracted = { text: string; mime: string };

/** The text of an uploaded file. The type is judged by the bytes, not by the name. `pdfText` reads a PDF (base64) with the model. */
export async function extractFile(
  name: string,
  bytes: Uint8Array,
  pdfText: (base64: string) => Promise<string>,
): Promise<Extracted> {
  const ext = (/\.([a-z0-9]{2,4})$/i.exec(name)?.[1] ?? "").toLowerCase();
  if (!(FILE_EXTS as readonly string[]).includes(ext)) throw new Error("invalid_input");
  if (bytes.length === 0 || bytes.length > MAX_FILE) throw new Error("too_large");
  const kind = fileKind(bytes);
  if (!(kind === ext || (kind === "text" && ["txt", "md", "csv"].includes(ext)))) throw new Error("invalid_input");
  if (ext === "pdf") {
    if (pdfPages(bytes) > MAX_PDF_PAGES) throw new Error("too_large");
    let bin = "";
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return { text: cleanText(await pdfText(btoa(bin))), mime: "application/pdf" };
  }
  if (ext === "docx") {
    return { text: cleanText(await docxText(bytes)), mime: "application/vnd.openxmlformats-officedocument.wordprocessingml.document" };
  }
  return { text: cleanText(new TextDecoder().decode(bytes)), mime: ext === "csv" ? "text/csv" : ext === "md" ? "text/markdown" : "text/plain" };
}

// ---- public pages ---------------------------------------------------------------------------------------------------

/** A public https address: no credentials, no port other than 443, no IP literals, no local or internal names. */
export function publicUrl(raw: string): URL | null {
  let u: URL;
  try {
    u = new URL(raw.trim());
  } catch {
    return null;
  }
  if (u.protocol !== "https:" || u.username || u.password || (u.port && u.port !== "443")) return null;
  const h = u.hostname.toLowerCase();
  if (!/^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$/.test(h)) return null; // has a dot, letters/digits only
  if (/^\d+(\.\d+){3}$/.test(h) || /\.(local|internal|localhost|lan|home|corp|test|invalid|example)$/.test(h)) return null;
  if (h === "metadata.google.internal" || h.endsWith(".supabase.co") || h.endsWith(".supabase.com")) return null;
  return u;
}

/** Fetches a public page (redirects followed by hand, each hop re-checked), at most 2 MB, HTML or plain text only. */
export async function fetchPage(raw: string, fetcher: typeof fetch = fetch): Promise<{ text: string; title: string; url: string }> {
  const first = publicUrl(raw);
  if (!first) throw new Error("invalid_url");
  let u: URL = first;
  for (let hop = 0; hop < 4; hop++) {
    const res: Response = await fetcher(u.toString(), {
      redirect: "manual", signal: AbortSignal.timeout(15_000),
      headers: { "user-agent": "BondXKnowledgeBot/1.0", accept: "text/html,text/plain;q=0.9" },
    });
    if (res.status >= 300 && res.status < 400) {
      const loc: string | null = res.headers.get("location");
      const next: URL | null = loc ? publicUrl(new URL(loc, u).toString()) : null;
      if (!next) throw new Error("invalid_url");
      u = next;
      continue;
    }
    if (!res.ok) throw new Error("fetch_failed");
    const type = (res.headers.get("content-type") ?? "").toLowerCase();
    if (!/^text\/(html|plain)|application\/xhtml/.test(type)) throw new Error("unsupported_type");
    const reader = res.body?.getReader();
    if (!reader) throw new Error("fetch_failed");
    const chunks: Uint8Array[] = [];
    let n = 0;
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      n += value.length;
      if (n > MAX_PAGE_BYTES) {
        await reader.cancel();
        throw new Error("too_large");
      }
      chunks.push(value);
    }
    const all = new Uint8Array(n);
    let o = 0;
    for (const c of chunks) {
      all.set(c, o);
      o += c.length;
    }
    const body = new TextDecoder("utf-8").decode(all);
    const title = decodeEntities(/<title[^>]*>([\s\S]*?)<\/title>/i.exec(body)?.[1] ?? "").replace(/\s+/g, " ").trim().slice(0, 120);
    const text = cleanText(type.startsWith("text/plain") ? body : htmlToText(body));
    return { text, title: title || u.hostname, url: u.toString() };
  }
  throw new Error("fetch_failed");
}
