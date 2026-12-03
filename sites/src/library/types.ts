// Types of the design-language library (spec 026; authoring guide: README.md).

import type { I18n, Page, Theme } from "../types.ts";
import type { Node } from "../catalog.ts";
import type { ThemeKey } from "../themes/index.ts";
import type { Item } from "./dsl.ts";

/** Picker tabs (purpose of a section). */
export const CATEGORIES = ["hero", "services", "doctors", "stats", "offer", "trust", "faq", "contact", "cta", "content", "header", "footer", "advanced"] as const;
export type Category = (typeof CATEGORIES)[number];

/** One design as authored in `library/<theme>/<category>.ts`. */
export interface Design {
  /** `<theme>_<category>_<pattern>`, lowercase, `[a-z0-9_]`, ≤ 40 characters, unique across the library. */
  key: string;
  theme: ThemeKey;
  category: Category;
  /** The component pattern of art-direction § 4 it implements (`hero_editorial`, `list_ruled`, `spotlight`…). */
  pattern: string;
  name: I18n;
  /** Search words (Arabic and English). */
  tags: string[];
  /** `null` = any clinic; else dental, derma, pediatrics, physio, eye, ivf, general. */
  vertical: string | null;
  section: Item;
}

/** A library row as the editor, the AI and SQL use it (ids assigned). `family` is the spec 025 column, kept filled. */
export interface LibraryEntry {
  key: string;
  name: I18n;
  category: string;
  vertical: string | null;
  section: Node;
  tags: string[];
  theme: ThemeKey;
  pattern: string;
  family: "clean" | "bold" | "soft";
}

/** A whole-site template of a theme (`site_templates`). */
export interface ThemeTemplate {
  key: string;
  name: I18n;
  description: I18n;
  kind: "clinic" | "landing";
  vertical: string | null;
  position: number;
  theme: Theme;
  pages: Page[];
}
