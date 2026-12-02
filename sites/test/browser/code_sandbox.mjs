// Custom code sandbox, in a real browser (spec 025): a page rendered by the renderer frames a custom code element
// from a second origin served with the Worker's code headers. The code tries to reach the parent page, cookies and
// storage, then grows; the page must stay out of reach and the frame must take the code's height (clamped).
// Run: PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers node test/browser/code_sandbox.mjs  (Node 22; Playwright from
// /opt/node-tools or `npm i playwright` in a scratch folder).
import http from "node:http";
import assert from "node:assert/strict";
import { chromium } from "/opt/node-tools/node_modules/playwright/index.mjs";
import { codeFile, codeHeaders, render, UI_JS } from "../../src/index.ts";

const code = `
var r = {};
try { r.parentDoc = String(!!parent.document.body); } catch (e) { r.parentDoc = "blocked"; }
try { r.cookie = document.cookie; } catch (e) { r.cookie = "blocked"; }
try { localStorage.setItem("x", "1"); r.storage = "ok"; } catch (e) { r.storage = "blocked"; }
try { top.location.href = "https://evil.example/"; r.topNav = "ok"; } catch (e) { r.topNav = "blocked"; }
r.origin = String(self.origin);
parent.postMessage({ probe: r }, "*");
parent.postMessage({ syn: "h", h: 99999 }, "*");
document.body.style.height = "900px";`;

const pages = [{ slug: "", kind: "home", title: { ar: "x" }, draft: { schema: 2, sections: [{ id: "s1", type: "section", children: [{ id: "r1", type: "row", props: { layout: "1" }, children: [{ id: "c1", type: "column", children: [
  { id: "k1", type: "code", props: { title: { ar: "اختبار" }, html: "<p>code</p>", js: code, height: "auto" } },
] }] }] }] } }];

const servers = [];
const listen = (handler) => new Promise((ok) => { const s = http.createServer(handler).listen(0, "127.0.0.1", () => ok(s)); servers.push(s); });
let codeFiles = [];
const codeSrv = await listen((req, res) => {
  const f = codeFiles.find((x) => "/1/" + x.path.slice(6) === req.url);
  if (!f) { res.writeHead(404); return res.end(); }
  const h = codeHeaders(pageOrigin);
  res.writeHead(200, h);
  res.end(f.body);
});
const codeOrigin = `http://localhost:${codeSrv.address().port}`;
let files = [];
const pageSrv = await listen((req, res) => {
  const path = req.url === "/" ? "index.html" : req.url.slice(1);
  const f = files.find((x) => x.path === path);
  if (!f) { res.writeHead(404); return res.end(); }
  // The site's policy with the local code origin in frame-src (https in production).
  let body = f.body.replace(/frame-src https:\/\/challenges\.cloudflare\.com [^;]*;/, `frame-src ${codeOrigin};`);
  res.writeHead(200, { "content-type": f.type, "set-cookie": "session=SECRET; Path=/" });
  res.end(body);
});
const pageOrigin = `http://127.0.0.1:${pageSrv.address().port}`;
files = render({ subdomain: "nour", default_lang: "ar", extra_langs: [] }, pages, { clinic: { name: { ar: "عيادة" } }, branches: [], doctors: [], services: [] },
  { codeBase: `${codeOrigin}/1/` });
codeFiles = files.filter((f) => f.path.startsWith("_code/"));
assert.equal(codeFiles[0].path, `_code/${codeFile("", "k1")}`);
assert.ok(files.find((f) => f.path === "assets/ui.js").body === UI_JS);

const b = await chromium.launch();
const p = await b.newPage();
await p.addInitScript(() => { window.__probes = []; addEventListener("message", (e) => { if (e.data && e.data.probe) window.__probes.push(e.data.probe); }); });
await p.goto(pageOrigin + "/", { waitUntil: "networkidle" });
await p.waitForTimeout(1500);
const probe = await p.evaluate(() => window.__probes[0]);
const height = await p.evaluate(() => document.querySelector("iframe.code-f").getBoundingClientRect().height);
const sandbox = await p.evaluate(() => document.querySelector("iframe.code-f").getAttribute("sandbox"));
const stillHere = await p.evaluate(() => location.href);
await b.close();
for (const s of servers) s.close();

assert.equal(probe.parentDoc, "blocked", "no access to the parent page");
assert.equal(probe.cookie, "blocked", "no cookies (opaque origin)");
assert.equal(probe.storage, "blocked", "no storage (opaque origin)");
assert.equal(probe.origin, "null", "the code runs in an opaque origin");
assert.ok(!sandbox.includes("allow-same-origin") && !sandbox.includes("allow-top-navigation"), sandbox);
assert.equal(stillHere, pageOrigin + "/", "the code cannot navigate the page");
assert.ok(height >= 880 && height <= 4000, `auto height followed the code (clamped): ${height}`);
console.log(JSON.stringify({ ok: true, probe, height, sandbox }));
