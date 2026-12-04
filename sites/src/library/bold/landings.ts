// Bold · the ad landing pages (art-direction § 5): the three recipes × two verticals — A «عرض → واتساب» (Meta price
// offer), B «طلب سعر» (Google search intent), C «استشارة مع الدكتور» (doctor-led) — for dental (whitening, implants,
// Hollywood smile) and derma (laser hair removal, laser prices by area, a skin-care package), plus the thank-you page.
// Phone-first: the offer, price and instalments with WhatsApp, call (action bar) and the short form in the first
// screens; trust right after; objections FAQ; the CTA repeated; no navigation (the site
// header without its menu: chrome `minimal`).
// Every price, date and package is an EXAMPLE the clinic replaces.
import type { Node, PageDraftV2 } from "../../catalog.ts";
import type { PageTemplate } from "../index.ts";
import type { Item } from "../dsl.ts";
import type { Design } from "../types.ts";
import { d, designPrefix, equipment, needs, p, T, withIds } from "../dsl.ts";
import { sells } from "../sell.ts";
import { doctorHero, faq, offerHero, priceHero, repeatForm, steps, thanks } from "./landing_parts.ts";
import { trustBand } from "./trust_band.ts";
import { baPairs } from "./ba_pairs.ts";
import { doctorsRows } from "./doctors_rows.ts";
import { trustReviews } from "./trust_reviews.ts";
import { faqObjections } from "./faq_objections.ts";
import { contactWhatsapp } from "./contact_whatsapp.ts";
import { ctaStrip } from "./cta_strip.ts";
import { offerSingle } from "./offer_single.ts";
import { offerTable } from "./offer_table.ts";
import { offerPackages } from "./offer_packages.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";

type S = [string, string];

/** A page of designs and page-own sections; a design used once keeps its library ids, a repeat gets page ids. */
function page(key: string, slug: string, name: S, desc: S, seo: S, parts: (Design | Item)[], kind: "landing" | "page" = "landing", match?: string, vertical = "", bundle = false): PageTemplate {
  const counter = { i: 0 };
  const seen = new Set<string>();
  const sections = parts.map((x) => {
    if ("key" in x) {
      const dz = x as Design;
      if (!seen.has(dz.key)) { seen.add(dz.key); return withIds(dz.section, designPrefix(dz.theme, dz.key)); }
      return withIds(dz.section, "s", counter);
    }
    return withIds(x as Item, "s", counter);
  }) as Node[];
  const draft: PageDraftV2 = {
    schema: 2, sections,
    page: { chrome: "minimal", seo_title: T(seo[0], seo[1]), ...(kind === "page" ? { noindex: true } : {}), ...(match ? sells(match, vertical, bundle) : {}) },
  };
  return {
    key, theme: "bold", kind, slug, name: T(name[0], name[1]), description: T(desc[0], desc[1]), title: T(seo[0], seo[1]),
    keys: parts.filter((x): x is Design => "key" in x).map((x) => x.key), draft,
  };
}

// ------------------------------------------------------------------------------------------------ dental
const whitening = page("p_bold_whitening", "whitening",
  ["إعلان تبييض الأسنان — عرض وواتساب", "Ad: teeth whitening — offer and WhatsApp"],
  ["وصفة A: العرض بسعر كبير في أول شاشة، فورم قصير، ثقة، حالات، أسئلة، فروع. أسعار مثال.", "Recipe A: the offer with a big price first, short form, trust, cases, FAQ, branches. Example prices."],
  ["عرض تبييض الأسنان بالليزر", "Laser whitening offer"],
  [offerHero({ eyebrow: ["تبييض الأسنان", "Teeth whitening"], h1: ["تبييض الأسنان، | {accent:بعد الكشف}.", "Teeth whitening, | {accent:after a check-up}."],
      h1p: ["{service}، | {accent:بعد الكشف}.", "{service}, | {accent:after a check-up}."], photo: "KzmhiJJ041M",
      title: ["جلسة تبييض + تنظيف وتلميع", "Whitening + scaling and polishing"], price: 1800, old: 2500, until: "2027-01-31" }),
    trustBand, baPairs, doctorsRows, trustReviews, faqObjections, ctaStrip, contactWhatsapp], "landing", "تبييض|whiten", "dental");

const implants = page("p_bold_implants", "implants",
  ["إعلان زراعة الأسنان — طلب سعر", "Ad: dental implants — price request"],
  ["وصفة B لبحث «زراعة أسنان سعر»: السعر يبدأ من، فورم جنب العنوان، جدول أسعار، خطوات، أطباء، أسئلة التكلفة. أسعار مثال.", "Recipe B for «implant price» searches: from-price, form beside, price table, steps, doctors, cost FAQ. Example prices."],
  ["زراعة الأسنان", "Dental implants"],
  [priceHero({ eyebrow: ["زراعة الأسنان", "Dental implants"], h1: ["زراعة الأسنان | {accent:من الكشف للتاج}.", "Dental implants, | {accent:check-up to crown}."],
      h1p: ["{service} | {accent:من الكشف للتاج}.", "{service}, | {accent:check-up to crown}."],
      lead: ["زرعة ودعامة وتاج، والسعر النهائي بتعرفه بعد الأشعة وقبل أي خطوة.", "Implant, abutment and crown; you know the final price after the X-ray, before any step."],
      title: ["زرعة + دعامة + تاج للسن", "Implant + abutment + crown, per tooth"], price: 16000, photo: "q1KLbswF70Y" }),
    trustBand, offerSingle, offerTable,
    steps(["من الكشف {accent:للتاج}.", "From check-up {accent:to crown}."], [
      ["الكشف والأشعة — وبعدهم الخطة والسعر", "Check-up and X-ray — then the plan and the price"],
      ["تركيب الزرعة — حوالي ساعة، ببنج موضعي", "Placing the implant — about an hour, local anaesthetic"],
      ["فترة التئام — مدتها بتختلف حسب العظم", "Healing — its length depends on the bone"],
      ["تركيب التاج النهائي", "Fitting the final crown"],
    ]),
    doctorsRows,
    faq(["أسئلة عن {accent:التكلفة}.", "Questions about {accent:cost}."], [
      [["ليه السعر بيختلف من حالة للتانية؟", "Why does the price vary?"], ["حسب نوع الزرعة وحالة العظم ولو محتاج تطعيم. بتعرف السعر النهائي بعد الأشعة وقبل أي خطوة.", "By implant type, bone and whether grafting is needed. You get the final price after the X-ray, before any step."]],
      [["الأشعة عليها فلوس؟", "Is the X-ray extra?"], ["بنقولك وإنت بتحجز لو الأشعة مع الكشف أو منفصلة وسعرها.", "We tell you when you book whether the X-ray is included or separate, and its price."]],
      [["لو معنديش عظم كفاية؟", "What if I lack bone?"], ["الطبيب هيشرحلك البدائل وسعر كل واحد قبل ما تقرر.", "The doctor explains the options and the price of each before you decide."]],
    ]),
    contactWhatsapp, repeatForm(["اعرف سعر {accent:حالتك}.", "Get {accent:your} price."])], "landing", "زراع|implant", "dental");

const hollywood = page("p_bold_hollywood", "hollywood-smile",
  ["إعلان ابتسامة هوليوود — استشارة مع الطبيب", "Ad: Hollywood smile — consultation with the doctor"],
  ["وصفة C: الطبيب في أول شاشة على الأسود، سعر الاستشارة، حالات، آراء، أسئلة. أسعار مثال.", "Recipe C: the doctor first on black, consultation price, cases, reviews, FAQ. Example prices."],
  ["ابتسامة هوليوود — استشارة وتصميم", "Hollywood smile — consultation and design"],
  [doctorHero({ eyebrow: ["ابتسامة هوليوود", "Hollywood smile"], h1: ["ابتسامة هوليوود {accent:على مقاسك}.", "A Hollywood smile, {accent:made to measure}."],
      h1p: ["{service} {accent:على مقاسك}.", "{service}, {accent:made to measure}."],
      lead: ["فينير أو لومينير حسب حالتك. بتشوف التصميم قبل ما تبدأ.", "Veneers or Lumineers as your case needs. You see the design before you start."],
      title: ["استشارة وتصميم ابتسامة", "Consultation and smile design"], price: 500,
      until: "2027-01-31", photo: "KzmhiJJ041M",
      formTitle: ["احجز الاستشارة", "Book the consultation"] }),
    trustBand, baPairs,
    doctorsSpotlight,
    trustReviews, faqObjections, ctaStrip, contactWhatsapp], "landing", "هوليو|فينير|لومينير|hollywood|veneer|lumineer", "dental");

// ------------------------------------------------------------------------------------------------ derma
const laser = page("p_bold_laser", "laser",
  ["إعلان ليزر إزالة الشعر — عرض وواتساب", "Ad: laser hair removal — offer and WhatsApp"],
  ["وصفة A: عرض الجلسات بسعر كبير في أول شاشة، فورم قصير، ثقة، باقات، حالات، أسئلة. أسعار مثال.", "Recipe A: the sessions offer with a big price first, short form, trust, packages, cases, FAQ. Example prices."],
  ["عرض ليزر إزالة الشعر", "Laser hair removal offer"],
  [offerHero({ eyebrow: ["ليزر إزالة الشعر", "Laser hair removal"], h1: ["ليزر إزالة الشعر، | {accent:بعد كشف للبشرة}.", "Laser hair removal, | {accent:after a skin check}."],
      h1p: ["{service}، | {accent:بعد كشف للبشرة}.", "{service}, | {accent:after a skin check}."],
      h1more: { "sold+promise:female_staff": ["{service}، | {accent:مع أخصائية}.", "{service}, | {accent:with a female specialist}."], "promise:female_staff": ["ليزر إزالة الشعر، | {accent:مع أخصائية}.", "Laser hair removal, | {accent:with a female specialist}."] }, photo: "IgAa6frsVyQ",
      title: ["3 جلسات لمنطقة صغيرة", "3 sessions, one small area"], price: 900, old: 1500, until: "2027-01-31" }),
    trustBand, offerPackages, baPairs, doctorsRows,
    faq(["قبل جلسة {accent:الليزر}.", "Before your {accent:laser} session."], [
      [["بيوجع؟", "Does it hurt?"], ["إحساس زي شدّة أستك خفيفة، وبيختلف حسب المنطقة والبشرة.", "Like a light rubber-band snap; it varies by area and skin."]],
      [["هحتاج كام جلسة؟", "How many sessions?"], ["عدد الجلسات والمسافة بينها بيتحددوا في الكشف، حسب المنطقة ولون الشعر.", "The number of sessions and the gap between them are set at the check-up, by area and hair colour."]],
      [["ينفع لبشرتي؟", "Is it right for my skin?"], ["بنكشف على نوع البشرة ولون الشعر الأول، ولو مش مناسب بنقولك.", "We check skin type and hair colour first, and tell you if it is not suitable."]],
      [["أعمل إيه قبل الجلسة؟", "How do I prepare?"], ["بنقولك تجهّز إزاي وإنت بتحجز: الحلاقة قبلها، ومن غير شمع أو نتف قبلها بفترة.", "We tell you how to prepare when you book: shave beforehand, and no waxing or plucking for a while before."]],
    ]),
    trustReviews, ctaStrip, contactWhatsapp], "landing", "ليزر|laser", "derma");

const laserPrices = page("p_bold_laser_prices", "laser-prices",
  ["إعلان أسعار الليزر — طلب سعر", "Ad: laser prices — price request"],
  ["وصفة B لبحث «سعر جلسة الليزر»: أسعار المناطق من قائمة العيادة، فورم جنب العنوان، خطوات، أسئلة التكلفة. أسعار مثال.", "Recipe B for «laser session price» searches: area prices from the clinic's list, form beside, steps, cost FAQ. Example prices."],
  ["أسعار ليزر إزالة الشعر", "Laser hair removal prices"],
  [priceHero({ eyebrow: ["أسعار الليزر", "Laser prices"], h1: ["جلسة الليزر {accent:لكل منطقة}.", "A laser session {accent:per area}."],
      h1p: ["{service} {accent:لكل منطقة}.", "{service}, {accent:per area}."],
      lead: ["السعر بيتحدد حسب المنطقة، وبتعرفه قبل الجلسة.", "Priced by area; you know it before the session."],
      after: [needs(p("الجلسة مع أخصائية.", "Your session is with a female specialist.", d({ fw: 600 })), "promise:female_staff"), equipment()],
      title: ["جلسة ليزر لمنطقة صغيرة", "A laser session, small area"], price: 350, photo: "IgAa6frsVyQ" }),
    offerTable, trustBand,
    steps(["من الكشف {accent:للجلسة}.", "From check-up {accent:to session}."], [
      ["كشف على البشرة ولون الشعر", "Skin and hair check"],
      ["تجربة على جزء صغير لو أول مرة", "A patch test the first time", "promise:patch_test"],
      ["الجلسة — مدتها حسب المنطقة", "The session — its length depends on the area"],
      ["الجلسة اللي بعدها — ميعادها بيتحدد معاك", "The next session — timed with you"],
    ]),
    doctorsRows,
    faq(["أسئلة عن {accent:السعر}.", "Questions about {accent:price}."], [
      [["السعر للجلسة ولا للباقة؟", "Per session or per package?"], ["الأسعار في الجدول للجلسة الواحدة، والباقات بتتحسب لوحدها. اسألنا عنها.", "The table is per session; packages are priced separately. Ask us."]],
      [["فيه رسوم كشف؟", "Is there a check-up fee?"], ["بنقولك رسوم الكشف وإنت بتحجز.", "We tell you the check-up fee when you book."]],
      [["لو المنطقة أكبر؟", "Larger areas?"], ["السعر بيتحدد حسب المساحة، وبتعرفه قبل الجلسة.", "Priced by size; you know it before the session."]],
    ]),
    contactWhatsapp, repeatForm(["اعرف سعر {accent:منطقتك}.", "Get the price for {accent:your area}."])], "landing", "ليزر|laser", "derma");

const skin = page("p_bold_skin", "skin-care",
  ["إعلان باقة العناية بالبشرة — استشارة مع الطبيبة", "Ad: skin-care package — consultation with the doctor"],
  ["وصفة C: الطبيبة وخطة البشرة في أول شاشة، سعر الباقة، خطوات، آراء، أسئلة. أسعار مثال.", "Recipe C: the doctor and a skin plan first, package price, steps, reviews, FAQ. Example prices."],
  ["باقة العناية بالبشرة", "Skin-care package"],
  [doctorHero({ eyebrow: ["العناية بالبشرة", "Skin care"], h1: ["خطة لبشرتك {accent:بعد الكشف}.", "A plan for your skin, {accent:after a check-up}."],
      h1p: ["{service} {accent:بعد الكشف}.", "{service}, {accent:after a check-up}."],
      lead: ["كشف وتحليل بشرة، وبعده جلسات حسب حالتك: تنظيف عميق، بيلينج أو ميزو.", "A check-up and skin analysis, then sessions for your skin: deep cleansing, peeling or mesotherapy."],
      title: ["كشف + 4 جلسات", "Check-up + 4 sessions"], price: 2400, old: 3200,
      until: "2027-01-31", photo: "-bRyA4PRPKg",
      formTitle: ["احجز كشف البشرة", "Book the skin check-up"] }),
    trustBand,
    steps(["إيه اللي {accent:هيحصل}.", "What {accent:happens}."], [
      ["كشف وتحليل بشرة", "A check-up and skin analysis"],
      ["خطة مكتوبة: الجلسات والمنتجات وسعرها", "A written plan: sessions, products and price", "promise:written_plan"],
      ["الجلسات، بمواعيد على حسب خطتك", "The sessions, timed to your plan"],
      ["صور قبل وبعد، بموافقتك بس", "Before / after photos, only with your consent"],
    ]),
    baPairs, trustReviews, faqObjections, ctaStrip, contactWhatsapp], "landing", "بشر|تقشير|تنظيف|ميزو|skin|peel|facial|meso", "derma", true);

const thankYou = page("p_bold_thanks", "thanks", ["صفحة شكرًا — جريء", "Thank-you page — Bold"],
  ["بعد الفورم: إيه اللي هيحصل، واتساب، الفروع. مخفية من جوجل.", "After the form: what happens next, WhatsApp, branches. Hidden from Google."],
  ["شكرًا", "Thank you"], [thanks()], "page");

export const LANDINGS: PageTemplate[] = [whitening, implants, hollywood, laser, laserPrices, skin, thankYou];
