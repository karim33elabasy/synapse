// Templates (T014, spec 025): the builder v2 templates (source of the `site_templates` seed) and the three v1
// templates they replace, kept for the v1 → v2 upgrade tests and for sites that applied them before.

import type { I18n, Page, Theme } from "../types.ts";
import general from "./v1/general.json" with { type: "json" };
import dental from "./v1/dental.json" with { type: "json" };
import landingOffer from "./v1/landing_offer.json" with { type: "json" };
import { TEMPLATES_V2 } from "./v2.ts";

export interface Template {
  key: string;
  name: I18n;
  kind: "clinic" | "landing";
  vertical: string | null;
  position: number;
  /** Default theme copied to `sites.theme` when the template is applied. */
  theme: Theme;
  pages: Page[];
  description?: I18n;
}

/** The v1 templates (section lists), as seeded by spec 024. */
export const TEMPLATES_V1: Record<string, Template> = {
  general: general as unknown as Template,
  dental: dental as unknown as Template,
  landing_offer: landingOffer as unknown as Template,
};

/** The templates offered today: builder v2 trees. */
export const TEMPLATES: Record<string, Template> = TEMPLATES_V2;
