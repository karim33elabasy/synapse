// specs/024 T046 (SC-011): no event sent to Meta from a page holds a word of the health-terms list. Run with
// `deno test supabase/functions/_shared/health_terms_test.ts`. Checks the list itself and the sender's last gate
// (`cleanEvent`): a website event keeps only the generic name, the site's origin and hashed / opaque user data, and is
// dropped when anything Meta reads as text holds a health word.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { healthWord, healthWordIn } from "./health_terms.ts";
import { cleanEvent } from "./meta_ads.ts";

const HEX = "a".repeat(64);

function web(over: Record<string, unknown> = {}) {
  return {
    event_name: "Contact",
    event_time: 1764547200,
    event_id: "0b6f3c1e-1111-4a1a-8a1a-111111111111",
    action_source: "website",
    event_source_url: "https://elmagd.bondxtech.com/",
    user_data: { ph: [HEX], external_id: [HEX], country: [HEX], fbc: "fb.1.1764547200000.IwAR-test", client_ip_address: "1.2.3.4" },
    custom_data: { content_name: "Teeth whitening", value: 500, currency: "EGP" },
    ...over,
  };
}

Deno.test("health words: whole Latin words, Arabic anywhere, nothing in neutral codes", () => {
  assertEquals(healthWord("teeth-whitening-dec"), "teeth");
  assertEquals(healthWord("Dr_Ahmed"), "dr");
  assertEquals(healthWord("عرض تبييض الأسنان"), "أسنان");
  assertEquals(healthWord("offer-dec"), null);
  assertEquals(healthWord("drive"), null); // a word inside a longer one does not match
  assertEquals(healthWord("k3m9xq"), null);
  assertEquals(healthWord(HEX), null);
  assertEquals(healthWordIn({ a: ["ok", { b: "laser hair" }] }), "laser");
});

Deno.test("cleanEvent: a website event keeps the generic name, the origin and hashed data only", async () => {
  const c = await cleanEvent(web());
  assert(c);
  assertEquals(c.action_source, "website");
  assertEquals(c.event_source_url, "https://elmagd.bondxtech.com/");
  assertEquals(c.custom_data, undefined, "no value, no content name from a page");
  assertEquals(Object.keys(c.user_data as Record<string, unknown>).sort(), ["country", "external_id", "fbc", "ph"]);
  assertEquals(healthWordIn(c), null);
});

Deno.test("cleanEvent: a page path, a health word in the URL or the name drops the event", async () => {
  assertEquals(await cleanEvent(web({ event_source_url: "https://elmagd.bondxtech.com/teeth-whitening/" })), null);
  assertEquals(await cleanEvent(web({ event_source_url: "https://dental-care.bondxtech.com/" })), null);
  assertEquals(await cleanEvent(web({ event_name: "Botox" })), null);
});

Deno.test("cleanEvent: 018 / 023 events keep their shape (no event_source_url outside website events)", async () => {
  const c = await cleanEvent({ ...web(), action_source: "physical_store", custom_data: { currency: "EGP", value: 500 } });
  assert(c);
  assertEquals(c.event_source_url, undefined);
  assertEquals(c.custom_data, { currency: "EGP", value: 500 });
});
