// The ready-section library's purposes, verticals and search (spec 025 T203). Pure; unit-tested in test/phase_c.test.ts.

import type { LibraryRow } from "./api.ts";

export const CATS: Record<string, { ar: string; en: string }> = {
  hero: { ar: "واجهة", en: "Hero" }, services: { ar: "خدمات", en: "Services" }, doctors: { ar: "أطباء", en: "Doctors" },
  stats: { ar: "أرقام", en: "Numbers" }, offer: { ar: "عروض", en: "Offers" }, trust: { ar: "ثقة", en: "Trust" }, faq: { ar: "أسئلة", en: "FAQ" },
  social: { ar: "آراء ونتايج", en: "Reviews & results" }, steps: { ar: "خطوات", en: "Steps" },
  contact: { ar: "تواصل", en: "Contact" }, cta: { ar: "دعوة للحجز", en: "Call to action" }, content: { ar: "محتوى", en: "Content" },
  header: { ar: "هيدر", en: "Header" }, footer: { ar: "فوتر", en: "Footer" }, advanced: { ar: "متقدم", en: "Advanced" },
};
export const CAT_ORDER = ["hero", "services", "doctors", "trust", "stats", "offer", "social", "faq", "steps", "contact", "cta", "content", "header", "footer", "advanced"];
export const VERTICALS = ["general", "dental", "derma", "pediatrics", "physio"] as const;

/** Library search (pure; unit-tested): words match the name (ar / en), the purpose, the vertical and the tags. */
export function searchLibrary(rows: LibraryRow[], q: string, cat: string, vertical: string): LibraryRow[] {
  const words = q.trim().toLowerCase().split(/\s+/).filter(Boolean);
  return rows.filter((r) => {
    if (cat && r.category !== cat) return false;
    if (vertical && vertical !== "general" && r.vertical !== vertical) return false;
    if (vertical === "general" && r.vertical) return false;
    if (!words.length) return true;
    const hay = [r.key, r.category, r.vertical ?? "", ...Object.values(r.name), ...(r.tags ?? []), CATS[r.category]?.ar ?? "", CATS[r.category]?.en ?? ""].join(" ").toLowerCase();
    return words.every((w) => hay.includes(w));
  });
}

