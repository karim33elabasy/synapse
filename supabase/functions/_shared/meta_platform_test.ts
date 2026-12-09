// deno test supabase/functions/_shared/meta_platform_test.ts
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  chunkText,
  decide,
  graphCode,
  hmacHex,
  inReplyHours,
  isEmergency,
  type PendingComment,
  parseSignedRequest,
  signatureOk,
  splitBody,
  systemPrompt,
  wantsHuman,
} from "./meta_platform.ts";

Deno.test("signature: the app secret's HMAC of the raw bytes passes, anything else fails", async () => {
  const raw = new TextEncoder().encode('{"object":"page"}');
  const good = `sha256=${await hmacHex("s3cret", '{"object":"page"}')}`;
  assert(await signatureOk("s3cret", raw, good));
  assert(!(await signatureOk("other", raw, good)));
  assert(!(await signatureOk("s3cret", raw, "sha256=00")));
  assert(!(await signatureOk("s3cret", raw, null)));
  assert(!(await signatureOk("", raw, good)));
});

Deno.test("split: WhatsApp changes go by phone number id; feed comments are pulled out of Page entries", () => {
  const wa = splitBody({ object: "whatsapp_business_account", entry: [{ id: "111", changes: [
    { field: "messages", value: { metadata: { phone_number_id: "555" }, messages: [] } },
    { field: "messages", value: { metadata: { phone_number_id: "666" }, statuses: [] } },
  ] }] });
  assertEquals(wa.map((p) => p.assetId).sort(), ["555", "666"]);

  const page = splitBody({ object: "page", entry: [{ id: "900", time: 1, changes: [
    { field: "feed", value: { item: "comment", verb: "add", comment_id: "1_2", post_id: "900_1", from: { id: "77", name: "Mona" },
      message: "price?", created_time: 1700000000 } },
  ], messaging: [] }] });
  assertEquals(page.length, 1);
  assertEquals(page[0].comments.length, 1);
  assertEquals(page[0].comments[0].text, "price?");
  assertEquals((page[0].body.entry as unknown[]).length, 0); // nothing left for meta_ingest

  const ig = splitBody({ object: "instagram", entry: [{ id: "1234", changes: [
    { field: "comments", value: { id: "4321", text: "hi", from: { id: "5", username: "x" }, media: { id: "9", ad_id: "42" } } },
  ] }] });
  assertEquals(ig[0].comments[0].platform, "instagram");
  assertEquals(ig[0].comments[0].ad_id, "42");
  assertEquals(splitBody({ object: "page", entry: [{ id: "bad" }] }), []);
});

Deno.test("signed_request: verified with the app secret", async () => {
  const payload = btoa(JSON.stringify({ user_id: "123456" })).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode("sec"), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(payload)));
  const s = btoa(String.fromCharCode(...sig)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  assertEquals((await parseSignedRequest(`${s}.${payload}`, "sec"))?.user_id, "123456");
  assertEquals(await parseSignedRequest(`${s}.${payload}`, "nope"), null);
});

Deno.test("graph errors become plain codes", () => {
  assertEquals(graphCode({ error: { code: 190 } }), "token_expired");
  assertEquals(graphCode({ error: { code: 131047 } }), "window_closed");
  assertEquals(graphCode({ error: { code: 131026 } }), "no_whatsapp");
  assertEquals(graphCode({ error: { code: 4 } }), "rate_limited");
  assertEquals(graphCode({ error: { code: 200 } }), "permission_missing");
  assertEquals(graphCode({}), "send_failed");
});

Deno.test("reply hours: 24/7, inside a schedule, outside working hours, over midnight", () => {
  const sch = { "1": [["09:00", "17:00"]], "5": [["20:00", "02:00"]] };
  assert(inReplyHours("always", null, 1, "2026-12-07T03:00"));
  assert(inReplyHours("schedule", sch, 1, "2026-12-07T10:30"));
  assert(!inReplyHours("schedule", sch, 1, "2026-12-07T17:00"));
  assert(inReplyHours("outside_hours", sch, 1, "2026-12-07T18:00"));
  assert(!inReplyHours("outside_hours", sch, 1, "2026-12-07T09:00"));
  assert(inReplyHours("schedule", sch, 5, "2026-12-11T23:30"));
  assert(!inReplyHours("schedule", sch, 2, "2026-12-08T10:00"));
});

Deno.test("guards: emergencies and requests for a person", () => {
  assert(isEmergency("\u{0639}\u{0646}\u{062f}\u{064a} \u{0646}\u{0632}\u{064a}\u{0641} \u{0645}\u{0646} \u{0627}\u{0644}\u{0636}\u{0631}\u{0633}")); // \u{0639}\u{0646}\u{062f}\u{064a} \u{0646}\u{0632}\u{064a}\u{0641} \u{0645}\u{0646} \u{0627}\u{0644}\u{0636}\u{0631}\u{0633}
  assert(isEmergency("my face has swelling near the eye"));
  assert(!isEmergency("how much is cleaning?"));
  assert(wantsHuman("\u{0639}\u{0627}\u{064a}\u{0632} \u{0627}\u{0643}\u{0644}\u{0645} \u{062d}\u{062f}", [])); // \u{0639}\u{0627}\u{064a}\u{0632} \u{0627}\u{0643}\u{0644}\u{0645} \u{062d}\u{062f}
  assert(wantsHuman("can I talk to a real person", []));
  assert(wantsHuman("refund please", ["refund"]));
  assert(!wantsHuman("when are you open", ["refund"]));
});

Deno.test("chunks: bounded size, overlap, nothing empty", () => {
  const text = Array.from({ length: 60 }, (_, i) => `Sentence number ${i} about teeth whitening and prices.`).join(" ");
  const chunks = chunkText(text, 300, 50);
  assert(chunks.length > 3);
  assert(chunks.every((c) => c.length <= 300 && c.length >= 3));
  assertEquals(chunkText("   "), []);
  assertEquals(chunkText("x".repeat(5000), 900, 100).length, 7);
});

Deno.test("prompt: stable clinic part first, prices only when allowed, disclosure on the first reply", () => {
  const s = { agent_name: "Dahab", tone: "friendly", dialect: "egyptian", booking_mode: "needs_confirmation",
    share_prices: false, instructions: null, greeting: null, emergency_phone: null, handover_after_unknown: 2 };
  const a = systemPrompt(s, { clinic: "C" }, { nowLocal: "2026-12-09T10:00", tz: "Africa/Cairo", firstReply: true,
    isPatient: false, name: null, upcoming: [], kb: [] });
  const b = systemPrompt(s, { clinic: "C" }, { nowLocal: "2026-12-09T11:00", tz: "Africa/Cairo", firstReply: false,
    isPatient: false, name: null, upcoming: [], kb: ["x"] });
  assertEquals(a.split("\n---\n")[0], b.split("\n---\n")[0]);
  assert(a.includes("Do not state prices"));
  assert(a.includes("automated assistant"));
  assert(b.includes("KNOWLEDGE"));
});

Deno.test("comment rules: first matching rule, then defaults (hide spam, queue complaints)", () => {
  const c: PendingComment = { id: "1", platform: "facebook", post_id: "p1", ad_id: null, from_name: "A", text: "Price please",
    connection_id: "x", comment_id: "1_1", is_reply: false };
  const s = { comments_reply: true, comments_dm: true, comments_hide: true, hide_categories: ["spam", "abuse", "links"] };
  assertEquals(decide(c, "price", [], s).action, "reply_dm");
  assertEquals(decide(c, "complaint", [], s).action, "queue");
  assertEquals(decide({ ...c, text: "visit www.x.com" }, "other", [], s).action, "hide");
  assertEquals(decide(c, "spam", [], s).action, "hide");
  const rules = [{ id: "r", scope: "post", target_id: "p2", match: "any", words: [], action: "delete", reply_text: null, dm_text: null },
    { id: "r2", scope: "all", target_id: null, match: "words", words: ["price"], action: "dm", reply_text: null, dm_text: "Hi" }];
  assertEquals(decide(c, "price", rules, s).action, "dm");
  assertEquals(decide(c, "praise", [], { ...s, comments_reply: false }).action, "none");
});
