// `booking` (spec 024 US9, FR-033 … FR-039): online booking. The page holds a working request form (the fallback:
// booking off, the script blocked or failed, no doctor offered online) and an empty container that
// `assets/booking.js` fills with the steps doctor → service → day / period / time → name and phone → confirmation,
// from `/_api/booking/*`. Nothing about availability is in the page (it is computed on the server per request), and
// the script builds its interface with text nodes only. Configuration is JSON in a data attribute (SEC-016, SEC-017).

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { head } from "./common.ts";
import { requestForm } from "./form.ts";
import { CONSENTS, DEFAULT_CONSENT, pick } from "../i18n.ts";
import { escHtml, jsonAttr, waUrl } from "../escape.ts";

/** Interface strings of the booking steps (the language, else the site's default, else English). */
export const BOOKING_UI: Record<string, Record<string, string>> = {
  ar: {
    title: "احجز موعدك",
    loading: "جارٍ التحميل…",
    doctor: "اختر الطبيب",
    doctorIs: "الطبيب",
    branch: "الفرع",
    service: "الخدمة",
    anyService: "كشف / غير متأكد",
    day: "اختر اليوم",
    period: "اختر الفترة",
    time: "اختر الوقت",
    noDays: "لا توجد أيام متاحة للحجز من الموقع الآن.",
    request: "أرسل طلبًا بدلًا من ذلك",
    details: "بياناتك",
    name: "الاسم",
    phone: "رقم الموبايل",
    country: "كود الدولة",
    book: "تأكيد الحجز",
    send: "إرسال الطلب",
    sending: "جارٍ الحجز…",
    booked: "تم الحجز",
    urgent: "كشف مستعجل النهارده",
    urgentUntil: "متاح لحد",
    urgentFee: "رسوم الكشف المستعجل",
    urgentNote: "بتدخل قبل الدور النهارده. الرسوم بتتدفع في العيادة.",
    urgentBooked: "تم حجز الكشف المستعجل",
    bookUrgent: "احجز الكشف المستعجل",
    requested: "وصل طلبك",
    callBack: "هنأكد معاك الموعد بمكالمة أو رسالة خلال ساعات العمل.",
    receptionConfirms: "ستتصل بك العيادة لتأكيد الحجز.",
    change: "للإلغاء أو تغيير الموعد اتصل بنا أو راسلنا على واتساب.",
    when: "الموعد",
    number: "رقم دورك",
    est: "دورك تقريبًا الساعة",
    taken: "هذا الموعد اتحجز حالًا. اختر موعدًا آخر.",
    invalidName: "اكتب اسمك (حرفان على الأقل).",
    invalidPhone: "اكتب رقم موبايل صحيحًا.",
    pickFirst: "اختر اليوم والموعد أولًا.",
    limited: "طلبات كثيرة. حاول بعد قليل.",
    error: "تعذّر الحجز. حاول مرة أخرى أو اتصل بنا.",
    closed: "الحجز من الموقع متوقف الآن. اتصل بنا أو راسلنا على واتساب.",
    map: "الخريطة",
    price: "السعر",
    minutes: "دقيقة",
    again: "حجز آخر",
    pickHint: "اختر الطبيب، وتظهر لك أقرب المواعيد المتاحة.",
    forOther: "الحجز لشخص آخر (ابني، زوجي، والدي…) — اكتب اسمه فوق",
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
  },
  en: {
    title: "Book a visit",
    loading: "Loading…",
    doctor: "Choose a doctor",
    doctorIs: "Doctor",
    branch: "Branch",
    service: "Service",
    anyService: "Consultation / not sure",
    day: "Choose a day",
    period: "Choose a period",
    time: "Choose a time",
    noDays: "No days are open for online booking right now.",
    request: "Send a request instead",
    details: "Your details",
    name: "Name",
    phone: "Mobile number",
    country: "Country code",
    book: "Confirm booking",
    send: "Send request",
    sending: "Booking…",
    booked: "Your visit is booked",
    urgent: "Urgent visit today",
    urgentUntil: "until",
    urgentFee: "Urgent visit fee",
    urgentNote: "You go in before the queue today. The fee is paid at the clinic.",
    urgentBooked: "Your urgent visit is booked",
    bookUrgent: "Book the urgent visit",
    requested: "We have your request",
    callBack: "We will confirm the time with a call or a message during working hours.",
    receptionConfirms: "The clinic will call you to confirm.",
    change: "To cancel or change, call us or write on WhatsApp.",
    when: "When",
    number: "Your number",
    est: "Your turn at about",
    taken: "That time was just taken. Please pick another.",
    invalidName: "Enter your name (at least 2 letters).",
    invalidPhone: "Enter a valid mobile number.",
    pickFirst: "Pick a day and a time first.",
    limited: "Too many requests. Try again in a moment.",
    error: "Could not book. Try again or call us.",
    closed: "Online booking is paused. Call us or write on WhatsApp.",
    map: "Map",
    price: "Price",
    minutes: "min",
    again: "Book another visit",
    pickHint: "Pick a doctor to see the nearest open times.",
    forOther: "Booking for someone else (my child, spouse, parent…) — type their name above",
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
  },
};

export function booking(s: Section, c: Ctx, anchor: string, opts: { compact?: boolean } = {}): string | null {
  const ui0 = BOOKING_UI[c.lang] ?? BOOKING_UI[c.def] ?? BOOKING_UI.en;
  // Fix round 2 (claims bound to facts): no WhatsApp number → the lines say «call us» only.
  const ui = c.data.whatsapp ? ui0 : Object.fromEntries(Object.entries(ui0).map(([k, v]) => [k, typeof v === "string" ? v.replace(/ أو راسلنا على واتساب| or write on WhatsApp/, "") : v])) as typeof ui0;
  const consentId = typeof s.content.consent === "string" && CONSENTS[s.content.consent] ? s.content.consent : DEFAULT_CONSENT;
  const items = Array.isArray(s.content.items) ? s.content.items.filter((x): x is string => typeof x === "string") : "all";
  const privacy = c.pages.some((p) => p.slug === "privacy") ? c.href("privacy") : null;
  const config = {
    page: c.page.slug,
    consent: consentId,
    consentText: pick(CONSENTS[consentId], c.lang, c.def).text,
    privacy,
    privacyLabel: c.ui.privacy,
    lang: c.lang,
    def: c.def,
    min: c.minSeconds,
    preview: c.preview,
    items,
    tel: c.tel,
    phone: c.phone,
    wa: c.whatsapp ? waUrl(c.whatsapp, c.pageCode ?? undefined) : null,
    waLabel: c.ui.whatsapp,
    days: c.ui.days,
    // Fix round 3: the day strip's cells are 56–64 px — short English names («Sat»), never «Saturda».
    daysShort: c.lang === "ar" ? c.ui.days : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"],
    months: c.ui.months,
    am: c.ui.am,
    pm: c.ui.pm,
    currency: c.ui.currency,
    ui,
    // Spec 026 gaps: the site's numerals for day and time labels; the compact (hero card) layout.
    nums: c.theme?.numerals === "arab" && c.lang === "ar" ? "arab" : "latn",
    compact: opts.compact === true,
  };
  // The fallback asks the same questions as a request form with doctor, service and day.
  const fallback: Section = {
    id: s.id,
    type: "form",
    version: 1,
    content: { ask_doctor: true, ask_service: true, ask_day: true, consent: consentId, button: s.content.button },
  };
  return `<div class="wrap"><div class="form-card bk">${head(c, s, ui.title)}<div class="bk-app" data-syn-booking data-config="${
    jsonAttr(config)
  }" hidden><p class="f-msg" role="status" aria-live="polite">${escHtml(ui.loading)}</p></div><div class="bk-fallback">${
    requestForm(fallback, c, anchor, { note: false })
  }</div></div></div>`;
}
