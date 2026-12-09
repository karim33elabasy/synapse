import { assertEquals } from "jsr:@std/assert@1";
import { withCors } from "./cors.ts";

const ok = withCors(() => new Response("{}", { status: 200, headers: { "content-type": "application/json" } }));
const boom = withCors(() => {
  throw new Error("x");
});
const req = (method: string, origin?: string) =>
  new Request("https://x.test/f", { method, headers: origin ? { origin } : {} });

Deno.test("allowed origin is reflected with Vary", async () => {
  const r = await ok(req("POST", "https://app.bondxtech.com"));
  assertEquals(r.headers.get("access-control-allow-origin"), "https://app.bondxtech.com");
  assertEquals(r.headers.get("vary"), "Origin");
  assertEquals(r.headers.get("content-type"), "application/json");
});
Deno.test("localhost and 127.0.0.1 any port allowed", async () => {
  for (const o of ["http://localhost:5173", "http://127.0.0.1:8080", "http://localhost"]) {
    assertEquals((await ok(req("POST", o))).headers.get("access-control-allow-origin"), o);
  }
});
Deno.test("disallowed origin gets no ACAO", async () => {
  for (const o of ["https://evil.example", "https://app.bondxtech.com.evil.io", "http://app.bondxtech.com", "http://localhost.evil.io"]) {
    const r = await ok(req("POST", o));
    assertEquals(r.headers.get("access-control-allow-origin"), null);
    assertEquals(r.status, 200);
  }
});
Deno.test("no origin is unchanged", async () => {
  const r = await ok(req("POST"));
  assertEquals(r.headers.get("access-control-allow-origin"), null);
  assertEquals(r.headers.get("vary"), null);
  assertEquals(r.status, 200);
});
Deno.test("OPTIONS from allowed origin is 204 with headers", async () => {
  const r = await ok(req("OPTIONS", "https://app.bondxtech.com"));
  assertEquals(r.status, 204);
  assertEquals(r.headers.get("access-control-allow-origin"), "https://app.bondxtech.com");
  assertEquals(r.headers.get("access-control-max-age"), "86400");
  assertEquals(r.headers.get("access-control-allow-methods"), "POST, GET, OPTIONS");
  assertEquals(r.headers.get("access-control-allow-headers")!.includes("x-synapse-version"), true);
});
Deno.test("thrown error still carries headers", async () => {
  const r = await boom(req("POST", "https://app.bondxtech.com"));
  assertEquals(r.status, 500);
  assertEquals(r.headers.get("access-control-allow-origin"), "https://app.bondxtech.com");
});
Deno.test("OPTIONS without origin passes to handler", async () => {
  assertEquals((await ok(req("OPTIONS"))).status, 200);
});

Deno.test("the platform console origin (apex) is allowed; lookalikes are not", async () => {
  assertEquals((await ok(req("POST", "https://bondxtech.com"))).headers.get("access-control-allow-origin"), "https://bondxtech.com");
  for (const o of ["https://www.bondxtech.com.evil.io", "http://bondxtech.com", "https://evilbondxtech.com", "https://x.bondxtech.com"]) {
    assertEquals((await ok(req("POST", o))).headers.get("access-control-allow-origin"), null);
  }
});
Deno.test("Origin null (file://) only with allowNull", async () => {
  const strict = withCors(() => new Response("{}"));
  const loose = withCors(() => new Response("{}"), { allowNull: true });
  assertEquals((await strict(req("POST", "null"))).headers.get("access-control-allow-origin"), null);
  assertEquals((await loose(req("POST", "null"))).headers.get("access-control-allow-origin"), "null");
  assertEquals((await loose(req("OPTIONS", "null"))).status, 204);
});
