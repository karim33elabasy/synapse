// staff-sign-in logic (review D item 9), kept apart from Deno.serve so it can be tested with fakes.
//
// Staff sign in with a name (`<name>@staff.synapse.invalid` inside Auth). The function is the door:
//  1. `sign_in_lookup` tells the account, its bcrypt hash, whether its Auth password is peppered, and the wait
//     the throttle imposes (per sign-in name, known or not, so an unknown name answers the same way);
//  2. the password is checked here (bcrypt), never sent to Postgres;
//  3. `sign_in_record` counts the outcome (4th failure 30 s … 10th a 30-minute soft lock + owner task);
//  4. only a right password asks Auth for a session (a failed attempt never reaches Auth, so the clinic's
//     shared IP is not spent on Auth's own rate limit);
//  5. with STAFF_PASSWORD_PEPPER set, the Auth password becomes HMAC(pepper, password) the first time a person
//     signs in here: from then on Auth alone (the public /token endpoint) no longer accepts the typed password.
// `change_password` (the member's own session) stores the new password the same way.

import { isCommonPassword } from "./common_passwords.ts";

export const STAFF_EMAIL_DOMAIN = "staff.synapse.invalid";
const NAME = /^[a-z][a-z0-9.-]{2,31}$/;

export type Lookup = {
  found: boolean;
  member_id: string | null;
  user_id: string | null;
  active: boolean;
  hash: string | null;
  peppered: boolean;
  wait_s: number;
  locked: boolean;
};

export type Recorded = { wait_s: number; locked: boolean; failures: number };

export interface SignInDeps {
  lookup(name: string): Promise<Lookup>;
  record(name: string, ok: boolean, ip: string): Promise<Recorded>;
  /** bcrypt compare; with a null hash compares against a dummy so both answers take the same time. */
  compare(password: string, hash: string | null): Promise<boolean>;
  /** Auth's password grant: the session JSON, or an Auth error code. */
  passwordGrant(email: string, password: string): Promise<{ session?: Record<string, unknown>; error?: string }>;
  setPassword(userId: string, password: string): Promise<boolean>;
  markPeppered(userId: string): Promise<void>;
  /** The user behind a bearer token, or null. */
  userOf(jwt: string): Promise<{ id: string } | null>;
  pepper: string | null;
}

export type Reply = { status: number; body: Record<string, unknown> };

const reply = (status: number, body: Record<string, unknown>): Reply => ({ status, body });

/** The sign-in name from what the app sends: a name, or the internal address. */
export function signInName(input: unknown): string | null {
  if (typeof input !== "string") return null;
  let s = input.trim().toLowerCase();
  const suffix = `@${STAFF_EMAIL_DOMAIN}`;
  if (s.endsWith(suffix)) s = s.slice(0, -suffix.length);
  return NAME.test(s) ? s : null;
}

/** HMAC-SHA256(pepper, password), base64url without padding: 43 characters, always under bcrypt's 72 bytes. */
export async function pepperPassword(pepper: string, password: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(pepper),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(password)));
  let bin = "";
  for (const b of mac) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

const throttled = (r: { wait_s: number; locked: boolean }) =>
  reply(429, { code: "sign_in_throttled", retry_after_s: r.wait_s, locked: r.locked });

export async function signIn(deps: SignInDeps, body: Record<string, unknown>, ip: string): Promise<Reply> {
  const name = signInName(body.sign_in_name ?? body.email);
  const password = typeof body.password === "string" ? body.password : "";
  if (!name || password.length < 1 || password.length > 72) return reply(400, { code: "invalid_input" });

  const acct = await deps.lookup(name);
  if (acct.wait_s > 0) return throttled(acct);

  // Which Auth password matches: the peppered one (when the secret is set) or the typed one.
  const peppered = deps.pepper ? await pepperPassword(deps.pepper, password) : null;
  let matched: string | null = null;
  if (acct.found && acct.hash) {
    if (peppered && acct.peppered && (await deps.compare(peppered, acct.hash))) matched = peppered;
    else if (await deps.compare(password, acct.hash)) matched = password;
    else if (peppered && !acct.peppered && (await deps.compare(peppered, acct.hash))) matched = peppered;
  } else {
    await deps.compare(password, null);
  }

  const rec = await deps.record(name, matched !== null, ip);
  if (matched === null) {
    if (rec.locked) return throttled(rec);
    return reply(401, { code: "wrong_credentials", retry_after_s: rec.wait_s });
  }
  if (!acct.active) return reply(403, { code: "account_disabled" });

  const email = `${name}@${STAFF_EMAIL_DOMAIN}`;
  const granted = await deps.passwordGrant(email, matched);
  if (!granted.session) {
    if (granted.error === "user_banned") return reply(403, { code: "account_disabled" });
    return reply(500, { code: "server_error" });
  }
  // First sign-in here since the secret was set: Auth keeps the peppered password from now on.
  if (peppered && matched !== peppered && acct.user_id) {
    if (await deps.setPassword(acct.user_id, peppered)) await deps.markPeppered(acct.user_id);
  } else if (peppered && matched === peppered && !acct.peppered && acct.user_id) {
    await deps.markPeppered(acct.user_id);
  }
  return reply(200, { session: granted.session });
}

export async function changePassword(
  deps: SignInDeps,
  body: Record<string, unknown>,
  authorization: string | null,
): Promise<Reply> {
  const jwt = authorization?.startsWith("Bearer ") ? authorization.slice(7) : "";
  const user = jwt ? await deps.userOf(jwt) : null;
  if (!user) return reply(401, { code: "not_allowed" });
  const next = typeof body.new_password === "string" ? body.new_password : "";
  if (next.length < 8 || next.length > 72) return reply(400, { code: "invalid_input" });
  if (isCommonPassword(next)) return reply(400, { code: "password_leaked" });
  const stored = deps.pepper ? await pepperPassword(deps.pepper, next) : next;
  if (!(await deps.setPassword(user.id, stored))) return reply(500, { code: "server_error" });
  if (deps.pepper) await deps.markPeppered(user.id);
  return reply(200, { ok: true });
}

export async function handle(
  deps: SignInDeps,
  body: Record<string, unknown>,
  ip: string,
  authorization: string | null,
): Promise<Reply> {
  switch (body.action ?? "sign_in") {
    case "sign_in":
      return await signIn(deps, body, ip);
    case "change_password":
      return await changePassword(deps, body, authorization);
    default:
      return reply(400, { code: "invalid_input" });
  }
}
