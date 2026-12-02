// Fake Elmagd-like snapshot (dental clinic, fake data): 2 branches (one without
// address or phone), 4 doctors, 10 services, some English names missing, no logo.

import type { Page, Site, SiteData } from "../../src/types.ts";
import { TEMPLATES_V1 as TEMPLATES } from "../../src/templates/index.ts";

export const DATA: SiteData = {
  clinic: { name: { ar: "مركز المجد لطب الأسنان", en: "Elmagd Dental Center" }, logo_url: null, brand: null },
  phone: "+201001234567",
  whatsapp: "+201001234567",
  show_prices: true,
  currency: "EGP",
  branches: [
    {
      id: "b1",
      name: { ar: "فرع مدينة نصر", en: "Nasr City branch" },
      address: { ar: "١٢ شارع عباس العقاد، مدينة نصر، القاهرة", en: "12 Abbas El Akkad St, Nasr City, Cairo" },
      phone: "+20 2 2401 5566",
      hours: [
        { day: 6, open: "12:00", close: "22:00" },
        { day: 0, open: "12:00", close: "22:00" },
        { day: 1, open: "12:00", close: "22:00" },
        { day: 2, open: "12:00", close: "22:00" },
        { day: 3, open: "12:00", close: "22:00" },
        { day: 4, open: "14:00", close: "20:00" },
      ],
    },
    {
      id: "b2",
      name: { ar: "فرع التجمع الخامس" },
      address: null,
      phone: null,
      hours: [
        { day: 6, open: "16:00", close: "23:00" },
        { day: 1, open: "16:00", close: "23:00" },
        { day: 3, open: "16:00", close: "23:00" },
      ],
    },
  ],
  doctors: [
    { id: "d1", name: { ar: "د. أحمد المجد", en: "Dr. Ahmed Elmagd" }, title: { ar: "استشاري", en: "Consultant" }, specialty: { ar: "زراعة الأسنان", en: "Implants" } },
    { id: "d2", name: { ar: "د. سارة حسن", en: "Dr. Sara Hassan" }, title: { ar: "أخصائي" , en: "Specialist" }, specialty: { ar: "تقويم الأسنان", en: "Orthodontics" } },
    { id: "d3", name: { ar: "د. محمود عبد الرحمن" }, title: { ar: "أخصائي" }, specialty: { ar: "علاج الجذور", en: "Endodontics" } },
    { id: "d4", name: { ar: "د. منى إبراهيم", en: "Dr. Mona Ibrahim" }, title: null, specialty: { ar: "أسنان الأطفال", en: "Paediatric dentistry" } },
  ],
  services: [
    { id: "v1", name: { ar: "كشف وفحص شامل", en: "Full check-up" }, specialty: { ar: "عام", en: "General" }, price: 300 },
    { id: "v2", name: { ar: "تنظيف وتلميع الأسنان", en: "Scaling and polishing" }, specialty: { ar: "عام", en: "General" }, price: 600 },
    { id: "v3", name: { ar: "حشو تجميلي" }, specialty: { ar: "عام", en: "General" }, price: 800 },
    { id: "v4", name: { ar: "علاج عصب", en: "Root canal treatment" }, specialty: { ar: "علاج الجذور", en: "Endodontics" }, price: 2500 },
    { id: "v5", name: { ar: "خلع ضرس العقل" }, specialty: { ar: "جراحة", en: "Surgery" }, price: 1500 },
    { id: "v6", name: { ar: "زراعة سن", en: "Dental implant" }, specialty: { ar: "زراعة الأسنان", en: "Implants" }, price: 18000 },
    { id: "v7", name: { ar: "تقويم معدني", en: "Metal braces" }, specialty: { ar: "تقويم الأسنان", en: "Orthodontics" }, price: 25000 },
    { id: "v8", name: { ar: "تقويم شفاف", en: "Clear aligners" }, specialty: { ar: "تقويم الأسنان", en: "Orthodontics" }, price: null },
    { id: "v9", name: { ar: "تبييض الأسنان بالليزر" }, specialty: { ar: "تجميل", en: "Cosmetic" }, price: 3500 },
    { id: "v10", name: { ar: "فلورايد للأطفال", en: "Fluoride for children" }, specialty: { ar: "أسنان الأطفال", en: "Paediatric dentistry" }, price: 250 },
  ],
};

export function siteFor(template: string, extra: string[] = ["en"]): { site: Site; pages: Page[] } {
  const t = TEMPLATES[template];
  return {
    site: { subdomain: "elmagd", default_lang: "ar", extra_langs: extra, theme: t.theme, settings: { show_prices: true } },
    pages: structuredClone(t.pages),
  };
}

export const PAGE_CODES = { "": "SP-7K3QMX", privacy: "SP-9PLR4T" };
