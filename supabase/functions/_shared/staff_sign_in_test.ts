// deno test supabase/functions/_shared/staff_sign_in_test.ts
import { assertEquals, assertNotEquals } from "jsr:@std/assert@1";
import { handle, type Lookup, pepperPassword, type SignInDeps, signInName } from "./staff_sign_in.ts";

type Fake = SignInDeps & { recorded: boolean[]; grants: string[]; sets: string[]; marked: string[] };

// A tiny stand-in for bcrypt: a "hash" is "h:" + password.
function fake(over: Partial<Lookup> = {}, pepper: string | null = null): Fake {
  let failures = 0;
  const f: Fake = {
    recorded: [],
    grants: [],
    sets: [],
    marked: [],
    pepper,
    lookup: () =>
      Promise.resolve({
        found: true, member_id: "m1", user_id: "u1", active: true, hash: "h:secret-pass", peppered: false,
        wait_s: 0, locked: false, ...over,
      }),
    record: (_n, ok) => {
      f.recorded.push(ok);
      failures = ok ? 0 : failures + 1;
      return Promise.resolve({ wait_s: failures >= 4 ? 30 : 0, locked: failures >= 10, failures });
    },
    compare: (p, h) => Promise.resolve(h !== null && h === `h:${p}`),
    passwordGrant: (_e, p) => {
      f.grants.push(p);
      return Promise.resolve({ session: { access_token: "a", refresh_token: "r" } });
    },
    setPassword: (_u, p) => {
      f.sets.push(p);
      return Promise.resolve(true);
    },
    markPeppered: (u) => {
      f.marked.push(u);
      return Promise.resolve();
    },
    userOf: (jwt) => Promise.resolve(jwt === "good" ? { id: "u1" } : null),
  };
  return f;
}

Deno.test("names: a name or the internal address, lower-cased; junk refused", () => {
  assertEquals(signInName(" Mona "), "mona");
  assertEquals(signInName("mona@staff.synapse.invalid"), "mona");
  assertEquals(signInName("x"), null);
  assertEquals(signInName("مني"), null);
  assertEquals(signInName(42), null);
});

Deno.test("the pepper gives a stable 43-character password", async () => {
  const a = await pepperPassword("p".repeat(32), "secret-pass");
  assertEquals(a.length, 43);
  assertEquals(a, await pepperPassword("p".repeat(32), "secret-pass"));
  assertNotEquals(a, await pepperPassword("q".repeat(32), "secret-pass"));
});

Deno.test("a right password: counted as right, then Auth gives the session", async () => {
  const f = fake();
  const r = await handle(f, { sign_in_name: "mona", password: "secret-pass" }, "1.1.1.1", null);
  assertEquals(r.status, 200);
  assertEquals(f.recorded, [true]);
  assertEquals(f.grants, ["secret-pass"]);
});

Deno.test("a wrong password never reaches Auth and says nothing about the name", async () => {
  const f = fake();
  const wrong = await handle(f, { sign_in_name: "mona", password: "nope" }, "", null);
  const unknown = await handle(fake({ found: false, hash: null }), { sign_in_name: "nobody", password: "x" }, "", null);
  assertEquals(wrong, { status: 401, body: { code: "wrong_credentials", retry_after_s: 0 } });
  assertEquals(unknown.body.code, "wrong_credentials");
  assertEquals(f.grants, []);
});

Deno.test("while the account waits nothing is checked", async () => {
  const f = fake({ wait_s: 120 });
  const r = await handle(f, { sign_in_name: "mona", password: "secret-pass" }, "", null);
  assertEquals(r, { status: 429, body: { code: "sign_in_throttled", retry_after_s: 120, locked: false } });
  assertEquals(f.recorded, []);
});

Deno.test("the tenth failure answers locked", async () => {
  const f = fake();
  let last = await handle(f, { sign_in_name: "mona", password: "bad" }, "", null);
  for (let i = 0; i < 9; i++) last = await handle(f, { sign_in_name: "mona", password: "bad" }, "", null);
  assertEquals(last.status, 429);
  assertEquals(last.body.locked, true);
});

Deno.test("a disabled account with the right password is told so, without a session", async () => {
  const f = fake({ active: false });
  const r = await handle(f, { sign_in_name: "mona", password: "secret-pass" }, "", null);
  assertEquals(r.body.code, "account_disabled");
  assertEquals(f.grants, []);
});

Deno.test("with the pepper set the first sign-in stores the peppered password; the next uses it", async () => {
  const pepper = "p".repeat(32);
  const f = fake({}, pepper);
  await handle(f, { sign_in_name: "mona", password: "secret-pass" }, "", null);
  const p = await pepperPassword(pepper, "secret-pass");
  assertEquals(f.sets, [p]);
  assertEquals(f.marked, ["u1"]);
  const g = fake({ peppered: true, hash: `h:${p}` }, pepper);
  const r = await handle(g, { sign_in_name: "mona", password: "secret-pass" }, "", null);
  assertEquals(r.status, 200);
  assertEquals(g.grants, [p]);
  assertEquals(g.sets, []);
});

Deno.test("change_password needs the member's own session and stores the peppered password", async () => {
  const pepper = "p".repeat(32);
  const f = fake({}, pepper);
  assertEquals((await handle(f, { action: "change_password", new_password: "brand-new-1" }, "", null)).status, 401);
  assertEquals((await handle(f, { action: "change_password", new_password: "short" }, "", "Bearer good")).status, 400);
  const ok = await handle(f, { action: "change_password", new_password: "brand-new-1" }, "", "Bearer good");
  assertEquals(ok.status, 200);
  assertEquals(f.sets, [await pepperPassword(pepper, "brand-new-1")]);
});

Deno.test("change_password refuses a very common password", async () => {
  const f = fake({}, null);
  const r = await handle(f, { action: "change_password", new_password: "Password123" }, "", "Bearer good");
  assertEquals(r.status, 400);
  assertEquals(r.body.code, "password_leaked");
  assertEquals(f.sets, []);
});
