// Spec 026 fixtures beyond dental (fake clinics, fake data): a dermatology and laser clinic for the derma / laser / skin
// landings, and a family clinic (family medicine, paediatrics, physiotherapy, internal medicine) for the Warm and the
// Clinical vertical templates. Doctors carry website profiles (title, credentials, languages, a short bio) but no
// portraits: the theme's letter plate stands in, as on a new site. Proof data as the owner types it.

import type { SiteData } from "../../src/types.ts";

const week = (open: string, close: string, days = [6, 0, 1, 2, 3]) => days.map((day) => ({ day, open, close }));

export const DATA_DERMA: SiteData = {
  clinic: { name: { ar: "عيادات لمسة للجلدية والليزر", en: "Lamsa Skin & Laser Clinics" }, logo_url: null, brand: null },
  phone: "+201112223344",
  whatsapp: "+201112223344",
  show_prices: true,
  currency: "EGP",
  branches: [
    { id: "b1", name: { ar: "فرع المهندسين", en: "Mohandessin" }, address: { ar: "٣٤ شارع جامعة الدول العربية، المهندسين، الجيزة", en: "34 Gameat El Dewal St, Mohandessin, Giza" }, phone: "+20 2 3305 1122", hours: week("12:00", "22:00") },
    { id: "b2", name: { ar: "فرع الشيخ زايد", en: "Sheikh Zayed" }, address: { ar: "مول أركان، الشيخ زايد", en: "Arkan Plaza, Sheikh Zayed" }, phone: null, hours: week("14:00", "23:00", [6, 1, 3, 4]) },
  ],
  doctors: [
    { id: "d1", name: { ar: "د. نهى الشريف", en: "Dr. Noha Elsherif" }, title: { ar: "استشاري الجلدية والليزر", en: "Consultant dermatologist" }, specialty: { ar: "جلدية وليزر", en: "Dermatology & laser" },
      featured: true, since: 2008, creds: [{ ar: "دكتوراه الأمراض الجلدية — جامعة القاهرة", en: "MD Dermatology — Cairo University" }, { ar: "عضو الجمعية المصرية لليزر الجلد", en: "Member, Egyptian Society of Dermatologic Laser" }],
      langs: ["العربية", "English"], bio: { ar: "بتشتغل على الليزر والبشرة الحساسة من ٢٠٠٨، وبتبدأ كل خطة بكشف وتجربة صغيرة.", en: "Working with laser and sensitive skin since 2008; every plan starts with an exam and a patch test." } },
    { id: "d2", name: { ar: "د. كريم فؤاد", en: "Dr. Karim Fouad" }, title: { ar: "أخصائي الجلدية والتجميل", en: "Dermatologist, aesthetics" }, specialty: { ar: "تجميل", en: "Aesthetics" },
      since: 2014, creds: [{ ar: "ماجستير الجلدية — عين شمس", en: "MSc Dermatology — Ain Shams" }], langs: ["العربية", "English"] },
    { id: "d3", name: { ar: "د. ياسمين عادل", en: "Dr. Yasmine Adel" }, title: { ar: "أخصائي الجلدية", en: "Dermatologist" }, specialty: { ar: "جلدية", en: "Dermatology" }, since: 2017 },
  ],
  services: [
    { id: "v1", name: { ar: "كشف جلدية", en: "Dermatology consultation" }, specialty: { ar: "جلدية", en: "Dermatology" }, price: 500 },
    { id: "v2", name: { ar: "ليزر إزالة الشعر — منطقة صغيرة", en: "Laser hair removal — small area" }, specialty: { ar: "ليزر", en: "Laser" }, price: 350 },
    { id: "v3", name: { ar: "ليزر إزالة الشعر — الرجلين كاملة", en: "Laser hair removal — full legs" }, specialty: { ar: "ليزر", en: "Laser" }, price: 1800 },
    { id: "v4", name: { ar: "هيدرافيشال", en: "HydraFacial" }, specialty: { ar: "بشرة", en: "Skin care" }, price: 1500 },
    { id: "v5", name: { ar: "تقشير كيميائي", en: "Chemical peel" }, specialty: { ar: "بشرة", en: "Skin care" }, price: 900 },
    { id: "v6", name: { ar: "علاج حب الشباب", en: "Acne treatment" }, specialty: { ar: "جلدية", en: "Dermatology" }, price: 700 },
    { id: "v7", name: { ar: "بوتوكس", en: "Botox" }, specialty: { ar: "تجميل", en: "Aesthetics" }, price: 4500 },
    { id: "v8", name: { ar: "فيلر", en: "Fillers" }, specialty: { ar: "تجميل", en: "Aesthetics" }, price: null },
  ],
  proof: {
    rating: { value: 4.8, count: 486, source: "Google", url: "https://g.page/example-derma" },
    founded: 2011,
    accreditations: [{ name: { ar: "الهيئة العامة للاعتماد والرقابة الصحية", en: "GAHAR accredited" } }],
  },
} as unknown as SiteData;

export const DATA_FAMILY: SiteData = {
  clinic: { name: { ar: "عيادات الندى", en: "Al Nada Clinics" }, logo_url: null, brand: null },
  phone: "+201223334455",
  whatsapp: "+201223334455",
  show_prices: true,
  currency: "EGP",
  branches: [
    { id: "b1", name: { ar: "فرع المعادي", en: "Maadi" }, address: { ar: "١٨ شارع ٩، المعادي، القاهرة", en: "18 Road 9, Maadi, Cairo" }, phone: "+20 2 2358 7788", hours: week("10:00", "22:00", [6, 0, 1, 2, 3, 4]) },
  ],
  doctors: [
    { id: "d1", name: { ar: "د. هالة منصور", en: "Dr. Hala Mansour" }, title: { ar: "استشاري طب الأطفال", en: "Consultant paediatrician" }, specialty: { ar: "أطفال", en: "Paediatrics" },
      featured: true, since: 2005, creds: [{ ar: "دكتوراه طب الأطفال — جامعة عين شمس", en: "MD Paediatrics — Ain Shams University" }], langs: ["العربية", "English"],
      bio: { ar: "بتتابع الأطفال من أول يوم لحد المراهقة، وبتشرح للأهل كل خطوة بهدوء.", en: "Follows children from day one to their teens and explains each step calmly to parents." } },
    { id: "d2", name: { ar: "د. عمرو سليم", en: "Dr. Amr Selim" }, title: { ar: "أخصائي العلاج الطبيعي", en: "Physiotherapist" }, specialty: { ar: "علاج طبيعي", en: "Physiotherapy" },
      since: 2012, creds: [{ ar: "ماجستير العلاج الطبيعي — جامعة القاهرة", en: "MSc Physiotherapy — Cairo University" }], langs: ["العربية"] },
    { id: "d3", name: { ar: "د. منى رشدي", en: "Dr. Mona Roshdy" }, title: { ar: "استشاري الباطنة", en: "Consultant internist" }, specialty: { ar: "باطنة", en: "Internal medicine" }, since: 2009 },
    { id: "d4", name: { ar: "د. طارق حلمي", en: "Dr. Tarek Helmy" }, title: { ar: "طب الأسرة", en: "Family medicine" }, specialty: { ar: "طب أسرة", en: "Family medicine" } },
  ],
  services: [
    { id: "v1", name: { ar: "كشف أطفال", en: "Child check-up" }, specialty: { ar: "أطفال", en: "Paediatrics" }, price: 400 },
    { id: "v2", name: { ar: "متابعة النمو والتطعيمات", en: "Growth and vaccines follow-up" }, specialty: { ar: "أطفال", en: "Paediatrics" }, price: 250 },
    { id: "v3", name: { ar: "تقييم علاج طبيعي", en: "Physiotherapy assessment" }, specialty: { ar: "علاج طبيعي", en: "Physiotherapy" }, price: 450 },
    { id: "v4", name: { ar: "جلسة علاج طبيعي", en: "Physiotherapy session" }, specialty: { ar: "علاج طبيعي", en: "Physiotherapy" }, price: 350 },
    { id: "v5", name: { ar: "كشف باطنة", en: "Internal medicine visit" }, specialty: { ar: "باطنة", en: "Internal medicine" }, price: 500 },
    { id: "v6", name: { ar: "متابعة سكر وضغط", en: "Diabetes and blood pressure follow-up" }, specialty: { ar: "باطنة", en: "Internal medicine" }, price: 300 },
    { id: "v7", name: { ar: "كشف طب أسرة", en: "Family medicine visit" }, specialty: { ar: "طب أسرة", en: "Family medicine" }, price: 350 },
  ],
  proof: { rating: { value: 4.9, count: 205, source: "Google", url: "https://g.page/example-family" }, founded: 2013 },
} as unknown as SiteData;

// Fix round: a THIN new derma clinic, as an owner has it on day one: one doctor without a title or portrait, three
// services with one price, one branch without hours, no rating, no founding year, no logo, no proof at all.
export const DATA_THIN_DERMA: SiteData = {
  clinic: { name: { ar: "عيادة هالة للجلدية" }, logo_url: null, brand: null },
  phone: "+201001234567",
  whatsapp: null,
  show_prices: true,
  currency: "EGP",
  branches: [{ id: "b1", name: { ar: "مدينة نصر" }, address: { ar: "١٢ شارع عباس العقاد، مدينة نصر" }, phone: null, hours: [] }],
  doctors: [{ id: "d1", name: { ar: "د. هالة سمير" }, specialty: { ar: "جلدية" } }],
  services: [
    { id: "v1", name: { ar: "كشف جلدية" }, specialty: { ar: "جلدية" }, price: 400 },
    { id: "v2", name: { ar: "ليزر إزالة الشعر" }, specialty: { ar: "ليزر" }, price: null },
    { id: "v3", name: { ar: "تقشير كيميائي" }, specialty: { ar: "بشرة" }, price: null },
  ],
  proof: {},
} as unknown as SiteData;
