// Routes one signed Meta webhook body (the Tech Provider app's single address, specs/028) to the clinic of each
// asset and hands it to the ingest that already exists: wa_ingest (WhatsApp), meta_ingest (Messenger / Instagram
// messages) and meta_comment_ingest (Facebook / Instagram comments). Used by meta-webhook (live) and by the replay
// of kept events (meta_raw_due). Never throws.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { splitBody } from "./meta_platform.ts";

export type NewProfile = { identity_id: string; psid: string; channel: string; connection_id: string };
export type IngestResult = { ok: boolean; engineOrgs: string[]; profiles: NewProfile[]; kept: number };

type Route = { asset_id: string; connection_id: string; org_id: string; channel: string };

export async function ingestBody(admin: SupabaseClient, body: unknown, replay: boolean): Promise<IngestResult> {
  const out: IngestResult = { ok: true, engineOrgs: [], profiles: [], kept: 0 };
  const pieces = splitBody(body);
  if (pieces.length === 0) return out;
  const object = pieces[0].object;
  const { data: routes, error } = await admin.rpc("meta_route", {
    p_object: object, p_ids: pieces.map((p) => p.assetId),
  });
  if (error) {
    out.ok = false;
    if (!replay) await admin.rpc("meta_raw_keep", { p_connection: null, p_body: body, p_detail: "route_failed" });
    return out;
  }
  const byAsset = new Map<string, Route>(((routes ?? []) as Route[]).map((r) => [r.asset_id, r]));
  const seen: string[] = [];
  for (const p of pieces) {
    const r = byAsset.get(p.assetId);
    if (!r) {
      // Not (yet) a clinic of ours: kept for the retries, then dead (a connect still in progress lands here).
      out.ok = false;
      if (!replay) {
        await admin.rpc("meta_raw_keep", { p_connection: null, p_body: p.body, p_detail: `unrouted ${object} ${p.assetId}` });
        out.kept++;
      }
      continue;
    }
    seen.push(r.connection_id);
    try {
      const hasMessages = (p.body.entry as unknown[]).length > 0;
      if (hasMessages && object === "whatsapp_business_account") {
        const { data, error: e } = await admin.rpc("wa_ingest", { p_connection: r.connection_id, p_body: p.body });
        if (e) throw new Error(e.message);
        if ((data as { engine_due?: boolean } | null)?.engine_due) out.engineOrgs.push(r.org_id);
      } else if (hasMessages) {
        const { data, error: e } = await admin.rpc("meta_ingest", { p_connection: r.connection_id, p_body: p.body });
        if (e) throw new Error(e.message);
        out.profiles.push(...((data as { new_profiles?: NewProfile[] } | null)?.new_profiles ?? []));
        if ((data as { engine_due?: boolean } | null)?.engine_due) out.engineOrgs.push(r.org_id);
      }
      if (p.comments.length > 0) {
        const { error: e } = await admin.rpc("meta_comment_ingest", { p_connection: r.connection_id, p_comments: p.comments });
        if (e) throw new Error(e.message);
      }
    } catch (e) {
      out.ok = false;
      if (!replay) {
        await admin.rpc("meta_raw_keep", {
          p_connection: r.connection_id, p_body: { ...p.body, _comments: p.comments, _asset: p.assetId },
          p_detail: String((e as Error)?.message ?? "ingest_failed").slice(0, 200),
        });
        out.kept++;
      }
    }
  }
  if (seen.length > 0) await admin.rpc("meta_webhook_seen", { p_connections: [...new Set(seen)] });
  out.engineOrgs = [...new Set(out.engineOrgs)];
  return out;
}

/** Replays kept events that are due (minute tick). */
export async function replayDue(admin: SupabaseClient, limit = 20): Promise<number> {
  const { data } = await admin.rpc("meta_raw_due", { p_limit: limit });
  let n = 0;
  for (const e of (data ?? []) as { id: number; body: Record<string, unknown> }[]) {
    const body = { ...e.body };
    const comments = body._comments;
    const asset = String(body._asset ?? "");
    delete body._comments;
    delete body._asset;
    let res = await ingestBody(admin, body, true);
    if (Array.isArray(comments) && comments.length > 0 && res.ok) {
      // The comments of a kept piece travel next to it, with the asset id they belong to.
      const { data: routes } = await admin.rpc("meta_route", { p_object: body.object, p_ids: [asset] });
      const r = ((routes ?? []) as Route[])[0];
      if (r) {
        const { error } = await admin.rpc("meta_comment_ingest", { p_connection: r.connection_id, p_comments: comments });
        if (error) res = { ...res, ok: false };
      } else {
        res = { ...res, ok: false };
      }
    }
    const route = res.ok ? null : await firstRoute(admin, body);
    await admin.rpc("meta_raw_done", { p_id: e.id, p_ok: res.ok, p_org: route?.org_id ?? null, p_connection: route?.connection_id ?? null });
    n++;
  }
  return n;
}

async function firstRoute(admin: SupabaseClient, body: Record<string, unknown>): Promise<Route | null> {
  const pieces = splitBody(body);
  if (pieces.length === 0) return null;
  const { data } = await admin.rpc("meta_route", { p_object: pieces[0].object, p_ids: pieces.map((p) => p.assetId) });
  return ((data ?? []) as Route[])[0] ?? null;
}
