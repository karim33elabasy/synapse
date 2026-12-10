// staff-sign-in: the only door for staff password sign-in (review D item 9). Per-account progressive waits and a
// soft lock the owner can lift, checked before Auth is asked; see ../_shared/staff_sign_in.ts.
// Deployed with verify_jwt off: the caller has no session yet (change_password checks the bearer itself).
// Errors are { "code": "<code>" } (+ retry_after_s, locked). Secret (optional): STAFF_PASSWORD_PEPPER.
import { createClient } from "npm:@supabase/supabase-js@2";
import bcrypt from "npm:bcryptjs@2.4.3";
import { handle, type Lookup, type Recorded, type SignInDeps } from "../_shared/staff_sign_in.ts";

// Compared against when the name is unknown, so both answers take the same time.
const DUMMY_HASH = bcrypt.hashSync("not-a-password", 10);

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

import { withCors } from "../_shared/cors.ts";

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return json(405, { code: "method_not_allowed" });
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const pepper = Deno.env.get("STAFF_PASSWORD_PEPPER") ?? null;
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return json(400, { code: "invalid_input" });
    }
    const opts = { auth: { persistSession: false, autoRefreshToken: false } };
    let weakPassword = false;
    const admin = createClient(url, serviceKey, opts);
    const deps: SignInDeps = {
      pepper: pepper && pepper.length >= 32 ? pepper : null,
      async lookup(name) {
        const { data, error } = await admin.rpc("sign_in_lookup", { p_name: name });
        if (error) throw new Error("lookup");
        return data as Lookup;
      },
      async record(name, ok, ip) {
        const { data, error } = await admin.rpc("sign_in_record", { p_name: name, p_ok: ok, p_ip: ip });
        if (error) throw new Error("record");
        return data as Recorded;
      },
      compare: (password, hash) => bcrypt.compare(password, hash ?? DUMMY_HASH).then((ok: boolean) => hash !== null && ok),
      async passwordGrant(email, password) {
        const anon = createClient(url, anonKey, opts);
        const r = await anon.auth.signInWithPassword({ email, password });
        if (r.error || !r.data.session) return { error: (r.error as { code?: string } | null)?.code ?? "auth_error" };
        return { session: r.data.session as unknown as Record<string, unknown> };
      },
      async setPassword(userId, password) {
        const r = await admin.auth.admin.updateUserById(userId, { password });
        // Leaked-password protection: Auth refuses a password found in known leaks (weak_password).
        if (r.error && (r.error as { code?: string }).code === "weak_password") weakPassword = true;
        return !r.error;
      },
      async markPeppered(userId) {
        await admin.rpc("sign_in_peppered", { p_user: userId });
      },
      async userOf(jwt) {
        const r = await admin.auth.getUser(jwt);
        return r.data.user ? { id: r.data.user.id } : null;
      },
    };
    const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim().slice(0, 64);
    const r = await handle(deps, body, ip, req.headers.get("authorization"));
    if (weakPassword && r.status === 500) return json(400, { code: "password_leaked" });
    return json(r.status, r.body);
  } catch (_) {
    return json(500, { code: "server_error" });
  }
}));
