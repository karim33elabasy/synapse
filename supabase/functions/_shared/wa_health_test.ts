// deno test supabase/functions/_shared/wa_health_test.ts
import { assertEquals } from "jsr:@std/assert@1";
import { type FetchLike, healthCode, readHealth } from "./wa_health.ts";

const answer = (status: number, body: unknown): Response =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

Deno.test("reads quality, the portfolio limit and throughput", async () => {
  const urls: string[] = [];
  const f: FetchLike = (url) => {
    urls.push(url);
    return Promise.resolve(answer(200, {
      quality_rating: "YELLOW", whatsapp_business_manager_messaging_limit: "TIER_2K", messaging_limit_tier: "TIER_1K",
      throughput: { level: "STANDARD" }, status: "CONNECTED", name_status: "APPROVED", display_phone_number: "+20 100",
    }));
  };
  const r = await readHealth(f, "v26.0", "900000000000195", "test-token");
  assertEquals(r, { quality_raw: "YELLOW", limit_tier: "TIER_2K", throughput: "STANDARD", status: "CONNECTED",
    name_status: "APPROVED", display_phone: "+20 100" });
  assertEquals(urls.length, 1);
  assertEquals(urls[0].includes("test-token"), false);
});

Deno.test("asks again without the portfolio field when Meta does not know it", async () => {
  let n = 0;
  const f: FetchLike = () => {
    n++;
    return Promise.resolve(n === 1 ? answer(400, { error: { code: 100 } })
      : answer(200, { quality_rating: "GREEN", messaging_limit_tier: "TIER_1K" }));
  };
  const r = await readHealth(f, "v26.0", "900000000000195", "test-token");
  assertEquals(n, 2);
  assertEquals((r as { limit_tier: string }).limit_tier, "TIER_1K");
});

Deno.test("an expired token is token_expired; other errors keep Meta's code", () => {
  assertEquals(healthCode({ error: { code: 190 } }, 401), "token_expired");
  assertEquals(healthCode({ error: { code: 102 } }, 401), "token_expired");
  assertEquals(healthCode({ error: { code: 131000 } }, 500), "meta_131000");
  assertEquals(healthCode({}, 503), "http_503");
});
