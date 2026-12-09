// Languages, fixed interface strings and text fallback (FR-010a).

import type { I18n, Language } from "./types.ts";

/** Default rows of `site_languages`. The list is data: the Worker may pass more. */
export const DEFAULT_LANGUAGES: Language[] = [
  { code: "ar", dir: "rtl", name: "العربية" },
  { code: "en", dir: "ltr", name: "English" },
];

export interface Ui {
  skip: string;
  menu: string;
  language: string;
  call: string;
  whatsapp: string;
  book: string;
  directions: string;
  map: string;
  closedDay: string;
  until: string;
  name: string;
  phone: string;
  doctor: string;
  service: string;
  any: string;
  day: string;
  note: string;
  send: string;
  sending: string;
  sent: string;
  error: string;
  invalidName: string;
  invalidPhone: string;
  limited: string;
  closed: string;
  preview: string;
  privacy: string;
  report: string;
  home: string;
  notFound: string;
  notFoundText: string;
  backHome: string;
  hours: string;
  address: string;
  from: string;
  doctorsLabel: string;
  servicesLabel: string;
  branchesLabel: string;
  optional: string;
  forOther: string;
  relation: string;
  relSon: string;
  relDaughter: string;
  relHusband: string;
  relWife: string;
  relFather: string;
  relMother: string;
  relBrother: string;
  relSister: string;
  relRelative: string;
  relOther: string;
  yourName: string;
  dockCall: string;
  dockBook: string;
  other: string;
  before: string;
  after: string;
  days: string[]; // Sunday first
  months: string[];
  am: string;
  pm: string;
  currency: Record<string, string>;
}

const AR: Ui = {
  skip: "انتقل إلى المحتوى",
  menu: "القائمة",
  language: "اللغة",
  call: "اتصل بنا",
  whatsapp: "واتساب",
  book: "اطلب موعدًا",
  directions: "الاتجاهات",
  map: "افتح الخريطة",
  closedDay: "مغلق",
  until: "حتى",
  name: "الاسم",
  phone: "رقم الهاتف",
  doctor: "الطبيب",
  service: "الخدمة",
  any: "اختار من القائمة",
  day: "اليوم المفضل",
  note: "ملاحظة",
  send: "إرسال الطلب",
  sending: "جارٍ الإرسال…",
  sent: "وصل طلبك. سنتواصل معك قريبًا.",
  error: "تعذّر الإرسال. حاول مرة أخرى أو اتصل بنا.",
  invalidName: "اكتب اسمك (حرفان على الأقل).",
  invalidPhone: "اكتب رقم هاتف صحيحًا.",
  limited: "طلبات كثيرة. حاول بعد قليل.",
  closed: "الطلبات من الموقع متوقفة الآن. اتصل بنا أو راسلنا على واتساب.",
  preview: "معاينة: النموذج لا يرسل.",
  privacy: "الخصوصية",
  report: "الإبلاغ عن هذه الصفحة",
  home: "الرئيسية",
  notFound: "الصفحة غير موجودة",
  notFoundText: "ربما تغيّر الرابط.",
  backHome: "العودة إلى الرئيسية",
  hours: "المواعيد",
  address: "العنوان",
  from: "من",
  doctorsLabel: "الأطباء",
  servicesLabel: "الخدمات",
  branchesLabel: "الفروع",
  optional: "اختياري",
  forOther: "الطلب لشخص آخر (ابني، زوجي، والدي…) — اكتب اسمه فوق",
  relation: "صلتك بالمريض",
  relSon: "ابني",
  relDaughter: "بنتي",
  relHusband: "زوجي",
  relWife: "زوجتي",
  relFather: "أبي",
  relMother: "أمي",
  relBrother: "أخي",
  relSister: "أختي",
  relRelative: "قريبي",
  relOther: "آخر",
  yourName: "اسمك أنت (اختياري)",
  dockCall: "اتصال",
  dockBook: "احجز",
  other: "خدمات أخرى",
  before: "قبل",
  after: "بعد",
  days: ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"],
  months: ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
  am: "ص",
  pm: "م",
  currency: { EGP: "ج.م", SAR: "ر.س", AED: "د.إ", KWD: "د.ك", QAR: "ر.ق", USD: "$" },
};

const EN: Ui = {
  skip: "Skip to content",
  menu: "Menu",
  language: "Language",
  call: "Call us",
  whatsapp: "WhatsApp",
  book: "Request a visit",
  directions: "Directions",
  map: "Open map",
  closedDay: "Closed",
  until: "Until",
  name: "Name",
  phone: "Phone",
  doctor: "Doctor",
  service: "Service",
  any: "Choose from the list",
  day: "Preferred day",
  note: "Note",
  send: "Send request",
  sending: "Sending…",
  sent: "We have your request. We will contact you soon.",
  error: "Could not send. Try again or call us.",
  invalidName: "Enter your name (at least 2 letters).",
  invalidPhone: "Enter a valid phone number.",
  limited: "Too many requests. Try again in a moment.",
  closed: "Online requests are paused. Call us or write on WhatsApp.",
  preview: "Preview: the form does not send.",
  privacy: "Privacy",
  report: "Report this page",
  home: "Home",
  notFound: "Page not found",
  notFoundText: "The link may have changed.",
  backHome: "Back to home",
  hours: "Hours",
  address: "Address",
  from: "From",
  doctorsLabel: "Doctors",
  servicesLabel: "Services",
  branchesLabel: "Branches",
  optional: "optional",
  forOther: "This request is for someone else (my child, spouse, parent…) — type their name above",
  relation: "Your relation to the patient",
  relSon: "My son",
  relDaughter: "My daughter",
  relHusband: "My husband",
  relWife: "My wife",
  relFather: "My father",
  relMother: "My mother",
  relBrother: "My brother",
  relSister: "My sister",
  relRelative: "A relative",
  relOther: "Other",
  yourName: "Your own name (optional)",
  dockCall: "Call",
  dockBook: "Book",
  other: "Other services",
  before: "Before",
  after: "After",
  days: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"],
  months: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
  am: "AM",
  pm: "PM",
  currency: { EGP: "EGP", SAR: "SAR", AED: "AED", KWD: "KWD", QAR: "QAR", USD: "USD" },
};

const UI: Record<string, Ui> = { ar: AR, en: EN };

/** Interface strings: the language, else the site's default, else English. */
export function uiFor(lang: string, def: string): Ui {
  return UI[lang] ?? UI[def] ?? EN;
}

/** Consent texts by id (the id is stored with the submission, SEC-023). */
export const CONSENTS: Record<string, I18n> = {
  "consent.v1": {
    ar: "بإرسال الطلب أوافق على أن تتواصل معي العيادة بخصوص طلبي على الهاتف أو واتساب.",
    en: "By sending this request I agree that the clinic contacts me about it by phone or WhatsApp.",
  },
};
export const DEFAULT_CONSENT = "consent.v1";

/** A resolved text and the language it actually came from. */
export interface Resolved {
  text: string;
  lang: string;
}

/**
 * Text for `lang`, falling back to the default language, then to any other
 * non-empty value in a stable order (FR-010a). Empty strings count as missing.
 */
export function pick(map: I18n | null | undefined, lang: string, def: string): Resolved {
  if (!map || typeof map !== "object") return { text: "", lang };
  const own = map[lang];
  if (typeof own === "string" && own.trim() !== "") return { text: own, lang };
  const d = map[def];
  if (typeof d === "string" && d.trim() !== "") return { text: d, lang: def };
  for (const k of Object.keys(map).sort()) {
    const v = map[k];
    if (typeof v === "string" && v.trim() !== "") return { text: v, lang: k };
  }
  return { text: "", lang };
}
