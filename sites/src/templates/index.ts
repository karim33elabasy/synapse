// The three phase-1 templates (T014). Source of the `site_templates` seed (T015).

import type { I18n, Page, Theme } from "../types.ts";
import general from "./general.json" with { type: "json" };
import dental from "./dental.json" with { type: "json" };
import landingOffer from "./landing_offer.json" with { type: "json" };

export interface Template {
  key: string;
  name: I18n;
  kind: "clinic" | "landing";
  vertical: string | null;
  position: number;
  /** Default theme copied to `sites.theme` when the template is applied. */
  theme: Theme;
  pages: Page[];
}

export const TEMPLATES: Record<string, Template> = {
  general: general as unknown as Template,
  dental: dental as unknown as Template,
  landing_offer: landingOffer as unknown as Template,
};
