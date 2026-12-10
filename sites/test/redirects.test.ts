// Infra round: site redirects (src/redirects.ts) — validation, the published `_redirects.json`, matching, slug moves.
import assert from "node:assert/strict";
import { addSlugMove, matchRedirect, redirectErrors, redirectTable, redirectWarnings, render, THEME_TEMPLATES, validateSite } from "../src/index.ts";
import type { SiteData } from "../src/types.ts";
import { DATA_GAPS } from "./fixtures/gaps.ts";

const codes = (v: unknown) => redirectErrors(v).map((e) => `${e.i}:${e.code}`);

Deno.test("redirects: shape, reserved and home paths, codes, https targets", () => {
  assert.deepEqual(codes([{ from: "/old", to: "/new/", code: 301 }, { from: "/x", to: "https://example.com/a?b=1", code: 302 }]), []);
  assert.deepEqual(codes([{ from: "old", to: "/n", code: 301 }]), ["0:bad_from"]);
  assert.deepEqual(codes([{ from: "/", to: "/n", code: 301 }]), ["0:home_from"]);
  for (const f of ["/_api/booking/book", "/_editor/", "/_files/o/x", "/_admin/pages", "/media/a.webp", "/assets/site.css", "/q/abc123", "/robots.txt", "/sitemap.xml", "/_API"]) {
    assert.deepEqual(codes([{ from: f, to: "/n", code: 301 }]), ["0:reserved_from"], f);
  }
  assert.deepEqual(codes([{ from: "/a", to: "javascript:alert(1)", code: 301 }]), ["0:bad_to"]);
  assert.deepEqual(codes([{ from: "/a", to: "http://example.com/", code: 301 }]), ["0:bad_to"]);
  assert.deepEqual(codes([{ from: "/a", to: "https://u:p@example.com/", code: 301 }]), ["0:bad_to"]);
  assert.deepEqual(codes([{ from: "/a", to: "//evil.com/x", code: 301 }]), ["0:bad_to"]);
  assert.deepEqual(codes([{ from: "/a", to: "/b", code: 307 }]), ["0:bad_code"]);
  assert.deepEqual(codes([{ from: "/a?x=1", to: "/b", code: 301 }]), ["0:bad_from"]);
  assert.deepEqual(codes([{ from: "/a/../b", to: "/b", code: 301 }]), ["0:bad_from"]);
  assert.deepEqual(codes([{ from: "/a", to: "/b", code: 301, extra: 1 }]), ["0:not_object"]);
  assert.deepEqual(codes("x"), ["-1:not_list"]);
  const many = Array.from({ length: 101 }, (_, i) => ({ from: `/p${i}`, to: "/", code: 301 }));
  assert.ok(codes(many).includes("-1:too_many"));
  assert.deepEqual(codes(many.slice(0, 100)), []);
});

Deno.test("redirects: duplicates (normalised) and loops are refused", () => {
  assert.deepEqual(codes([{ from: "/A/", to: "/b", code: 301 }, { from: "/a", to: "/c", code: 301 }]), ["1:duplicate"]);
  assert.deepEqual(codes([{ from: "/a", to: "/a/", code: 301 }]), ["0:same"]);
  assert.deepEqual(codes([{ from: "/a", to: "/b", code: 301 }, { from: "/b", to: "/c", code: 301 }, { from: "/c", to: "/a", code: 301 }]),
    ["0:loop", "1:loop", "2:loop"]);
  // A chain without a loop is fine; an absolute URL to the site itself counts as a path.
  assert.deepEqual(codes([{ from: "/a", to: "/b", code: 301 }, { from: "/b", to: "/c", code: 301 }]), []);
  assert.deepEqual(redirectErrors([{ from: "/a", to: "https://hala.bondxtech.com/b", code: 301 }, { from: "/b", to: "/a", code: 301 }], ["hala.bondxtech.com"])
    .map((e) => e.code), ["loop", "loop"]);
});

Deno.test("redirects: only the home page carries them; the validator reports each bad rule", () => {
  const t = THEME_TEMPLATES[0];
  const pages = structuredClone(t.pages) as { slug: string; draft: { page?: Record<string, unknown> } }[];
  pages[0].draft.page = { ...(pages[0].draft.page ?? {}), redirects: [{ from: "/old", to: "/", code: 301 }, { from: "/_api/x", to: "/", code: 301 }] };
  const site = { subdomain: "hala", default_lang: "ar", extra_langs: [] };
  const errs = validateSite(site as never, pages as never).errors;
  assert.deepEqual(errs.map((e) => e.path + " " + e.code), ["pages[0].draft.page.redirects[1] reserved_from"]);
  const other = structuredClone(t.pages) as typeof pages;
  other[0].draft.page = { ...(other[0].draft.page ?? {}) };
  const sub = other.find((p) => p.slug !== "")!;
  sub.draft.page = { redirects: [{ from: "/old", to: "/", code: 301 }] };
  assert.ok(validateSite(site as never, other as never).errors.some((e) => /redirects/.test(e.path) && e.code === "not_allowed"));
});

Deno.test("redirects: a publish writes _redirects.json (valid rules only); a preview and a site without rules do not", () => {
  const t = THEME_TEMPLATES[0];
  const site = { subdomain: "hala", default_lang: "ar", extra_langs: [], theme: t.theme };
  const pages = structuredClone(t.pages) as { slug: string; draft: { page?: Record<string, unknown> } }[];
  assert.equal(render(site as never, structuredClone(pages) as never, DATA_GAPS as unknown as SiteData).some((f) => f.path === "_redirects.json"), false);
  pages[0].draft.page = { ...(pages[0].draft.page ?? {}), redirects: [{ from: "/offer-may", to: "/offers/", code: 301 }, { from: "/fb", to: "https://facebook.com/hala", code: 302 }] };
  const files = render(site as never, structuredClone(pages) as never, DATA_GAPS as unknown as SiteData);
  const f = files.find((x) => x.path === "_redirects.json")!;
  assert.deepEqual(JSON.parse(f.body), [{ from: "/offer-may", to: "/offers/", code: 301 }, { from: "/fb", to: "https://facebook.com/hala", code: 302 }]);
  assert.equal(render(site as never, structuredClone(pages) as never, DATA_GAPS as unknown as SiteData, { preview: true }).some((x) => x.path === "_redirects.json"), false);
});

Deno.test("redirects: matching (case, trailing slash, percent-encoding), query kept, system paths never matched", () => {
  const t = redirectTable([{ from: "/Offer-May", to: "/offers/", code: 301 }, { from: "/عن-العيادة", to: "/about/", code: 302 },
    { from: "/x", to: "https://example.com/y?z=1", code: 301 }, { from: "/_api/x", to: "/", code: 301 }]);
  assert.deepEqual(matchRedirect(t, "/offer-may/"), { location: "/offers/", code: 301 });
  assert.deepEqual(matchRedirect(t, "/offer-may", "?utm_source=fb"), { location: "/offers/?utm_source=fb", code: 301 });
  assert.deepEqual(matchRedirect(t, "/%D8%B9%D9%86-%D8%A7%D9%84%D8%B9%D9%8A%D8%A7%D8%AF%D8%A9/"), { location: "/about/", code: 302 });
  assert.deepEqual(matchRedirect(t, "/x", "?a=1"), { location: "https://example.com/y?z=1", code: 301 });
  assert.equal(matchRedirect(t, "/_api/x"), null);
  assert.equal(matchRedirect(t, "/other/"), null);
});

Deno.test("redirects: pre-publish warnings — a rule on a page's own address, a rule to a page that does not exist", () => {
  const w = redirectWarnings([{ from: "/about/", to: "/team/", code: 301 }, { from: "/old", to: "/gone/", code: 301 },
    { from: "/x", to: "/blog/2020/a", code: 302 }, { from: "/y", to: "/old", code: 301 }, { from: "/z", to: "/en/about/", code: 301 }], ["", "about", "team"], ["en"]);
  assert.deepEqual(w.map((x) => `${x.i}:${x.kind}`), ["0:hides_page", "1:to_missing"]);
});

Deno.test("redirects: a slug move adds old → new, re-points older rules, drops a rule on the new address", () => {
  const r = addSlugMove([{ from: "/older", to: "/offer/", code: 301 }, { from: "/offer-2", to: "/x", code: 302 }], "offer", "offer-2");
  assert.deepEqual(r, [{ from: "/older", to: "/offer-2/", code: 301 }, { from: "/offer/", to: "/offer-2/", code: 301 }]);
  assert.deepEqual(redirectErrors(r), []);
  // Moving back does not leave a loop.
  const back = addSlugMove(r, "offer-2", "offer");
  assert.deepEqual(redirectErrors(back), []);
  assert.deepEqual(back.map((x) => x.from + ">" + x.to), ["/older>/offer/", "/offer-2/>/offer/"]);
});
