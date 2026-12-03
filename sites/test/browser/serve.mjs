// A local server for rendered sites (tools/render_all.ts output): static files of <root>/<site>/, the fonts of
// sites/fonts/v3 at /_fonts/, and a booking stub so the booking widgets run as on a live site with online booking ON:
// GET /_api/booking/options (instant booking, every doctor at every branch), /_api/booking/slots (the next 10 open
// days with times), /_api/booking/next (each doctor's next free slot), /_api/state (form open, no Turnstile) and
// POST /_api/booking/book (answers «booked» and records the request in `server.booked`). Set `server.site` to switch.
import { createServer } from "node:http";
import { readFileSync, existsSync, statSync } from "node:fs";
import { join, extname } from "node:path";

const FONTS = new URL("../../fonts/v3/", import.meta.url).pathname;
const TYPES = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript", ".woff2": "font/woff2", ".svg": "image/svg+xml", ".xml": "text/xml", ".json": "application/json" };
const iso = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

/** Days from tomorrow on (Friday off), with times every 30 minutes from 12:00 to 20:30, a few taken. */
function days(n = 10) {
  const out = [];
  const now = new Date();
  for (let i = 1; out.length < n && i < 30; i++) {
    const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + i);
    if (d.getDay() === 5) continue;
    const times = [];
    for (let h = 12; h <= 20; h++) for (const m of ["00", "30"]) if ((h * 7 + i) % 5) times.push(`${String(h).padStart(2, "0")}:${m}`);
    out.push({ date: iso(d), times });
  }
  return out;
}

export function serve(root, opts = {}) {
  const booking = opts.booking !== false;
  const state = { site: "", booked: [] };
  const json = (res, code, body) => { res.writeHead(code, { "content-type": "application/json" }); res.end(JSON.stringify(body)); };
  const server = createServer((req, res) => {
    const url = new URL(req.url, "http://x");
    const p = url.pathname;
    if (p.startsWith("/_api/")) {
      const stubFile = join(root, state.site, "_stub.json");
      const st = existsSync(stubFile) ? JSON.parse(readFileSync(stubFile, "utf8")) : { doctors: [], branches: [], services: [], currency: "EGP" };
      if (p === "/_api/state") return json(res, 200, { form: "open" });
      if (!booking) return json(res, 200, { ok: true, open: false });
      if (p === "/_api/booking/options") {
        const branches = st.branches.map((b) => ({ ...b, mode: "instant", pick: "exact_time", confirm: "none", ahead: 14, urgent: null }));
        return json(res, 200, { ok: true, open: true, currency: st.currency, doctors: st.doctors.map((d, i) => ({ ...d, branches: i % 2 && branches.length > 1 ? branches.slice(0, 1) : branches,
          services: st.services.filter((v) => typeof v.price === "number").slice(0, 4).map((v) => ({ ...v, minutes: 30 })) })) });
      }
      if (p === "/_api/booking/slots") return json(res, 200, { ok: true, pick: "exact_time", mode: "instant", days: days(), urgent: null });
      if (p === "/_api/booking/next") {
        const d = days(3);
        return json(res, 200, { ok: true, any: { day: d[0].date, time: d[0].times[0] }, doctors: Object.fromEntries(st.doctors.map((x, i) => [x.id, { day: d[i % 3].date, time: d[i % 3].times[i % 4] }])) });
      }
      if (p === "/_api/booking/book" && req.method === "POST") {
        let body = "";
        req.on("data", (c) => { body += c; });
        req.on("end", () => {
          const b = JSON.parse(body || "{}");
          state.booked.push(b);
          json(res, 200, { ok: true, kind: "booked", confirm: "none", day: b.day, time: b.time });
        });
        return;
      }
      return json(res, 404, { ok: false, code: "not_found" });
    }
    let file = p.startsWith("/_fonts/") ? join(FONTS, p.slice(8)) : join(root, state.site, decodeURIComponent(p));
    if (existsSync(file) && statSync(file).isDirectory()) file = join(file, "index.html");
    if (!existsSync(file)) { res.writeHead(404); return res.end(); }
    res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
    res.end(readFileSync(file));
  }).listen(0);
  return { state, server, port: () => server.address().port, close: () => server.close() };
}

/** Starter photos are hotlinked from Unsplash; checks that need no pixels get a flat placeholder of the same box. */
export const flatUnsplash = (page) => page.route(/images\.unsplash\.com/, (r) => r.fulfill({ status: 200, contentType: "image/svg+xml",
  body: '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="10"><rect width="8" height="10" fill="#cfc8bd"/></svg>' }));
