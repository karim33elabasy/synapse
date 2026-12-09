// Free embeds (spec 030): any https page inside a sandboxed frame — a Google Form, a Calendly calendar, an Instagram
// post, a TikTok, a Facebook video, a Spotify player, a Google Sheet … The owner pastes whatever the other site gives
// (a share link, a page address or the whole `<iframe …>` snippet) and `embedUrl` turns it into the address to frame.
// The frame never gets the page's origin (sandbox without top navigation) and the page's CSP names only its host.
// Pure functions: no DOM, no Node or Worker APIs.

/** A public https host: labels of letters, digits and hyphens, at least one dot, no IP address, no port. */
export const EMBED_HOST = /^(?=.{4,100}$)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/;
export const EMBED_MAX = 600;
/** The sandbox of a free embed: scripts, its own origin, forms and pop-ups; never the top window. */
export const EMBED_SANDBOX = "allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox allow-presentation";

/** The frame key of a host in a page's `frames` list (render.ts → R2 metadata → the Worker's CSP header). */
export const hostKey = (host: string) => "h:" + host;
/** The host of a frame key written by `hostKey`, or null. */
export function keyHost(key: string): string | null {
  if (!key.startsWith("h:")) return null;
  const h = key.slice(2);
  return EMBED_HOST.test(h) && !/^[0-9.]+$/.test(h) ? h : null;
}

/** The parsed address when `v` is an https URL with a public host and no credentials; else null. */
export function embedParts(v: unknown): URL | null {
  if (typeof v !== "string" || v.length === 0 || v.length > EMBED_MAX || /[\s"'<>`\\]/.test(v)) return null;
  let u: URL;
  try {
    u = new URL(v);
  } catch {
    return null;
  }
  if (u.protocol !== "https:" || u.username || u.password || u.port) return null;
  if (!EMBED_HOST.test(u.hostname) || /^[0-9.]+$/.test(u.hostname)) return null;
  return u;
}

/** Is this a storable embed address? */
export const isEmbedUrl = (v: unknown) => embedParts(v) !== null;
/** The host of a stored embed address (for the CSP and the editor's label). */
export const embedHost = (v: unknown) => embedParts(v)?.hostname ?? null;

/**
 * What the owner pasted → the address to frame (null when it cannot be one). Known providers are rewritten to their
 * embeddable address; anything else https is kept as it is (the other site decides whether it allows framing).
 */
export function embedUrl(input: string): string | null {
  let s = input.trim();
  // The whole snippet: take the frame's src (or a blockquote's permalink for Instagram / TikTok).
  const src = /<iframe\b[^>]*\bsrc\s*=\s*["']([^"']+)["']/i.exec(s) ?? /\bdata-instgrm-permalink\s*=\s*["']([^"']+)["']/i.exec(s) ?? /\bcite\s*=\s*["'](https:\/\/www\.tiktok\.com\/[^"']+)["']/i.exec(s);
  if (src) s = src[1].replace(/&amp;/g, "&");
  if (/^\/\//.test(s)) s = "https:" + s;
  if (/^http:\/\//i.test(s)) s = "https://" + s.slice(7);
  if (!/^https:\/\//i.test(s) && /^[a-z0-9.-]+\.[a-z]{2,}(\/|$)/i.test(s)) s = "https://" + s;
  const u = embedParts(s);
  if (!u) return null;
  const host = u.hostname.replace(/^www\.|^m\./, "");
  const path = u.pathname;
  let m: RegExpExecArray | null;
  if (host === "youtube.com" || host === "youtu.be" || host === "youtube-nocookie.com") {
    m = /(?:^\/|\/embed\/|\/shorts\/|\/live\/)([A-Za-z0-9_-]{11})(?:[/?]|$)/.exec(host === "youtu.be" ? path : path.startsWith("/watch") ? "/" + (u.searchParams.get("v") ?? "") : path);
    const list = u.searchParams.get("list");
    if (m) return `https://www.youtube-nocookie.com/embed/${m[1]}?rel=0`;
    if (list && /^[A-Za-z0-9_-]{10,60}$/.test(list)) return `https://www.youtube-nocookie.com/embed/videoseries?list=${list}`;
  }
  if (host === "vimeo.com" && (m = /^\/(\d{6,12})/.exec(path))) return `https://player.vimeo.com/video/${m[1]}?dnt=1`;
  if (host === "instagram.com" && (m = /^\/(?:[A-Za-z0-9_.]+\/)?(p|reel|tv)\/([A-Za-z0-9_-]{5,40})/.exec(path))) return `https://www.instagram.com/${m[1]}/${m[2]}/embed`;
  if (host === "tiktok.com" && (m = /\/video\/(\d{8,25})/.exec(path))) return `https://www.tiktok.com/embed/v2/${m[1]}`;
  if ((host === "facebook.com" || host === "fb.watch") && !path.startsWith("/plugins/")) {
    const kind = /\/videos?\/|\/watch|\/reel\/|^fb\.watch$/.test(path + (host === "fb.watch" ? "fb.watch" : "")) || host === "fb.watch" ? "video" : /\/posts\/|\/photos?\/|permalink/.test(path) ? "post" : "page";
    const href = encodeURIComponent(u.href);
    return kind === "video" ? `https://www.facebook.com/plugins/video.php?href=${href}&show_text=false`
      : kind === "post" ? `https://www.facebook.com/plugins/post.php?href=${href}&show_text=true`
      : `https://www.facebook.com/plugins/page.php?href=${href}&tabs=timeline&small_header=true`;
  }
  if (host === "open.spotify.com" && !path.startsWith("/embed/") && (m = /^\/(?:intl-[a-z]{2}\/)?(track|album|playlist|episode|show|artist)\/([A-Za-z0-9]{10,40})/.exec(path))) return `https://open.spotify.com/embed/${m[1]}/${m[2]}`;
  if (host === "soundcloud.com") return `https://w.soundcloud.com/player/?url=${encodeURIComponent(u.origin + path)}&visual=true`;
  if (host === "loom.com" && (m = /^\/share\/([a-f0-9]{20,40})/.exec(path))) return `https://www.loom.com/embed/${m[1]}`;
  if (host === "docs.google.com") {
    if ((m = /^\/forms\/d\/(e\/)?([A-Za-z0-9_-]{20,120})/.exec(path))) return `https://docs.google.com/forms/d/${m[1] ?? ""}${m[2]}/viewform?embedded=true`;
    if ((m = /^\/(document|spreadsheets|presentation)\/d\/(e\/)?([A-Za-z0-9_-]{20,120})/.exec(path)) && !/\/(pub|pubhtml|embed|preview)$/.test(path)) return `https://docs.google.com/${m[1]}/d/${m[2] ?? ""}${m[3]}/preview`;
  }
  if (host === "drive.google.com" && (m = /^\/file\/d\/([A-Za-z0-9_-]{20,120})/.exec(path))) return `https://drive.google.com/file/d/${m[1]}/preview`;
  if (host === "canva.com" && /^\/design\//.test(path) && !u.searchParams.has("embed")) return `${u.origin}${path.replace(/\/(edit|view|watch)$/, "/view")}?embed`;
  if (host === "typeform.com" || host.endsWith(".typeform.com") || host === "calendly.com" || host === "tally.so" || host === "google.com") return u.href;
  return u.href;
}
