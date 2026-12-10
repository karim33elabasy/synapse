// deno test supabase/functions/_shared/meta_platform_test.ts
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  chunkText,
  decide,
  graphCode,
  hmacB64url,
  hmacHex,
  inReplyHours,
  isEmergency,
  type PendingComment,
  parseSignedRequest,
  signatureOk,
  splitBody,
  namedSlots,
  readableFacts,
  safePublicText,
  systemPrompt,
  wantsHuman,
  withDisclosure,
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

Deno.test("signed_request: constant-time verified, HMAC-SHA256 only, fresh issued_at only (L4)", async () => {
  const b64 = (t: string) => btoa(t).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const now = 1_800_000_000;
  const make = async (body: Record<string, unknown>, secret = "sec") => {
    const payload = b64(JSON.stringify(body));
    return `${await hmacB64url(secret, payload)}.${payload}`;
  };
  const good = await make({ user_id: "123456", algorithm: "HMAC-SHA256", issued_at: now - 60 });
  assertEquals((await parseSignedRequest(good, "sec", now))?.user_id, "123456");
  assertEquals(await parseSignedRequest(good, "nope", now), null);
  assertEquals(await parseSignedRequest(await make({ user_id: "1", algorithm: "none", issued_at: now }), "sec", now), null);
  assertEquals(await parseSignedRequest(await make({ user_id: "1", algorithm: "HMAC-SHA256", issued_at: now - 30 * 86_400 }), "sec", now), null);
  assertEquals(await parseSignedRequest(await make({ user_id: "1", algorithm: "HMAC-SHA256" }), "sec", now), null);
  assertEquals(await parseSignedRequest("x.y", "sec", now), null);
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
  assert(a.includes("do not state prices"));
  assert(a.includes("automated assistant"));
  assert(a.includes("2026-12-10 Thursday") && a.includes("= tomorrow"));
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

Deno.test("round 2 guards: swelling with pain is urgent, a plain question is not", () => {
  assert(isEmergency("\u{0627}\u{0628}\u{0646}\u{064a} \u{0639}\u{0646}\u{062f}\u{0647} \u{0648}\u{062c}\u{0639} \u{062c}\u{0627}\u{0645}\u{062f} \u{0648}\u{0648}\u{0631}\u{0645} \u{0641}\u{064a} \u{062e}\u{062f}\u{0647} \u{0645}\u{0646} \u{0627}\u{0645}\u{0628}\u{0627}\u{0631}\u{062d}"));
  assert(isEmergency("\u{0633}\u{0646}\u{062a}\u{0647} \u{0627}\u{062a}\u{0643}\u{0633}\u{0631}\u{062a} \u{0648}\u{0647}\u{0648} \u{0628}\u{064a}\u{0644}\u{0639}\u{0628}"));
  assert(isEmergency("my cheek is swollen and the pain is bad"));
  assert(!isEmergency("\u{0627}\u{0644}\u{062d}\u{0634}\u{0648} \u{0628}\u{0643}\u{0627}\u{0645} \u{0639}\u{0646}\u{062f}\u{0643}\u{0645}\u{061f}"));
  assert(!isEmergency("\u{0639}\u{0627}\u{064a}\u{0632} \u{0627}\u{062d}\u{062c}\u{0632} \u{0628}\u{0643}\u{0631}\u{0629} \u{0628}\u{0639}\u{062f} \u{0627}\u{0644}\u{0645}\u{063a}\u{0631}\u{0628}"));
});

Deno.test("disclosure: fixed text before the FIRST reply only, in the customer's language", () => {
  const s = { agent_name: "\u{0633}\u{0627}\u{0631}\u{0629}", greeting: null };
  const first = withDisclosure("\u{0627}\u{0644}\u{062d}\u{0634}\u{0648} \u{0628}\u{0640}800 \u{062c}\u{0646}\u{064a}\u{0647}.", true, s, "\u{0639}\u{064a}\u{0627}\u{062f}\u{0629} \u{0627}\u{0644}\u{0646}\u{0648}\u{0631}", "ar");
  assert(first.startsWith("\u{0623}\u{0647}\u{0644}\u{0627}\u{064b} \u{0628}\u{062d}\u{0636}\u{0631}\u{062a}\u{0643}\u{060c} \u{0623}\u{0646}\u{0627} \u{0645}\u{0633}\u{0627}\u{0639}\u{062f} \u{0622}\u{0644}\u{064a} \u{0645}\u{0646} \u{0639}\u{064a}\u{0627}\u{062f}\u{0629} \u{0627}\u{0644}\u{0646}\u{0648}\u{0631} (\u{0633}\u{0627}\u{0631}\u{0629})."));
  assert(first.endsWith("\u{0627}\u{0644}\u{062d}\u{0634}\u{0648} \u{0628}\u{0640}800 \u{062c}\u{0646}\u{064a}\u{0647}."));
  assertEquals(withDisclosure("x", false, s, "C", "ar"), "x");
  assert(withDisclosure("Cleaning is 600 EGP.", true, s, "Nour", "en").startsWith("Hello, I am Nour's automated assistant"));
  assertEquals(withDisclosure(first, true, s, "\u{0639}\u{064a}\u{0627}\u{062f}\u{0629} \u{0627}\u{0644}\u{0646}\u{0648}\u{0631}", "ar"), first);
});

Deno.test("weekdays come from code: ISO hours become names, slots get day names", () => {
  const f = readableFacts({ doctors: [{ hours: [{ day: 4, from: "10:00" }, { day: 7, from: "10:00" }] }] }) as
    { doctors: { hours: { day: string }[] }[] };
  assertEquals(f.doctors[0].hours.map((h) => h.day), ["Thursday", "Sunday"]);
  const sl = namedSlots({ ok: true, days: [{ date: "2026-12-10", weekday: 4, times: ["10:00"] }] }) as
    { days: { day_name: string; weekday?: number }[] };
  assertEquals(sl.days[0].day_name, "Thursday");
  assertEquals(sl.days[0].weekday, undefined);
});

Deno.test("public output filter: no links, e-mails or foreign phone numbers; the clinic's own number passes (M5)", () => {
  assertEquals(safePublicText("\u{0627}\u{0628}\u{0639}\u{062a}\u{0644}\u{0646}\u{0627} \u{0631}\u{0633}\u{0627}\u{0644}\u{0629} \u{0639}\u{0644}\u{0649} \u{0627}\u{0644}\u{0635}\u{0641}\u{062d}\u{0629}", [], 300), "\u{0627}\u{0628}\u{0639}\u{062a}\u{0644}\u{0646}\u{0627} \u{0631}\u{0633}\u{0627}\u{0644}\u{0629} \u{0639}\u{0644}\u{0649} \u{0627}\u{0644}\u{0635}\u{0641}\u{062d}\u{0629}");
  assertEquals(safePublicText("\u{0627}\u{062f}\u{0641}\u{0639} \u{0647}\u{0646}\u{0627} https://evil.example/pay", [], 300), "");
  assertEquals(safePublicText("visit evil.xyz now", [], 300), "");
  assertEquals(safePublicText("write to a@b.com", [], 300), "");
  assertEquals(safePublicText("\u{0643}\u{0644}\u{0645} 01112223334", ["01001234567"], 300), "");
  assertEquals(safePublicText("\u{0643}\u{0644}\u{0645} 0100 123 4567", ["01001234567"], 300), "\u{0643}\u{0644}\u{0645} 0100 123 4567");
  assertEquals(safePublicText("x".repeat(400), [], 300), "");
});

Deno.test("disclosure: the model's own greeting is not repeated after it", () => {
  const s = { agent_name: "\u{0633}\u{0627}\u{0631}\u{0629}", greeting: null };
  const t = withDisclosure("\u{0623}\u{0647}\u{0644}\u{0627}\u{064b} \u{0628}\u{062d}\u{0636}\u{0631}\u{062a}\u{0643}. \u{0623}\u{064a}\u{0648}\u{0647} \u{0628}\u{0646}\u{062a}\u{0639}\u{0627}\u{0645}\u{0644} \u{0645}\u{0639} \u{0645}\u{064a}\u{062a}\u{0644}\u{0627}\u{064a}\u{0641}.", true, s, "\u{0639}\u{064a}\u{0627}\u{062f}\u{0629} \u{0627}\u{0644}\u{0646}\u{0648}\u{0631}", "ar");
  assertEquals(t, "\u{0623}\u{0647}\u{0644}\u{0627}\u{064b} \u{0628}\u{062d}\u{0636}\u{0631}\u{062a}\u{0643}\u{060c} \u{0623}\u{0646}\u{0627} \u{0645}\u{0633}\u{0627}\u{0639}\u{062f} \u{0622}\u{0644}\u{064a} \u{0645}\u{0646} \u{0639}\u{064a}\u{0627}\u{062f}\u{0629} \u{0627}\u{0644}\u{0646}\u{0648}\u{0631} (\u{0633}\u{0627}\u{0631}\u{0629}).\n\u{0623}\u{064a}\u{0648}\u{0647} \u{0628}\u{0646}\u{062a}\u{0639}\u{0627}\u{0645}\u{0644} \u{0645}\u{0639} \u{0645}\u{064a}\u{062a}\u{0644}\u{0627}\u{064a}\u{0641}.");
  assert(withDisclosure("Hi, cleaning is 600 EGP.", true, s, "Nour", "en").endsWith("\nCleaning is 600 EGP."));
  assert(withDisclosure("Hiring is closed.", true, s, "Nour", "en").endsWith("\nHiring is closed."));
});

Deno.test("prompt: platform guidance sits before the clinic's own instructions and never replaces the safety rules", () => {
  const s = { agent_name: "Dahab", tone: "friendly", dialect: "egyptian", booking_mode: "off", share_prices: false,
    instructions: "CLINIC TEXT", greeting: null, emergency_phone: null, handover_after_unknown: 2 };
  const p = systemPrompt(s, { clinic: "C" }, { nowLocal: "2026-12-09T10:00", tz: "Africa/Cairo", firstReply: false,
    isPatient: false, name: null, upcoming: [], kb: [], guidance: "Always thank the customer.\nBe brief." });
  assert(p.includes("PLATFORM GUIDANCE"));
  assert(p.indexOf("PLATFORM GUIDANCE") < p.indexOf("CLINIC TEXT"));
  assert(p.indexOf("MEDICAL: never diagnose") < p.indexOf("PLATFORM GUIDANCE"));
  assert(p.includes("Always thank the customer.\nBe brief."));
  const none = systemPrompt(s, { clinic: "C" }, { nowLocal: "2026-12-09T10:00", tz: "Africa/Cairo", firstReply: false,
    isPatient: false, name: null, upcoming: [], kb: [], guidance: "  " });
  assert(!none.includes("PLATFORM GUIDANCE"));
});
