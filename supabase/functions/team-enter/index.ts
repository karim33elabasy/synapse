// team-enter: the app's quiet "Synapse team" sign-in (specs/016 US7). A Synapse admin types their e-mail and
// passcode (no session yet), sees the clinics, and enters one as that clinic's hidden "Synapse team" member.
// Five wrong passcodes lock the admin for 15 minutes. The session returned is kept in the app's memory only.
// Deployed with --no-verify-jwt: the caller has no session. Errors are { "code": "<code>" } only.
// Actions: list_clinics, enter_clinic.
import { createClient } from "npm:@supabase/supabase-js@2";
import bcrypt from "npm:bcryptjs@2.4.3";

const STAFF_EMAIL_DOMAIN = "staff.synapse.invalid";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_TRIES = 5;
const LOCK_MINUTES = 15;
// Compared against when the e-mail is unknown, so both answers take the same time.
const DUMMY_HASH = bcrypt.hashSync("not-a-passcode", 10);

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string, extra: Record<string, unknown> = {}) => json(status, { code, ...extra });

type Admin = ReturnType<typeof createClient>;
type TeamAdmin = {
  user_id: string;
  display_name: string | null;
  passcode_hash: string | null;
  failed_tries: number;
  locked_until: string | null;
};

import { withCors } from "../_shared/cors.ts";

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }
    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const passcode = typeof body.passcode === "string" ? body.passcode : "";
    if (email.length < 3 || email.length > 254 || passcode.length < 4 || passcode.length > 64) {
      return fail(400, "invalid_input");
    }
    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

    const checked = await checkPasscode(admin, email, passcode);
    if (checked instanceof Response) return checked;
    const team = checked;

    switch (body.action) {
      case "list_clinics": {
        const { data, error } = await admin.from("organizations").select("id, name").order("name").limit(500);
        if (error) return fail(500, "server_error");
        return json(200, { clinics: data ?? [] });
      }
      case "enter_clinic":
        return await enterClinic(admin, url, anonKey, team, body.org_id);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
}));

// The same answer for an unknown e-mail and a wrong passcode, so e-mails cannot be guessed.
async function checkPasscode(admin: Admin, email: string, passcode: string): Promise<TeamAdmin | Response> {
  const { data, error } = await admin.rpc("platform_admin_lookup", { p_email: email });
  if (error) return fail(500, "server_error");
  const team = (Array.isArray(data) ? data[0] : null) as TeamAdmin | null;
  if (!team || !team.passcode_hash) {
    await bcrypt.compare(passcode, DUMMY_HASH);
    return fail(401, "wrong_passcode");
  }
  if (team.locked_until && new Date(team.locked_until).getTime() > Date.now()) {
    return fail(429, "locked", { until: team.locked_until });
  }
  if (!(await bcrypt.compare(passcode, team.passcode_hash))) {
    const tries = team.failed_tries + 1;
    const locked = tries >= MAX_TRIES;
    const until = locked ? new Date(Date.now() + LOCK_MINUTES * 60000).toISOString() : null;
    await admin.from("platform_admins")
      .update({ failed_tries: locked ? 0 : tries, locked_until: until })
      .eq("user_id", team.user_id);
    await admin.from("platform_audit").insert({
      admin_id: team.user_id,
      action: locked ? "team_passcode_locked" : "team_passcode_wrong",
      org_id: null,
      detail: { tries },
    });
    return locked ? fail(429, "locked", { until }) : fail(401, "wrong_passcode", { left: MAX_TRIES - tries });
  }
  if (team.failed_tries !== 0 || team.locked_until) {
    await admin.from("platform_admins").update({ failed_tries: 0, locked_until: null }).eq("user_id", team.user_id);
  }
  return team;
}

function randomPassword(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

// One internal Auth user per admin and clinic (members.user_id is unique), signed in with a fresh password each time.
async function enterClinic(admin: Admin, url: string, anonKey: string, team: TeamAdmin, orgId: unknown) {
  if (typeof orgId !== "string" || !UUID.test(orgId)) return fail(400, "invalid_input");
  const { data: org } = await admin.from("organizations").select("id, name").eq("id", orgId).maybeSingle();
  if (!org) return fail(404, "not_found");

  const signInName = `synapse.${team.user_id.slice(0, 8)}.${orgId.slice(0, 8)}`.toLowerCase();
  const email = `${signInName}@${STAFF_EMAIL_DOMAIN}`;
  const password = randomPassword();

  const { data: existing } = await admin.from("members").select("user_id").eq("sign_in_name", signInName).maybeSingle();
  let userId = existing?.user_id as string | undefined;
  if (userId) {
    const r = await admin.auth.admin.updateUserById(userId, { password, ban_duration: "none" });
    if (r.error) return fail(500, "server_error");
  } else {
    const created = await admin.auth.admin.createUser({ email, password, email_confirm: true });
    if (created.error || !created.data.user) return fail(500, "server_error");
    userId = created.data.user.id;
  }
  const { data: memberId, error } = await admin.rpc("platform_team_member", {
    p_org: orgId,
    p_user: userId,
    p_sign_in_name: signInName,
    p_display_name: team.display_name ?? "Synapse team",
  });
  if (error || !memberId) return fail(500, "server_error");

  const anon = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const signed = await anon.auth.signInWithPassword({ email, password });
  if (signed.error || !signed.data.session) return fail(500, "server_error");

  await admin.from("platform_audit").insert({
    admin_id: team.user_id,
    action: "team_entered_clinic",
    org_id: orgId,
    detail: { member_id: memberId },
  });
  const s = signed.data.session;
  return json(200, {
    org_id: orgId,
    clinic_name: org.name,
    member_id: memberId,
    sign_in_name: signInName,
    access_token: s.access_token,
    refresh_token: s.refresh_token,
    expires_at: s.expires_at,
  });
}
