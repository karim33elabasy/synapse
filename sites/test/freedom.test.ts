// Spec 030 (builder freedom): free embeds, tables, a picture without a description, the automatic page menu, the
// site-wide settings (tab icon, Google Analytics, Search Console). Run: `npm test`.

import assert from "node:assert/strict";
import { embedUrl, isEmbedUrl, keyHost, newNode, pageCsp, CSP, render, validateSite } from "../src/index.ts";
import type { Node, OutputFile, Page, PageDraftV2 } from "../src/index.ts";
import { DATA } from "./fixtures/elmagd.ts";

const SITE = { subdomain: "elmagd", default_lang: "ar", extra_langs: ["en"], settings: { show_prices: true } };
let seq = 0;
const id = () => "f" + (seq++).toString(36);
function one(...items: Node[]): Node {
  const s = newNode("section", id);
  s.children![0].children![0].children = items;
  return s;
}
const item = (type: string, props: Record<string, unknown> = {}): Node => ({ id: id(), type, props });
const home = (sections: Node[], extra: Partial<PageDraftV2> = {}): Page => ({ slug: "", kind: "home", title: { ar: "الرئيسية" }, draft: { schema: 2, sections, ...extra } }) as Page;
const privacy = { slug: "privacy", kind: "page", title: { ar: "الخصوصية" }, draft: { schema: 2, sections: [one(item("heading", { text: { ar: "الخصوصية" }, level: "h1" }))] } } as Page;
const body = (files: OutputFile[], path: string) => files.find((f) => f.path === path)!;

Deno.test("embed: share links and <iframe> snippets become the address to frame; anything unsafe is refused", () => {
  assert.equal(embedUrl("https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3"), "https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?rel=0");
  assert.equal(embedUrl("youtu.be/dQw4w9WgXcQ"), "https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?rel=0");
  assert.equal(embedUrl("https://www.instagram.com/reel/Cabc_123-xy/?igsh=1"), "https://www.instagram.com/reel/Cabc_123-xy/embed");
  assert.equal(embedUrl("https://www.tiktok.com/@clinic/video/7301234567890123456"), "https://www.tiktok.com/embed/v2/7301234567890123456");
  assert.equal(embedUrl("https://open.spotify.com/episode/4rOoJ6Egrf8K2IrywzwOMk"), "https://open.spotify.com/embed/episode/4rOoJ6Egrf8K2IrywzwOMk");
  assert.equal(embedUrl("https://docs.google.com/forms/d/e/1FAIpQLSc0123456789abcdefghij_klmnop/viewform?usp=sf_link"),
    "https://docs.google.com/forms/d/e/1FAIpQLSc0123456789abcdefghij_klmnop/viewform?embedded=true");
  assert.equal(embedUrl('<iframe src="https://calendly.com/dr-magd/visit?hide_gdpr_banner=1&amp;a=1" width="100%"></iframe>'), "https://calendly.com/dr-magd/visit?hide_gdpr_banner=1&a=1");
  assert.ok(embedUrl("https://www.facebook.com/clinic/videos/1234567890")!.startsWith("https://www.facebook.com/plugins/video.php?href="));
  for (const bad of ["javascript:alert(1)", "http://", "https://127.0.0.1/x", "https://user:pw@example.com/", "https://localhost/", "data:text/html,x", "<script>x</script>", "https://ex ample.com"]) {
    assert.equal(embedUrl(bad), null, bad);
    assert.ok(!isEmbedUrl(bad), bad);
  }
  assert.equal(keyHost("h:calendly.com"), "calendly.com");
  assert.equal(keyHost("h:evil.com https://x"), null);
  assert.equal(keyHost("h:10.0.0.1"), null);
});

Deno.test("embed: saved, rendered in a sandboxed frame, and only its host joins the page's CSP", () => {
  const url = "https://calendly.com/dr-magd/visit";
  const pages = [home([one(item("heading", { text: { ar: "احجز" }, level: "h1" }), item("embed", { url, title: { ar: "مواعيد" }, size: "lg" }))]), privacy];
  assert.deepEqual(validateSite(SITE, pages).errors, []);
  assert.ok(!validateSite(SITE, [home([one(item("embed", { url: "http://calendly.com/x" }))]), privacy]).ok);
  const files = render(SITE, pages, DATA);
  const f = body(files, "index.html");
  assert.match(f.body, /<iframe src="https:\/\/calendly\.com\/dr-magd\/visit" title="مواعيد" sandbox="allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox allow-presentation"/);
  assert.ok(!/allow-top-navigation/.test(f.body));
  assert.deepEqual(f.frames, ["h:calendly.com"]);
  assert.match(f.body, /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/calendly\.com;/);
  assert.match(pageCsp(CSP, f.frames!, false, null), /frame-src https:\/\/challenges\.cloudflare\.com https:\/\/calendly\.com;/);
  // The editor's canvas never loads the other site.
  assert.ok(!body(render(SITE, pages, DATA, { editor: true } as never), "index.html").body.includes("<iframe src=\"https://calendly.com"));
});

Deno.test("table: header row, body rows, escaped cells; an empty table renders nothing", () => {
  const rows = [{ c1: { ar: "الخدمة" }, c2: { ar: "السعر" } }, { c1: { ar: "تنظيف <b>" }, c2: { ar: "600" } }, { c3: { ar: "خارج الأعمدة" } }];
  const pages = [home([one(item("heading", { text: { ar: "الأسعار" }, level: "h1" }), item("table", { cols: 2, header: true, striped: true, rows }))]), privacy];
  assert.deepEqual(validateSite(SITE, pages).errors, []);
  const html = body(render(SITE, pages, DATA), "index.html").body;
  assert.match(html, /<thead><tr><th scope="col">الخدمة<\/th><th scope="col">السعر<\/th><\/tr><\/thead>/);
  assert.match(html, /<td>تنظيف &lt;b&gt;<\/td><td>600<\/td>/);
  assert.ok(!html.includes("خارج الأعمدة"));
  const empty = [home([one(item("heading", { text: { ar: "س" }, level: "h1" }), item("table", { cols: 3, rows: [] }))]), privacy];
  assert.ok(!body(render(SITE, empty, DATA), "index.html").body.includes("<table"));
});

Deno.test("a picture without a description saves and renders with an empty alt", () => {
  const pages = [home([one(item("heading", { text: { ar: "س" }, level: "h1" }), item("image", { src: "/media/0123456789abcdef0123456789abcdef.webp" }))]), privacy];
  assert.deepEqual(validateSite(SITE, pages).errors, []);
  assert.match(body(render(SITE, pages, DATA), "index.html").body, /<img[^>]* alt=""/);
});

Deno.test("menu: content pages are listed automatically; a page can opt out; privacy and landings stay out", () => {
  const h1 = (t: string) => one(item("heading", { text: { ar: t }, level: "h1" }));
  const page = (slug: string, title: string, kind = "page", extra: Partial<PageDraftV2> = {}) => ({ slug, kind, title: { ar: title }, draft: { schema: 2, sections: [h1(title)], ...extra } }) as Page;
  const hdr = one(item("header", { logo: true, menu: "auto" }));
  const pages = [home([h1("الرئيسية")], { header: hdr }), page("about", "عن العيادة"), page("blog", "مقالات"), page("hidden", "مخفية", "page", { page: { nav: false } }),
    page("offer", "عرض", "landing"), privacy];
  assert.deepEqual(validateSite(SITE, pages).errors, []);
  const files = render(SITE, pages, DATA);
  const nav = (path: string) => /<nav class="nav"[^>]*>(.*?)<\/nav>/s.exec(body(files, path).body)?.[1] ?? "";
  for (const p of ["index.html", "about/index.html"]) {
    assert.match(nav(p), /عن العيادة/, p);
    assert.match(nav(p), /مقالات/, p);
    assert.ok(!/مخفية|عرض|الخصوصية/.test(nav(p)), p);
  }
});

Deno.test("site-wide settings on the home page: tab icon, Search Console tag, Google Analytics file and CSP", () => {
  const icon = "/media/abcdef0123456789abcdef0123456789.png";
  const pages = [home([one(item("heading", { text: { ar: "س" }, level: "h1" }))], { page: { favicon: icon, ga4: "G-AB12CD34EF", gsc: "abcdefghijklmnopqrstuvwxyz_0123456789-ABCDE" } }), privacy];
  assert.deepEqual(validateSite(SITE, pages).errors, []);
  assert.ok(!validateSite(SITE, [home([], { page: { ga4: "UA-1" } }), privacy]).ok);
  const files = render(SITE, pages, DATA);
  const h = body(files, "index.html");
  assert.match(h.body, new RegExp(`<link rel="icon" href="${icon}">`));
  assert.match(h.body, /<meta name="google-site-verification" content="abcdefghijklmnopqrstuvwxyz_0123456789-ABCDE">/);
  assert.match(h.body, /<script src="assets\/an\.js" defer><\/script>/);
  assert.ok(h.body.includes("https://www.googletagmanager.com https://challenges.cloudflare.com;"));
  assert.ok(h.frames!.includes("ga"));
  assert.ok(body(files, "privacy/index.html").body.includes("assets/an.js") && !body(files, "privacy/index.html").body.includes("google-site-verification"));
  assert.match(body(files, "assets/an.js").body, /"G-AB12CD34EF"/);
  // Never on a preview.
  const pv = render(SITE, pages, DATA, { preview: true } as never);
  assert.ok(!pv.some((f) => f.path === "assets/an.js") && !body(pv, "index.html").body.includes("an.js"));
});
