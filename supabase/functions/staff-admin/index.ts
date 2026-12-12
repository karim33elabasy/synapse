// staff-admin: the only place that holds the Auth admin key (constitution IV, research R19).
// It verifies the caller's token, resolves who they are, then calls one SQL function with the
// service role. Errors are returned as { "code": "<code>" } only, never a stack trace or message.
// Actions: create_clinic, create_member, reset_password, set_active, set_role, set_gender, set_doctor, set_assists_doctor.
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
// Auth refuses a password found in known leaks (leaked-password protection) with code weak_password.
const isWeakPassword = (e: unknown) => (e as { code?: string } | null)?.code === "weak_password";

type Branch = { name: string; code: string };

import { withCors } from "../_shared/cors.ts";
import { isCommonPassword } from "../_shared/common_passwords.ts";

Deno.serve(withCors(async (req: Request) => {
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
      case "create_member":
      case "reset_password":
      case "set_active":
      case "set_role":
      case "set_gender":
      case "set_doctor":
      case "set_assists_doctor":
        return await memberAction(String(body.action), userData.user.id, admin, body);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
}));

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
    if (isWeakPassword(created.error)) return fail(400, "password_leaked");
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

const ROLE_KEY = /^[a-z_]{2,32}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// The error codes the SQL functions raise (as the exception message) pass straight through.
const KNOWN_CODES = new Set([
  "not_allowed",
  "sign_in_name_taken",
  "reason_required",
  "last_owner",
  "member_not_found",
  "role_not_found",
  "doctor_already_linked",
  "invalid_input",
]);

function sqlError(message: string | undefined): Response {
  const code = (message ?? "").trim();
  if (KNOWN_CODES.has(code)) {
    return fail(code === "not_allowed" ? 403 : code === "sign_in_name_taken" ? 409 : 400, code);
  }
  return fail(500, "server_error");
}

async function memberAction(
  action: string,
  callerUserId: string,
  admin: ReturnType<typeof createClient>,
  body: Record<string, unknown>,
): Promise<Response> {
  const orgId = typeof body.org_id === "string" ? body.org_id : "";
  if (!UUID.test(orgId)) return fail(400, "invalid_input");

  // The calling member, found from the verified token (never from the request body).
  const { data: me } = await admin
    .from("members")
    .select("id")
    .eq("user_id", callerUserId)
    .eq("org_id", orgId)
    .eq("is_active", true)
    .maybeSingle();
  if (!me) return fail(403, "not_allowed");
  const callerMemberId = me.id as string;

  // Refuse early (before any Auth change) when the caller lacks the permission.
  const guard = await admin.rpc("staff_assert_manager", {
    p_org_id: orgId,
    p_caller_member_id: callerMemberId,
  });
  if (guard.error) return sqlError(guard.error.message);

  const memberId = typeof body.member_id === "string" ? body.member_id : "";
  if (action !== "create_member" && !UUID.test(memberId)) return fail(400, "invalid_input");

  // Optional on create and set_gender; null clears it. Only the two values the app knows.
  const gender = body.gender === "male" || body.gender === "female" ? body.gender : null;
  if (body.gender !== undefined && body.gender !== null && gender === null) {
    return fail(400, "invalid_input");
  }
  if (action === "set_gender" && body.gender === undefined) return fail(400, "invalid_input");

  if (action === "create_member") {
    const displayName = typeof body.display_name === "string" ? body.display_name.trim() : "";
    const signInName = typeof body.sign_in_name === "string" ? body.sign_in_name.trim().toLowerCase() : "";
    const password = typeof body.password === "string" ? body.password : "";
    const roleKey = typeof body.role_key === "string" ? body.role_key : "";
    if (displayName.length < 2 || displayName.length > 60 || !ROLE_KEY.test(roleKey)) {
      return fail(400, "invalid_input");
    }
    if (!SIGN_IN_NAME.test(signInName)) return fail(400, "sign_in_name_invalid");
    if (password.length < 8 || password.length > 72 || password === signInName) {
      return fail(400, "password_invalid");
    }
    if (isCommonPassword(password)) return fail(400, "password_leaked");
    const { data: taken } = await admin.from("members").select("id").eq("sign_in_name", signInName).maybeSingle();
    if (taken) return fail(409, "sign_in_name_taken");

    const created = await admin.auth.admin.createUser({
      email: `${signInName}@${STAFF_EMAIL_DOMAIN}`,
      password,
      email_confirm: true,
    });
    if (created.error || !created.data.user) {
      if (isWeakPassword(created.error)) return fail(400, "password_leaked");
      const already = (created.error?.message ?? "").toLowerCase().includes("already");
      return already ? fail(409, "sign_in_name_taken") : fail(500, "server_error");
    }
    const { data: id, error } = await admin.rpc("staff_create_member", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_user_id: created.data.user.id,
      p_display_name: displayName,
      p_sign_in_name: signInName,
      p_role_key: roleKey,
    });
    if (error) {
      await admin.auth.admin.deleteUser(created.data.user.id);
      return sqlError(error.message);
    }
    if (gender !== null) {
      const set = await admin.rpc("staff_set_gender", {
        p_org_id: orgId,
        p_caller_member_id: callerMemberId,
        p_member_id: id,
        p_gender: gender,
      });
      if (set.error) return sqlError(set.error.message);
    }
    return json(200, { member_id: id });
  }

  // The member's Auth user, for password and ban changes.
  const { data: target } = await admin
    .from("members")
    .select("user_id")
    .eq("id", memberId)
    .eq("org_id", orgId)
    .maybeSingle();
  if (!target) return fail(404, "member_not_found");
  const targetUser = target.user_id as string;

  if (action === "reset_password") {
    const temporary = typeof body.temporary_password === "string" ? body.temporary_password : "";
    if (temporary.length < 8 || temporary.length > 72) return fail(400, "password_invalid");
    if (isCommonPassword(temporary)) return fail(400, "password_leaked");
    const flags = await admin.rpc("staff_reset_password_flags", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_member_id: memberId,
    });
    if (flags.error) return sqlError(flags.error.message);
    const updated = await admin.auth.admin.updateUserById(targetUser, { password: temporary });
    if (updated.error) return isWeakPassword(updated.error) ? fail(400, "password_leaked") : fail(500, "server_error");
    return json(200, {});
  }

  if (action === "set_gender") {
    const changed = await admin.rpc("staff_set_gender", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_member_id: memberId,
      p_gender: gender,
    });
    if (changed.error) return sqlError(changed.error.message);
    return json(200, {});
  }

  if (action === "set_doctor") {
    // Null unlinks. The doctor must belong to this clinic and to no other member.
    const doctorId = body.doctor_id === null || body.doctor_id === undefined ? null : String(body.doctor_id);
    if (doctorId !== null && !UUID.test(doctorId)) return fail(400, "invalid_input");
    const linked = await admin.rpc("staff_set_doctor", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_member_id: memberId,
      p_doctor_id: doctorId,
    });
    if (linked.error) return sqlError(linked.error.message);
    return json(200, {});
  }

  if (action === "set_assists_doctor") {
    // The doctor an assistant works with (specs/031 W-06). Null clears it; several assistants may share a doctor.
    const doctorId = body.doctor_id === null || body.doctor_id === undefined ? null : String(body.doctor_id);
    if (doctorId !== null && !UUID.test(doctorId)) return fail(400, "invalid_input");
    const assisted = await admin.rpc("staff_set_assists_doctor", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_member_id: memberId,
      p_doctor_id: doctorId,
    });
    if (assisted.error) return sqlError(assisted.error.message);
    return json(200, {});
  }

  if (action === "set_active") {
    const isActive = body.is_active === true;
    const reason = typeof body.reason === "string" ? body.reason : null;
    // Rules first (reason, last Owner): nothing changes in Auth when the rule refuses.
    const changed = await admin.rpc("staff_set_active", {
      p_org_id: orgId,
      p_caller_member_id: callerMemberId,
      p_member_id: memberId,
      p_is_active: isActive,
      p_reason: reason,
    });
    if (changed.error) return sqlError(changed.error.message);
    const banned = await admin.auth.admin.updateUserById(targetUser, {
      ban_duration: isActive ? "none" : "876000h",
    });
    if (banned.error) return fail(500, "server_error");
    return json(200, {});
  }

  // set_role
  const roleKey = typeof body.role_key === "string" ? body.role_key : "";
  if (!ROLE_KEY.test(roleKey)) return fail(400, "invalid_input");
  const changed = await admin.rpc("staff_set_role", {
    p_org_id: orgId,
    p_caller_member_id: callerMemberId,
    p_member_id: memberId,
    p_role_key: roleKey,
  });
  if (changed.error) return sqlError(changed.error.message);
  return json(200, {});
}
