// Spec 026 gaps fixture: the Elmagd-like snapshot with the doctors' website profiles and the clinic's proof data, as
// `_site_data` returns them. `DATA_GAPS` (renders, screenshots, the editor fixture) has NO portraits: stock people are
// never shown as named doctors, so every doctor gets the theme's letter plate — what most clinics show on day one.
// `DATA_PORTRAITS` adds Unsplash portraits only to test that the renderer handles a portrait and its focal point.

import type { SiteData } from "../../src/types.ts";
import type { Stock } from "../../src/stock.ts";
import { DATA } from "./elmagd.ts";

const st = (id: string, url: string, author: string, user: string, slug: string, w: number, h: number): Stock =>
  ({ provider: "unsplash", id, url: `https://images.unsplash.com/${url}`, author, author_url: `https://unsplash.com/@${user}`, source_url: `https://unsplash.com/photos/${slug}`, w, h, people: true });

export const PORTRAITS = {
  d1: st("AZDVF4fEcY4", "photo-1645066928295-2506defde470", "Muhammad Hicham", "drfox_", "a-male-doctor-in-a-white-coat-and-tie-AZDVF4fEcY4", 4215, 6454),
  d2: st("RtakOBTTdvY", "photo-1736289173074-df6009da27c9", "Eros Reyes Cabrera", "eagraph", "a-woman-in-a-white-coat-is-posing-for-a-picture-RtakOBTTdvY", 4992, 6240),
  d3: st("PukoW35U8JA", "photo-1620928269189-dc4ee9d981c0", "Roy K", "slyilgrande", "man-in-white-coat-wearing-black-framed-eyeglasses-PukoW35U8JA", 3456, 5184),
  d4: st("2G73aoMR-Go", "photo-1757125736482-328a3cdd9743", "Ike Ellyana", "ikemotret20", "a-woman-in-a-lab-coat-smiles-outdoors-2G73aoMR-Go", 4160, 6240),
};

const WITH_PORTRAITS: SiteData = {
  ...DATA,
  doctors: [
    { ...DATA.doctors[0], title: { ar: "استشاري زراعة الأسنان", en: "Consultant, dental implants" }, stock: PORTRAITS.d1, fx: 50, fy: 28, featured: true, since: 2006,
      creds: [{ ar: "دكتوراه جراحة الفم — جامعة القاهرة", en: "PhD Oral Surgery — Cairo University" }, { ar: "زمالة الكلية الملكية للجراحين (لندن)", en: "Fellow, Royal College of Surgeons (London)" }],
      langs: ["العربية", "English"], bio: { ar: "بيزرع الأسنان من ٢٠٠٦، وبيشرح لكل مريض خطوات العلاج قبل ما يبدأ.", en: "Placing implants since 2006, and explains every step before it starts." } },
    { ...DATA.doctors[1], title: { ar: "أخصائي تقويم الأسنان", en: "Orthodontist" }, stock: PORTRAITS.d2, fx: 50, fy: 30, since: 2012,
      creds: [{ ar: "ماجستير تقويم الأسنان — عين شمس", en: "MSc Orthodontics — Ain Shams" }, { ar: "معتمدة من Invisalign", en: "Certified Invisalign provider" }], langs: ["العربية", "English"] },
    { ...DATA.doctors[2], stock: PORTRAITS.d3, fx: 50, fy: 30, since: 2015, creds: [{ ar: "ماجستير علاج الجذور — الأزهر" }] },
    { ...DATA.doctors[3], title: { ar: "أخصائي أسنان الأطفال", en: "Paediatric dentist" }, stock: PORTRAITS.d4, fx: 50, fy: 32, since: 2016,
      creds: [{ ar: "دبلومة طب أسنان الأطفال", en: "Diploma, paediatric dentistry" }], langs: ["العربية"] },
  ],
  proof: {
    rating: { value: 4.9, count: 312, source: "Google", url: "https://g.page/example" },
    founded: 2009,
    cases: { value: 12000, label: { ar: "ابتسامة رجعت", en: "smiles restored" } },
    accreditations: [{ name: { ar: "نقابة أطباء الأسنان المصرية", en: "Egyptian Dental Syndicate" } }, { name: { ar: "الهيئة العامة للاعتماد والرقابة الصحية", en: "GAHAR accredited" } }],
    insurers: [{ name: "AXA" }, { name: "MetLife" }, { name: "Allianz" }, { name: "Bupa" }, { name: "GlobeMed" }, { name: "MedNet" }],
  },
};

/** Profiles and proof, no portraits (the letter plate everywhere). */
export const DATA_GAPS: SiteData = {
  ...WITH_PORTRAITS,
  doctors: WITH_PORTRAITS.doctors.map((d) => {
    const x = { ...d } as Record<string, unknown>;
    delete x.stock;
    delete x.fx;
    delete x.fy;
    return x as unknown as (typeof d);
  }),
};

/** Renderer tests only: the same profiles with stand-in portraits (never used for screenshots). */
export const DATA_PORTRAITS: SiteData = WITH_PORTRAITS;
