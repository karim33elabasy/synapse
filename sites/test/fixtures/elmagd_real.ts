// The Elmagd draft as `site_publish_begin` handed it to the Worker on 2026-12-01 (Arabic-only site,
// template `general`, pages seeded from the template). Public clinic data only (rows shown online):
// Arabic-only names, English department names in the Arabic slot, no phone, no WhatsApp, one branch
// without address, phone or hours, prices off. The Worker answered `invalid_site` (422) for it.

import type { Language, Page, Site, SiteData } from "../../src/types.ts";
import { TEMPLATES_V1 as TEMPLATES } from "../../src/templates/index.ts";

/** `site` exactly as `site_publish_begin` builds it (row fields the renderer does not use included). */
export const BEGIN_SITE = {
  id: "f0e71d81-3efa-4432-9d65-93d243039ba9",
  subdomain: "elmagd",
  root_domain: "bondxtech.com",
  template_key: "general",
  default_lang: "ar",
  extra_langs: [] as string[],
  theme: { font: "sans", style: "classic", corners: "soft", palette: "teal" },
  settings: { show_prices: false },
  state: "draft",
  form_state: "open",
  live_version: null,
};

/** `languages` as `site_publish_begin` sent them: only the site's own languages. */
export const BEGIN_LANGUAGES: Language[] = [{ code: "ar", dir: "rtl", name: "العربية" }];

/** `pages` as `_site_pages_snapshot` builds them (with `position`). */
export function beginPages(template = "general"): (Page & { position: number })[] {
  return structuredClone(TEMPLATES[template].pages).map((p, i) => ({ ...p, position: i }));
}

const s = (ar: string) => ({ ar });
const dent = s("Dentistry");
const emer = s("Emergency");

export const REAL_DATA: SiteData & { logo_path: null } = {
  phone: null,
  clinic: { name: s("Elmagd"), brand: { accent: null, primary: null }, logo_url: null },
  logo_path: null,
  whatsapp: null,
  currency: "EGP",
  show_prices: false,
  branches: [{ id: "b27dc33f-1dd2-48c7-8a96-79870b96c120", name: s("Qubaa"), hours: [], phone: null, address: null, map_url: null }],
  doctors: [
    ["6b4c8cdf-16b7-40a9-a265-0a2360602e5b", "عبدالرحمن سمير", dent],
    ["403f194d-1431-4e54-8b52-f7f1c575edfa", "كريم عادل", dent],
    ["ba2f3922-7225-44fa-ad3f-f8222b4642cb", "محمد شريف", emer],
    ["71dc6826-f45f-5e7f-944e-efcc59f231d8", "منى الشريف", dent],
    ["49b7c80a-a301-5d66-ac4b-1e3a1e75ba53", "هشام فؤاد", dent],
    ["8aaa532a-d3ba-56f9-87e4-1d6bae3f48b9", "ياسمين عبدالعزيز", dent],
  ].map(([id, name, sp]) => ({ id: id as string, name: s(name as string), title: s("د."), specialty: sp as { ar: string } })),
  services: [
    ["02cd18dc-3f95-5636-bc14-5ada7ca4fa9b", "تاج بورسلين", dent],
    ["be012d6f-a6a4-570d-b53b-5cdaf1d885d0", "تاج زيركون", dent],
    ["f0c306c4-3eeb-58df-8780-d0bb32c35835", "تبييض أسنان بالليزر", dent],
    ["c68cf870-3318-57e8-a935-d57a8447c0b6", "تركيب تقويم معدني (دفعة أولى)", dent],
    ["2389c803-1894-546c-9f84-621599399c75", "تنظيف جير وتلميع", dent],
    ["e1b08bb5-515d-5074-b298-8bf192a7e2e5", "جلسة تقويم شهرية (قسط)", dent],
    ["b9e23c9d-65cc-5385-b8b2-927332ce0209", "حشو أسنان لبنية", dent],
    ["715adf1e-6f5d-4ead-8df6-3acdd9a1ff46", "حشو عصب سن أمامي", dent],
    ["1c119495-974f-4fa9-be41-bb29b79b152d", "حشو عصب ضرس خلفي", dent],
    ["5023764e-98c6-4a17-900e-aed9bcc91bd9", "حشو ليزر كومبوزت", dent],
    ["46a449d1-16f7-58c8-92e5-14c86fed0dd7", "خلع جراحي ضرس عقل", dent],
    ["da70d4d9-83a9-5ab5-bedf-e45e1dfdaa46", "خلع سن عادي", dent],
    ["8422904d-72bd-5b6b-a408-70d97caa94ef", "زراعة سن (غرسة ألمانية)", dent],
    ["d3c0cd1e-d276-5ecc-83b6-6fe63c77bb81", "زراعة سن (غرسة كورية)", dent],
    ["d9c5f38c-464d-547e-b9d8-9fd0a4a47aec", "غيار على جرح", emer],
    ["11cd4d26-59eb-5ce9-bac4-cde07fdebb90", "فلورايد أطفال", dent],
    ["6c7b6234-9818-5471-9f52-c80edc27cdd0", "كشف أسنان", dent],
    ["21c309db-5752-5ee4-afb1-37fda6b94ec9", "كشف استقبال", emer],
    ["260f79e4-60c4-5bc6-8425-05f25deac572", "متابعة ومراجعة", dent],
    ["e588cf07-8773-41b3-9a4d-cd986821bac7", "محلول وريدي", emer],
  ].map(([id, name, sp]) => ({ id: id as string, name: s(name as string), price: null, specialty: sp as { ar: string } })),
};

/** The same site published in Arabic and English. */
export const BEGIN_SITE_EN = { ...BEGIN_SITE, extra_langs: ["en"] };
export const BEGIN_LANGUAGES_EN: Language[] = [...BEGIN_LANGUAGES, { code: "en", dir: "ltr", name: "English" }];

export type BeginSite = typeof BEGIN_SITE & Site;
