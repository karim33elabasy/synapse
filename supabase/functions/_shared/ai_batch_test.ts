// Tests of the AI rating batch (specs/017 T052): run with `deno test supabase/functions/_shared/`.
// What leaves for the AI is cleaned (names, phones in Arabic and Western digits, links, e-mails, media; messages
// cut to 400 characters); a result with an unknown id, a value outside its list or a score of 101 is refused; a
// missing result goes back to the queue; a bad answer is retried, then the batch is split.
import { assert, assertEquals, assertFalse } from "jsr:@std/assert@1";
import {
  type CallResult,
  checkResults,
  type ClaimedItem,
  cleanItems,
  cleanText,
  CONCERNS,
  MAX_MESSAGE_CHARS,
  namesRegex,
  rateBatch,
  responseSchema,
  type Service,
  WORD_LINK,
  WORD_NAME,
  WORD_PHONE,
  westernDigits,
} from "./ai_batch.ts";

const services: Service[] = [
  { key: "s1", id: "11111111-1111-4111-8111-111111111111", name: "زراعة أسنان", department: "الأسنان" },
  { key: "s2", id: "22222222-2222-4222-8222-222222222222", name: "تقويم", department: "الأسنان" },
];

const good = (id: string, extra: Record<string, unknown> = {}) => ({
  id,
  grade: "hot",
  score: 80,
  service: "s1",
  concerns: ["price"],
  confidence: "high",
  reason: "سأل عن السعر وطلب موعد",
  ...extra,
});

Deno.test("names are replaced, whole words only, with Arabic letter variants", () => {
  const re = namesRegex(["أحمد سامي", "د. منى", "Sara Ali"]);
  assertEquals(cleanText("أنا احمد وعايز أكلم منى", "text", re), `أنا ${WORD_NAME} وعايز أكلم ${WORD_NAME}`);
  assertEquals(cleanText("Hi, Sara here", "text", re), `Hi, ${WORD_NAME} here`);
  // A name inside a longer word is left alone; titles alone are never names.
  assertEquals(cleanText("الأحمدي دكتور", "text", re), "الأحمدي دكتور");
});

Deno.test("phones in Western and Arabic digits are replaced; prices are kept", () => {
  assertEquals(cleanText("رقمي 01012345678", "text", null), `رقمي ${WORD_PHONE}`);
  assertEquals(cleanText("كلمني على ٠١٠١٢٣٤٥٦٧٨", "text", null), `كلمني على ${WORD_PHONE}`);
  assertEquals(cleanText("+20 100 123 4567 please", "text", null), `${WORD_PHONE} please`);
  assertEquals(cleanText("السعر ١٥٠٠٠ جنيه", "text", null), "السعر 15000 جنيه");
  assertEquals(westernDigits("٠١٢۳"), "0123");
});

Deno.test("links and e-mails are replaced", () => {
  assertEquals(cleanText("شوف https://example.com/x?y=1 و www.clinic.eg", "text", null),
    `شوف ${WORD_LINK} و ${WORD_LINK}`);
  assertEquals(cleanText("wa.me/201000000 or me@mail.com", "text", null), `${WORD_LINK} or ${WORD_LINK}`);
});

Deno.test("media become a word, and a caption is cleaned after it", () => {
  assertEquals(cleanText("", "image", null), "[صورة]");
  assertEquals(cleanText("", "audio", null), "[رسالة صوتية]");
  assertEquals(cleanText("", "document", null), "[ملف]");
  assertEquals(cleanText("صورة الأشعة 01012345678", "image", null), `[صورة] صورة الأشعة ${WORD_PHONE}`);
});

Deno.test("each message is cut to 400 characters", () => {
  const long = "ا".repeat(1000);
  assertEquals([...cleanText(long, "text", null)].length, MAX_MESSAGE_CHARS);
});

Deno.test("a batch leaves with labels only, directions and the previous reason cleaned", () => {
  const items: ClaimedItem[] = [{
    label: "c1",
    conversation_id: "33333333-3333-4333-8333-333333333333",
    upto_at: null,
    previous: "سأل أحمد عن السعر",
    msgs: [["in", "أنا أحمد", "text"], ["out", "أهلا", "text"], ["weird", "x", "text"]],
  }];
  const out = cleanItems(items, ["أحمد"]);
  assertEquals(out[0].id, "c1");
  assertEquals(out[0].previous, `سأل ${WORD_NAME} عن السعر`);
  assertEquals(out[0].msgs, [["in", `أنا ${WORD_NAME}`], ["out", "أهلا"], ["out", "x"]]);
  assertFalse(JSON.stringify(out).includes("33333333"));
});

Deno.test("the schema holds the lists as enums", () => {
  const s = JSON.stringify(responseSchema(["c1", "c2"], services));
  assert(s.includes('"enum":["c1","c2"]'));
  assert(s.includes('"enum":["s1","s2","general_checkup","unclear"]'));
  assert(s.includes('"maximum":100'));
});

Deno.test("good results are kept and mapped back to the catalogue item and the concern bits", () => {
  const r = checkResults([good("c1"), good("c2", { service: "general_checkup", concerns: ["fear", "length"] })],
    ["c1", "c2"], services);
  assertEquals(r.back, []);
  assertEquals(r.ok.get("c1")?.item_id, services[0].id);
  assertEquals(r.ok.get("c1")?.service_key, "item");
  assertEquals(r.ok.get("c2")?.service_key, "general_checkup");
  assertEquals(r.ok.get("c2")?.item_id, null);
  assertEquals(r.ok.get("c2")?.concerns, CONCERNS.fear | CONCERNS.length);
});

Deno.test("an unknown id, a value outside a list or a score of 101 is refused", () => {
  const r = checkResults([
    good("c9"), // not in the batch
    good("c1", { score: 101 }),
    good("c2", { grade: "boiling" }),
    good("c3", { service: "s99" }),
    good("c4", { concerns: ["money"] }),
    good("c5", { reason: "x".repeat(201) }),
    good("c6", { score: 50.5 }),
  ], ["c1", "c2", "c3", "c4", "c5", "c6"], services);
  assertEquals(r.ok.size, 0);
  assertEquals(r.back, ["c1", "c2", "c3", "c4", "c5", "c6"]);
});

Deno.test("a missing result goes back to the queue; a doubled one is not trusted", () => {
  const r = checkResults([good("c1"), good("c3"), good("c3", { grade: "cold" })], ["c1", "c2", "c3"], services);
  assertEquals([...r.ok.keys()], ["c1"]);
  assertEquals(r.back, ["c2", "c3"]);
});

Deno.test("bad JSON is retried once, then the batch is split in two", async () => {
  const items = cleanItems([1, 2, 3, 4].map((n) => ({
    label: `c${n}`, conversation_id: `id${n}`, upto_at: null, previous: null, msgs: [["in", "hi", "text"]],
  })), []);
  const sizes: number[] = [];
  const call = (part: typeof items): Promise<CallResult> => {
    sizes.push(part.length);
    const text = part.length > 2 ? "not json" : JSON.stringify({ results: part.map((p) => good(p.id)) });
    return Promise.resolve({ ok: true, text, tokensIn: 10, tokensOut: 5 });
  };
  const out = await rateBatch(items, services, call);
  assertEquals(sizes, [4, 4, 2, 2]);
  assertEquals(out.ok.size, 4);
  assertEquals(out.back, []);
  assertEquals(out.requests, 4);
});

Deno.test("HTTP 429 stops the batch and sends every conversation back", async () => {
  const items = cleanItems([{ label: "c1", conversation_id: "a", upto_at: null, previous: null, msgs: [] },
    { label: "c2", conversation_id: "b", upto_at: null, previous: null, msgs: [] }], []);
  const out = await rateBatch(items, services, () => Promise.resolve({ ok: false, status: 429 }));
  assertEquals(out.failedStatus, 429);
  assertEquals(out.back, ["c1", "c2"]);
  assertEquals(out.ok.size, 0);
});
