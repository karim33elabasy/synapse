// platform-admin: loads the site schema check (validateSite, errorDetail, DEFAULT_LANGUAGES) that sites/build_schema.mjs
// bundles. The bundle is a content-hashed platform file in R2 (`platform/edge/site_schema.<hash>.js`, served byte-exact
// at SITE_SCHEMA_URL); this function deploys only site_schema.js (URL, SHA-256, size) and this loader. The fetched bytes
// are used ONLY when size and SHA-256 match (../_shared/edge_asset.ts). Only the actions that validate a site need it
// (template_save): they await schema() lazily, so every other admin action never depends on R2. Fetched once per
// isolate and kept in memory; a failure is not cached. Unavailable -> the action answers 503 schema_unavailable.
import { SITE_SCHEMA_BYTES, SITE_SCHEMA_SHA256, SITE_SCHEMA_URL } from "./site_schema.js";
import { EdgeAssetUnavailable, evaluateBundle, fetchChecked, lazyBundle, type LoadOptions } from "../_shared/edge_asset.ts";

/** The names index.ts uses; the bundle must export each of them. */
export const SITE_SCHEMA_EXPORTS = ["DEFAULT_LANGUAGES", "errorDetail", "validateSite"] as const;
// deno-lint-ignore no-explicit-any
export type SiteSchema = Record<(typeof SITE_SCHEMA_EXPORTS)[number], any>;

export { EdgeAssetUnavailable, evaluateBundle, fetchChecked };

const ref = { url: SITE_SCHEMA_URL, sha256: SITE_SCHEMA_SHA256, bytes: SITE_SCHEMA_BYTES };

/** Fetch, verify and evaluate now (tests pass their own fetch / hash). */
export async function loadSiteSchema(o: LoadOptions = {}): Promise<{ mod: SiteSchema; via: string }> {
  const text = await fetchChecked(ref, o);
  const { mod, via } = await evaluateBundle(text, "__siteSchema", SITE_SCHEMA_EXPORTS);
  return { mod: mod as SiteSchema, via };
}

/** The schema for this isolate (lazy; rejects with EdgeAssetUnavailable when it cannot be loaded and verified). */
export const schema: () => Promise<SiteSchema> = lazyBundle<SiteSchema>(
  "platform-admin",
  ref,
  "__siteSchema",
  SITE_SCHEMA_EXPORTS,
);
