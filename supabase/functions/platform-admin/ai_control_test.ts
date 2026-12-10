import { assert, assertEquals } from "jsr:@std/assert@1";
import { type AiCtl, aiControl, cleanAgentSettings, cleanBoSettings, cleanClinicOverride, type FileRow } from "./ai_control.ts";

const ADMIN = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const ORG = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const FID = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";

function fake(over: Partial<AiCtl> = {}) {
  const calls: { fn: string; args: Record<string, unknown> }[] = [];
  const audits: string[] = [];
  const r2 = new Map<string, number>();
  const files = new Map<string, FileRow & { content?: string }>();
  const sent: { system?: string; params?: unknown; turns?: unknown } = {};
  const ctl: AiCtl = {
    adminId: ADMIN,
    audit: async (a) => void audits.push(a),
    db: {
      rpc: async (fn, args) => { calls.push({ fn, args }); return { data: 7, error: null }; },
      boSettings: async () => ({ enabled: true, system_knowledge: "CORE", daily_message_cap: 10, per_session_cap: 5, notify_email: null, model: null, temperature: 0.4, max_tokens: 800, collect_leads: true }),
      aiSettingsModel: async () => "gemini-3.1-flash-lite",
      listFiles: async (withContent) => [...files.values()].map((f) => withContent ? f : { ...f, content: undefined }),
      getFile: async (id) => files.get(id) ?? null,
      insertFile: async (row) => { const f = { created_at: "now", updated_at: "now", error: null, source_url: null, ...row } as unknown as FileRow; files.set(f.id, f); return f; },
      updateFile: async (id, patch) => { const f = files.get(id); if (!f) return false; Object.assign(f, patch); return true; },
      deleteFile: async (id) => files.delete(id),
      agentPlatform: async () => ({ guidance: "", enabled: true }),
      emails: async () => ({ [ADMIN]: "boss@example.com" }),
      versions: async () => [{ version: 2, note: "n", changed_by: ADMIN, changed_at: "2027-06-07T00:00:00Z" }],
      version: async () => ({ persona: "p" }),
    },
    aiKey: async () => "k".repeat(30),
    model: async (_k, system, turns, params) => {
      sent.system = system; sent.params = params; sent.turns = turns;
      return { text: JSON.stringify({ reply: "Hello from the mock", lead: { name: "N", clinic: "C", contact: "a@b.co" } }), tokensIn: 11, tokensOut: 4 };
    },
    pdfText: async () => "PDF BODY",
    r2: { put: async (k, b) => { r2.set(k, b.length); return true; }, del: async (k) => r2.delete(k) },
    page: async (u) => ({ text: "Page text", title: "Page", url: u }),
    agentTest: async () => new Response(JSON.stringify({ reply: "from agent" }), { status: 200 }),
    ...over,
  };
  return { ctl, calls, audits, r2, files, sent };
}
const run = async (a: string, b: Record<string, unknown>, t = fake()) => {
  const r = await aiControl(a, b, t.ctl);
  return { status: r!.status, body: await r!.json(), t };
};
const b64 = (s: string) => btoa(s);

Deno.test("validation: out-of-range or wrong-typed settings are refused, valid ones pass through", () => {
  assertEquals(cleanBoSettings({ temperature: 2 }), null);
  assertEquals(cleanBoSettings({ max_tokens: 50 }), null);
  assertEquals(cleanBoSettings({ model: "not-allowed" }), null);
  assertEquals(cleanBoSettings({ notify_email: "nope" }), null);
  assertEquals(cleanBoSettings({ enabled: "yes" }), null);
  assertEquals(cleanBoSettings({ persona: "x".repeat(3001) }), null);
  assertEquals(cleanBoSettings([]), null);
  assertEquals(cleanBoSettings({ temperature: 0.456, model: "", persona: " hi\u0000 ", per_session_cap: 3 }), { temperature: 0.46, model: "", persona: "hi", per_session_cap: 3 });
  assertEquals(cleanAgentSettings({ max_tokens: 5000 }), null);
  assertEquals(cleanAgentSettings({ defaults: { reply_mode: "never" } }), null);
  assertEquals(cleanAgentSettings({ quota: { messages: -1 } }), null);
  assertEquals(cleanAgentSettings({ models: { reply: "Bad Model!" } }), null);
  assert(cleanAgentSettings({ enabled: false, quota: { daily_messages: null, hard_stop: true }, defaults: { handover_after_unknown: 3 } }) !== null);
  assertEquals(cleanClinicOverride({ force_off: "x" }), null);
  assertEquals(cleanClinicOverride({ temperature: 3 }), null);
  assertEquals(cleanClinicOverride({ force_off: true, max_tokens: null }), { force_off: true, max_tokens: null });
});

Deno.test("settings save goes to the versioned database function with the admin id; bad input never reaches it", async () => {
  const ok = await run("bo_settings_set", { settings: { temperature: 0.3, persona: "Warm" }, note: "tone" });
  assertEquals(ok.status, 200);
  assertEquals(ok.t.calls[0].fn, "site_chat_settings_apply");
  assertEquals(ok.t.calls[0].args, { p_admin: ADMIN, p: { temperature: 0.3, persona: "Warm" }, p_note: "tone" });
  const bad = await run("bo_settings_set", { settings: { temperature: 5 } });
  assertEquals([bad.status, bad.body.code, bad.t.calls.length], [400, "invalid_input", 0]);
  assertEquals((await run("bo_settings_set", {})).status, 400);
  assertEquals((await run("agent_ctl_set", { settings: { enabled: false } })).t.calls[0].fn, "platform_ai_agent_apply");
  const rs = await run("ai_version_restore", { scope: "bo", version: 3 });
  assertEquals([rs.t.calls[0].fn, rs.t.calls[0].args.p_version], ["site_chat_settings_restore", 3]);
  assertEquals((await run("ai_version_restore", { scope: "other", version: 3 })).status, 400);
  assertEquals((await run("agent_clinic_set", { org_id: "x", force_off: true })).status, 400);
  const cs = await run("agent_clinic_set", { org_id: ORG, force_off: true, force_off_reason: "abuse" });
  assertEquals(cs.t.calls[0].fn, "platform_ai_clinic_apply");
});

Deno.test("Try it: uses the draft settings and the enabled files, never stores anything, honours the lead toggle", async () => {
  const t = fake();
  await run("bo_file_add", { name: "faq.txt", data: b64("We open at nine.") }, t);
  await run("bo_file_add", { name: "off.txt", data: b64("SECRET OFF TEXT") }, t);
  const off = [...t.files.values()].find((f) => f.name === "off.txt")!;
  await run("bo_file_set", { id: off.id, enabled: false }, t);
  t.calls.length = 0;
  const r = await run("bo_try", { message: "When do you open?", settings: { persona: "DRAFT PERSONA", temperature: 0.9, max_tokens: 300, collect_leads: false } }, t);
  assertEquals(r.status, 200);
  assertEquals(r.body.reply, "Hello from the mock");
  assertEquals(r.body.lead, null);
  assertEquals(t.sent.params, { model: "gemini-3.1-flash-lite", temperature: 0.9, maxTokens: 300 });
  assert(t.sent.system!.includes("DRAFT PERSONA") && t.sent.system!.includes("We open at nine.") && !t.sent.system!.includes("SECRET OFF TEXT"));
  assert(t.sent.system!.includes("PLATFORM RULES"));
  assertEquals(t.calls.length, 0); // nothing is written
  assertEquals((await run("bo_try", { message: "" })).status, 400);
  assertEquals((await run("bo_try", { message: "x".repeat(1001) })).status, 400);
  assertEquals((await run("bo_try", { message: "hi", history: [{ role: "system", content: "x" }] })).status, 400);
  const nokey = await run("bo_try", { message: "hi" }, fake({ aiKey: async () => null }));
  assertEquals(nokey.status, 409);
  const down = await run("bo_try", { message: "hi" }, fake({ model: async () => { throw new Error("boom"); } }));
  assertEquals([down.status, down.body.code], [502, "ai_failed"]);
});

Deno.test("files: upload stores the original in R2 under the knowledge prefix and keeps the text; delete removes both", async () => {
  const t = fake();
  const up = await run("bo_file_add", { name: "Price list (v2).txt", data: b64("Hello world") }, t);
  assertEquals(up.status, 200);
  assertEquals(up.body.original_stored, true);
  const key = [...t.r2.keys()][0];
  assert(/^platform\/site-chat-knowledge\/[0-9a-f-]{36}\/Price_list__v2_\.txt$/.test(key), key);
  assertEquals(up.body.file.chars, 11);
  assertEquals(up.body.file.r2_key, "stored"); // the key itself is not sent to the browser
  assertEquals(t.audits, ["bo_file_add"]);
  const id = up.body.file.id;
  assertEquals((await run("bo_files_list", {}, t)).body.files.length, 1);
  assertEquals((await run("bo_file_delete", { id }, t)).status, 200);
  assertEquals([t.r2.size, t.files.size], [0, 0]);
  assertEquals((await run("bo_file_delete", { id }, t)).status, 404);
  // R2 refuses the delete: the row stays so nothing is orphaned
  const t2 = fake({ r2: { put: async () => true, del: async () => false } });
  const up2 = await run("bo_file_add", { name: "a.txt", data: b64("abc") }, t2);
  const d2 = await run("bo_file_delete", { id: up2.body.file.id }, t2);
  assertEquals([d2.status, d2.body.code, t2.files.size], [502, "storage_unavailable", 1]);
  // R2 is down at upload: the text is still kept and the owner is told the original is not stored
  const t3 = fake({ r2: { put: async () => false, del: async () => true } });
  const up3 = await run("bo_file_add", { name: "a.txt", data: b64("abc") }, t3);
  assertEquals([up3.status, up3.body.original_stored, up3.body.file.r2_key], [200, false, null]);
});

Deno.test("files: bad uploads fail with their own 4xx, never a 5xx", async () => {
  const t = fake();
  assertEquals((await run("bo_file_add", { name: "a.exe", data: b64("x") }, t)).status, 400);
  assertEquals((await run("bo_file_add", { name: "a.pdf", data: b64("not a pdf") }, t)).status, 400);
  assertEquals((await run("bo_file_add", { name: "a.txt", data: "!!!not base64" }, t)).status, 400);
  assertEquals((await run("bo_file_add", { name: "a.txt", data: "x".repeat(7_000_000) }, t)).status, 413);
  assertEquals((await run("bo_file_add", { name: "", data: "" }, t)).status, 400);
  assertEquals((await run("bo_file_add", { name: "a.txt", data: b64("   ") }, t)).status, 422);
  assertEquals((await run("bo_file_set", { id: "nope", enabled: true }, t)).status, 400);
  assertEquals((await run("bo_file_set", { id: FID, enabled: true }, t)).status, 404);
  assertEquals((await run("bo_file_url_add", { url: "" }, t)).status, 400);
  const badUrl = fake({ page: async () => { throw new Error("invalid_url"); } });
  assertEquals((await run("bo_file_url_add", { url: "http://localhost" }, badUrl)).body.code, "invalid_url");
  const down = fake({ page: async () => { throw new Error("fetch_failed"); } });
  assertEquals((await run("bo_file_url_add", { url: "https://example.com" }, down)).status, 502);
  // pdf goes through the model callback; without a key it says so
  const pdf = "%PDF-1.4\n/Type /Page\n";
  assertEquals((await run("bo_file_add", { name: "a.pdf", data: b64(pdf) }, fake({ aiKey: async () => null }))).status, 409);
  const okPdf = await run("bo_file_add", { name: "a.pdf", data: b64(pdf) });
  assertEquals([okPdf.status, okPdf.body.file.chars], [200, 8]);
  // the file count is capped
  const full = fake();
  for (let i = 0; i < 40; i++) await run("bo_file_add", { name: `f${i}.txt`, data: b64("x" + i) }, full);
  assertEquals((await run("bo_file_add", { name: "one-more.txt", data: b64("x") }, full)).body.code, "limit_reached");
});

Deno.test("web page files: stored as text on R2, refreshable; versions list shows who", async () => {
  const t = fake();
  const a = await run("bo_file_url_add", { url: "https://example.com/about" }, t);
  assertEquals([a.status, a.body.file.kind, a.body.file.source_url], [200, "url", "https://example.com/about"]);
  assert([...t.r2.keys()][0].endsWith("/page.txt"));
  const rf = await run("bo_file_refresh", { id: a.body.file.id }, t);
  assertEquals(rf.status, 200);
  const v = await run("ai_versions", { scope: "bo" }, t);
  assertEquals(v.body.versions[0].by, "boss@example.com");
  assertEquals((await run("ai_version_get", { scope: "agent", version: 1 }, t)).body.snapshot, { persona: "p" });
});

Deno.test("agent Try it is forwarded to ai-agent (which sends nothing to Meta); bad input is refused first", async () => {
  let got: Record<string, unknown> | null = null;
  const t = fake({ agentTest: async (b) => { got = b; return new Response('{"reply":"ok"}', { status: 200 }); } });
  const r = await run("agent_try", { org_id: ORG, messages: [{ role: "user", text: "hi" }] }, t);
  assertEquals(r.status, 200);
  assertEquals((got as unknown as Record<string, unknown>).action, "platform_test");
  assertEquals((await run("agent_try", { org_id: "x", messages: [{}] }, t)).status, 400);
  assertEquals((await run("agent_try", { org_id: ORG, messages: [] }, t)).status, 400);
  assertEquals(await aiControl("not_mine", {}, t.ctl), null);
});
