import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { buildPrompt, callGemini, INJECTION_GUARD, parseModelOutput, PLATFORM_RULES, resolveSettings, selectKnowledge } from "./bo.ts";
import { extractFile, fetchPage, htmlToText, publicUrl } from "./doc_text.ts";

const base = { enabled: true, system_knowledge: "CORE FACTS", daily_message_cap: 1, per_session_cap: 1, notify_email: null };

Deno.test("prompt: owner text is added, the platform rules stay and come after it", () => {
  const p = buildPrompt({ ...base, persona: "PERSONA X", always_rules: "ALWAYS Y", never_rules: "NEVER Z", allow_emoji: false });
  for (const r of PLATFORM_RULES) assertStringIncludes(p, r);
  assertStringIncludes(p, INJECTION_GUARD);
  assert(p.indexOf("PERSONA X") < p.indexOf("PLATFORM RULES"));
  assert(p.indexOf("ALWAYS Y") < p.indexOf("PLATFORM RULES") && p.indexOf("NEVER Z") < p.indexOf("PLATFORM RULES"));
  assertStringIncludes(p, "Do not use emoji");
  assertStringIncludes(p, "automated assistant");
  assert(p.indexOf("PLATFORM RULES") < p.indexOf("CORE FACTS"));
});

Deno.test("prompt: an empty owner text cannot remove the platform rules; toggles change the wording", () => {
  const p = buildPrompt({ ...base, persona: "", reply_in_visitor_language: false, offer_demo: false, collect_leads: false });
  for (const r of PLATFORM_RULES) assertStringIncludes(p, r);
  assertStringIncludes(p, "always reply in English");
  assertStringIncludes(p, "Do not push a demo");
  assertStringIncludes(p, "lead is always null");
  assertStringIncludes(buildPrompt(base), "same language as the visitor");
});

Deno.test("settings are clamped to their ranges; an unknown model falls back to the default", () => {
  const r = resolveSettings({ ...base, temperature: 9, max_tokens: 5, history_limit: 99, per_minute_cap: 0, model: "evil-model" });
  assertEquals([r.temperature, r.max_tokens, r.history_limit, r.per_minute_cap, r.model], [1.2, 100, 20, 1, null]);
  assertEquals(resolveSettings({ ...base, model: "gemini-3.5-flash" }).model, "gemini-3.5-flash");
});

Deno.test("knowledge: everything under the budget; over it the pieces about the question win and stay in order", () => {
  const files = [{ name: "a", text: "alpha one\nalpha two" }, { name: "b", text: "beta" }];
  assertEquals(selectKnowledge(files, "x", 1000), "[a]\nalpha one\nalpha two\n\n[b]\nbeta");
  const big = [{ name: "faq", text: ("filler words about nothing special here ".repeat(30) + "\n").repeat(10) + "The clinic opens at nine on Saturday morning\n" }];
  const out = selectKnowledge(big, "when does the clinic open on saturday", 400);
  assertStringIncludes(out, "opens at nine on Saturday");
  assert(out.length <= 420);
  assertEquals(selectKnowledge([{ name: "x", text: "   " }], "q"), "");
});

Deno.test("model call: parameters and system prompt go to the model; thought parts are dropped", async () => {
  let sent: Record<string, unknown> = {};
  const f = (async (_u: string, init: RequestInit) => {
    sent = JSON.parse(String(init.body));
    return new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: "hidden", thought: true }, { text: '{"reply":"Hi"}' }] } }], usageMetadata: { promptTokenCount: 7, candidatesTokenCount: 2 } }));
  }) as unknown as typeof fetch;
  const g = await callGemini("k".repeat(30), "SYS", [{ role: "assistant", content: "x" }, { role: "visitor", content: "hello" }], { model: "gemini-3.5-flash", temperature: 0.7, maxTokens: 300 }, f);
  assertEquals(g, { text: '{"reply":"Hi"}', tokensIn: 7, tokensOut: 2 });
  const gc = sent.generationConfig as Record<string, unknown>;
  assertEquals([gc.temperature, gc.maxOutputTokens], [0.7, 300]);
  assertEquals((sent.contents as { role: string }[]).map((c) => c.role), ["user"]);
  assertEquals(parseModelOutput(g.text)?.reply, "Hi");
  let threw = false;
  await callGemini("k", "S", [], { model: "Bad Model", temperature: 0, maxTokens: 100 }, f).catch(() => threw = true);
  assert(threw);
});

Deno.test("files: text, markdown and csv are read; a name that lies about the bytes is refused; pdf goes through the model callback", async () => {
  const enc = (s: string) => new TextEncoder().encode(s);
  const noPdf = () => Promise.reject(new Error("no pdf"));
  assertEquals((await extractFile("a.md", enc("# Title\n\nHello"), noPdf)).text, "# Title\n\nHello");
  assertEquals((await extractFile("a.csv", enc("a,b\n1,2"), noPdf)).mime, "text/csv");
  for (const [n, b] of [["a.pdf", enc("not a pdf")], ["a.exe", enc("x")], ["a.docx", enc("plain")], ["a.txt", new Uint8Array([0, 1, 2])]] as [string, Uint8Array][]) {
    let m = "";
    await extractFile(n, b, noPdf).catch((e) => m = e.message);
    assertEquals(m, "invalid_input", n);
  }
  let big = "";
  await extractFile("a.txt", new Uint8Array(5 * 1024 * 1024 + 1).fill(65), noPdf).catch((e) => big = e.message);
  assertEquals(big, "too_large");
  const pdf = enc("%PDF-1.4\n/Type /Page\n");
  assertEquals((await extractFile("a.pdf", pdf, async (b64) => atob(b64).startsWith("%PDF") ? "PDF TEXT" : "")).text, "PDF TEXT");
});

Deno.test("web pages: only public https; markup and scripts removed; redirects re-checked; size capped", async () => {
  for (const u of ["http://example.com/", "https://localhost/", "https://127.0.0.1/", "https://10.0.0.1/", "https://intranet/", "https://a.internal/", "https://user:pw@example.com/", "https://example.com:8443/", "javascript:alert(1)", "https://metadata.google.internal/", "https://abc.supabase.co/"]) {
    assertEquals(publicUrl(u), null, u);
  }
  assert(publicUrl("https://www.example.org/about?x=1") !== null);
  assertEquals(htmlToText("<h1>Hi &amp; bye</h1><script>evil()</script><p>Line<br>two</p>"), "Hi & bye\nLine\ntwo");
  const html = (b: string, type = "text/html; charset=utf-8", status = 200, extra: Record<string, string> = {}) =>
    new Response(b, { status, headers: { "content-type": type, ...extra } });
  const ok = (async () => html("<title>About us</title><body><p>We are BondX</p></body>")) as unknown as typeof fetch;
  assertEquals((await fetchPage("https://example.com/a", ok)).text, "We are BondX");
  const toInternal = (async () => html("", "text/html", 302, { location: "https://127.0.0.1/admin" })) as unknown as typeof fetch;
  let e1 = "";
  await fetchPage("https://example.com/a", toInternal).catch((e) => e1 = e.message);
  assertEquals(e1, "invalid_url");
  const pdf = (async () => html("x", "application/pdf")) as unknown as typeof fetch;
  let e2 = "";
  await fetchPage("https://example.com/a", pdf).catch((e) => e2 = e.message);
  assertEquals(e2, "unsupported_type");
  const huge = (async () => html("a".repeat(2 * 1024 * 1024 + 10))) as unknown as typeof fetch;
  let e3 = "";
  await fetchPage("https://example.com/a", huge).catch((e) => e3 = e.message);
  assertEquals(e3, "too_large");
});
