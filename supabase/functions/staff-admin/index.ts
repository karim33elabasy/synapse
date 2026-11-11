// staff-admin: the only place that holds the Auth admin key (constitution IV, research R19).
// It verifies the caller's token, resolves who they are, then calls one SQL function with the
// service role. Errors are returned as { "code": "<code>" } only, never a stack trace or message.
// Actions: create_clinic (this task). Member actions are added in slice 002 US8.
import { createClient } from "npm:@supabase/supabase-js@2";

// Internal address for sign-in names (research R2). Change here and in
// lib/core/auth/data/auth_constants.dart together if GoTrue refuses the domain.
const STAFF_EMAIL_DOMAIN = "staff.synapse.invalid";
const SIGN_IN_NAME = /^[a-z][a-z0-9.-]{2,31}$/;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });

const fail = (status: number, code: string) => json(status, { code });

type Branch = { name: string; code: string };

Deno.serve(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");

    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const authHeader = req.headers.get("Authorization") ?? "";

    // The caller, with their own token: every check below runs as them.
    const caller = createClient(url, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await caller.auth.getUser();
    if (userError || !userData.user) return fail(401, "not_allowed");

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }

    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    switch (body.action) {
      case "create_clinic":
        return await createClinic(caller, admin, body);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
});

async function createClinic(
  caller: ReturnType<typeof createClient>,
  admin: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const { data: isAdmin } = await caller.rpc("is_platform_admin");
  if (isAdmin !== true) return fail(403, "not_allowed");

  const name = typeof body.name === "string" ? body.name.trim() : "";
  const branches = Array.isArray(body.branches) ? (body.branches as Branch[]) : [];
  const owner = (body.owner ?? {}) as Record<string, unknown>;
  const displayName = typeof owner.display_name === "string" ? owner.display_name.trim() : "";
  const signInName = typeof owner.sign_in_name === "string" ? owner.sign_in_name.trim().toLowerCase() : "";
  const password = typeof owner.password === "string" ? owner.password : "";

  if (name.length < 2 || name.length > 80 || branches.length < 1 || displayName.length < 2) {
    return fail(400, "invalid_input");
  }
  if (!SIGN_IN_NAME.test(signInName)) return fail(400, "sign_in_name_invalid");
  if (password.length < 8 || password.length > 72 || password === signInName) {
    return fail(400, "password_invalid");
  }

  const { data: taken } = await admin
    .from("members")
    .select("id")
    .eq("sign_in_name", signInName)
    .maybeSingle();
  if (taken) return fail(409, "sign_in_name_taken");

  const created = await admin.auth.admin.createUser({
    email: `${signInName}@${STAFF_EMAIL_DOMAIN}`,
    password,
    email_confirm: true,
  });
  if (created.error || !created.data.user) {
    const already = (created.error?.message ?? "").toLowerCase().includes("already");
    return already ? fail(409, "sign_in_name_taken") : fail(500, "server_error");
  }
  const userId = created.data.user.id;

  const { data: orgId, error } = await admin.rpc("create_clinic", {
    p_name: name,
    p_branches: branches,
    p_owner_user_id: userId,
    p_owner_display_name: displayName,
    p_owner_sign_in_name: signInName,
  });
  if (error) {
    // Nothing is left half-made: remove the Auth user created above.
    await admin.auth.admin.deleteUser(userId);
    return fail(400, "invalid_input");
  }
  return json(200, { org_id: orgId });
}
