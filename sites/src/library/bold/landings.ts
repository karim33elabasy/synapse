// Bold · the ad landing pages (art-direction § 5): the three recipes × two verticals — A «عرض → واتساب» (Meta price
// offer), B «طلب سعر» (Google search intent), C «استشارة مع الدكتور» (doctor-led) — for dental (whitening, implants,
// Hollywood smile) and derma (laser hair removal, laser prices by area, a skin-care package), plus the thank-you page.
// Phone-first: the offer, price and instalments with WhatsApp, call (action bar) and the short form in the first
// screens; trust right after; objections FAQ; the CTA repeated; no navigation (own header without a menu, chrome off).
// Every price, date and package is an EXAMPLE the clinic replaces.
import type { Node, PageDraftV2 } from "../../catalog.ts";
import type { PageTemplate } from "../index.ts";
import type { Item } from "../dsl.ts";
import type { Design } from "../types.ts";
import { designPrefix, T, withIds } from "../dsl.ts";
import { doctorHero, faq, offerHero, priceHero, repeatForm, steps, thanks } from "./landing_parts.ts";
import { headerLanding } from "./header_landing.ts";
import { footerOffer } from "./footer_offer.ts";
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
function page(key: string, slug: string, name: S, desc: S, seo: S, parts: (Design | Item)[], kind: "landing" | "page" = "landing"): PageTemplate {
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
    page: { chrome: "none", seo_title: T(seo[0], seo[1]), ...(kind === "page" ? { noindex: true } : {}) },
  };
  return {
    key, theme: "bold", kind, slug, name: T(name[0], name[1]), description: T(desc[0], desc[1]), title: T(seo[0], seo[1]),
    keys: parts.filter((x): x is Design => "key" in x).map((x) => x.key), draft,
  };
}

// ------------------------------------------------------------------------------------------------ dental
const whitening = page("p_bold_whitening", "whitening",
  ["إعلان تبييض الأسنان — عرض وواتساب", "Ad: teeth whitening — offer and WhatsApp"],
  ["وصفة A: السعر والتقسيط في أول شاشة، فورم قصير، ثقة، حالات، أسئلة، فروع. أسعار مثال.", "Recipe A: price and instalments first, short form, trust, cases, FAQ, branches. Example prices."],
  ["عرض تبييض الأسنان بالليزر", "Laser whitening offer"],
  [headerLanding,
    offerHero({ eyebrow: ["عرض ديسمبر · خصم 28%", "December offer · 28% off"], h1: ["تبييض بالليزر | {accent:بسعر واضح}.", "Laser whitening, | {accent:one clear price}."],
      title: ["جلسة تبييض + تنظيف وتلميع", "Whitening + scaling and polishing"], price: 1800, old: 2500,
      inst: ["أو 3 دفعات × 600 ج.م بدون فوايد — valU · InstaPay", "or 3 × 600 EGP, no interest — valU · InstaPay"], until: "2027-01-31", photo: "ySYocl8xMj4" }),
    trustBand, baPairs, doctorsRows, trustReviews, faqObjections, ctaStrip, contactWhatsapp, footerOffer]);

const implants = page("p_bold_implants", "implants",
  ["إعلان زراعة الأسنان — طلب سعر", "Ad: dental implants — price request"],
  ["وصفة B لبحث «زراعة أسنان سعر»: السعر يبدأ من والتقسيط، فورم جنب العنوان، جدول أسعار، خطوات، أطباء، أسئلة التكلفة. أسعار مثال.", "Recipe B for «implant price» searches: from-price and instalments, form beside, price table, steps, doctors, cost FAQ. Example prices."],
  ["زراعة الأسنان: السعر والتقسيط", "Dental implants: price and instalments"],
  [headerLanding,
    priceHero({ eyebrow: ["زراعة الأسنان", "Dental implants"], h1: ["زراعة الأسنان: {accent:السعر} قبل الكشف.", "Dental implants: {accent:the price} before the visit."],
      lead: ["زرعة ودعامة وتاج، بخطة وسعر مكتوبين بعد الأشعة.", "Implant, abutment and crown, with a written plan and price after the X-ray."],
      from: ["تبدأ من 16,000 ج.م للسن", "From 16,000 EGP per tooth"], pay: ["مقدم 4,000 والباقي تقسيط 12 شهر بدون فوايد", "4,000 down, the rest over 12 months, no interest"] }),
    trustBand, offerSingle, offerTable,
    steps(["من الكشف {accent:للتاج}.", "From check-up {accent:to crown}."], [
      ["كشف وأشعة بانوراما — نفس اليوم", "Check-up and panoramic X-ray — same day"],
      ["تركيب الزرعة — حوالي ساعة، ببنج موضعي", "Placing the implant — about an hour, local anaesthetic"],
      ["فترة التئام — من 2 لـ 4 شهور حسب العظم", "Healing — 2 to 4 months depending on the bone"],
      ["تركيب التاج النهائي ومتابعة", "Fitting the final crown and follow-up"],
    ]),
    doctorsRows,
    faq(["أسئلة عن {accent:التكلفة}.", "Questions about {accent:cost}."], [
      [["ليه السعر بيختلف من حالة للتانية؟", "Why does the price vary?"], ["حسب نوع الزرعة وحالة العظم ولو محتاج تطعيم. بتعرف السعر النهائي بعد الأشعة وقبل أي خطوة.", "By implant type, bone and whether grafting is needed. You get the final price after the X-ray, before any step."]],
      [["التقسيط إزاي؟", "How do instalments work?"], ["مقدم والباقي على 12 شهر عن طريق valU أو البنك، حسب الموافقة.", "A down payment and the rest over 12 months through valU or the bank, subject to approval."]],
      [["الأشعة عليها فلوس؟", "Is the X-ray extra?"], ["اكتب هنا سياسة عيادتك: مع الكشف أو منفصلة وبكام.", "Write your clinic's policy: included or separate, and the price."]],
      [["لو معنديش عظم كفاية؟", "What if I lack bone?"], ["الطبيب هيشرحلك البدائل وسعر كل واحد قبل ما تقرر.", "The doctor explains the options and the price of each before you decide."]],
    ]),
    contactWhatsapp, repeatForm(["اعرف سعر {accent:حالتك}.", "Get {accent:your} price."]), footerOffer]);

const hollywood = page("p_bold_hollywood", "hollywood-smile",
  ["إعلان ابتسامة هوليوود — استشارة مع الطبيب", "Ad: Hollywood smile — consultation with the doctor"],
  ["وصفة C: الطبيب في أول شاشة على الأسود، سعر الاستشارة والتقسيط، حالات، آراء، أسئلة. أسعار مثال.", "Recipe C: the doctor first on black, consultation price and instalments, cases, reviews, FAQ. Example prices."],
  ["ابتسامة هوليوود — استشارة وتصميم", "Hollywood smile — consultation and design"],
  [headerLanding,
    doctorHero({ eyebrow: ["ابتسامة هوليوود", "Hollywood smile"], h1: ["ابتسامتك {accent:بتصميم} الطبيب.", "Your smile, {accent:designed} by the doctor."],
      lead: ["فينير أو لومينير حسب حالتك. بتشوف التصميم قبل ما تبدأ.", "Veneers or Lumineers as your case needs. You see the design before you start."],
      title: ["استشارة وتصميم ابتسامة", "Consultation and smile design"], price: 500,
      inst: ["بتتخصم لو كمّلت · الفينير تقسيط 12 شهر", "Deducted if you go ahead · veneers over 12 months"], until: "2027-01-31", photo: "KzmhiJJ041M",
      formTitle: ["احجز الاستشارة", "Book the consultation"] }),
    trustBand, baPairs,
    doctorsSpotlight,
    trustReviews, faqObjections, ctaStrip, contactWhatsapp, footerOffer]);

// ------------------------------------------------------------------------------------------------ derma
const laser = page("p_bold_laser", "laser",
  ["إعلان ليزر إزالة الشعر — عرض وواتساب", "Ad: laser hair removal — offer and WhatsApp"],
  ["وصفة A: «3 جلسات بـ 900» في أول شاشة، فورم قصير، ثقة، باقات، حالات، أسئلة. أسعار مثال.", "Recipe A: «3 sessions for 900» first, short form, trust, packages, cases, FAQ. Example prices."],
  ["عرض ليزر إزالة الشعر", "Laser hair removal offer"],
  [headerLanding,
    offerHero({ eyebrow: ["عرض الشتا · لحد 31 يناير", "Winter offer · to 31 January"], h1: ["3 جلسات ليزر | {accent:بـ 900} جنيه.", "3 laser sessions | {accent:for 900} EGP."],
      title: ["3 جلسات لمنطقة صغيرة", "3 sessions, one small area"], price: 900, old: 1500,
      inst: ["أو 300 ج.م × 3 شهور — valU · InstaPay", "or 300 EGP × 3 months — valU · InstaPay"], until: "2027-01-31", photo: "IgAa6frsVyQ" }),
    trustBand, offerPackages, baPairs, doctorsRows,
    faq(["قبل جلسة {accent:الليزر}.", "Before your {accent:laser} session."], [
      [["بيوجع؟", "Does it hurt?"], ["إحساس زي شدّة أستك خفيفة، والجهاز فيه تبريد. بيختلف حسب المنطقة.", "Like a light rubber-band snap, with cooling. It varies by area."]],
      [["هحتاج كام جلسة؟", "How many sessions?"], ["أغلب الناس من 6 لـ 8 جلسات، كل 4–6 أسابيع. الأخصائية بتحدد بعد الكشف.", "Most people 6 to 8, every 4–6 weeks. Set after the check-up."]],
      [["ينفع لبشرتي؟", "Is it right for my skin?"], ["بنكشف على نوع البشرة ولون الشعر الأول، ولو مش مناسب بنقولك.", "We check skin type and hair colour first, and tell you if it is not suitable."]],
      [["أعمل إيه قبل الجلسة؟", "How do I prepare?"], ["احلق المنطقة قبلها بيوم، ومن غير شمع أو نتف 4 أسابيع قبلها.", "Shave the day before; no waxing or plucking for 4 weeks before."]],
      [["التقسيط إزاي؟", "How do instalments work?"], ["على 3 شهور عن طريق valU، أو ادفع InstaPay أو كاش.", "Over 3 months via valU, or pay by InstaPay or cash."]],
    ]),
    trustReviews, ctaStrip, contactWhatsapp, footerOffer]);

const laserPrices = page("p_bold_laser_prices", "laser-prices",
  ["إعلان أسعار الليزر — طلب سعر", "Ad: laser prices — price request"],
  ["وصفة B لبحث «سعر جلسة الليزر»: أسعار المناطق من قائمة العيادة، فورم جنب العنوان، خطوات، أسئلة التكلفة. أسعار مثال.", "Recipe B for «laser session price» searches: area prices from the clinic's list, form beside, steps, cost FAQ. Example prices."],
  ["أسعار ليزر إزالة الشعر", "Laser hair removal prices"],
  [headerLanding,
    priceHero({ eyebrow: ["أسعار الليزر", "Laser prices"], h1: ["سعر جلسة الليزر {accent:لكل منطقة}.", "Laser session price {accent:per area}."],
      lead: ["جهاز ديود، والجلسة مع أخصائية. الأسعار تحت لكل منطقة.", "Diode laser, with a specialist. Prices per area below."],
      from: ["الجلسة تبدأ من 350 ج.م", "Sessions from 350 EGP"], pay: ["باقات بالتقسيط على 3–6 شهور بدون فوايد", "Packages over 3–6 months, no interest"] }),
    offerTable, trustBand,
    steps(["من الكشف {accent:للجلسة}.", "From check-up {accent:to session}."], [
      ["كشف على البشرة ولون الشعر — 15 دقيقة", "Skin and hair check — 15 minutes"],
      ["تجربة على جزء صغير لو أول مرة", "A patch test the first time"],
      ["الجلسة — من 10 لـ 45 دقيقة حسب المنطقة", "The session — 10 to 45 minutes by area"],
      ["الجلسة اللي بعدها بعد 4–6 أسابيع", "The next one after 4–6 weeks"],
    ]),
    doctorsRows,
    faq(["أسئلة عن {accent:السعر}.", "Questions about {accent:price}."], [
      [["السعر للجلسة ولا للباقة؟", "Per session or per package?"], ["الأسعار في الجدول للجلسة الواحدة. الباقات أوفر وبتتقسط.", "The table is per session. Packages cost less and can be paid in instalments."]],
      [["فيه رسوم كشف؟", "Is there a check-up fee?"], ["اكتب هنا سياسة عيادتك في رسوم الكشف.", "Write your clinic's check-up fee policy here."]],
      [["لو المنطقة أكبر؟", "Larger areas?"], ["السعر بيتحدد حسب المساحة، وبتعرفه قبل الجلسة.", "Priced by size; you know it before the session."]],
    ]),
    contactWhatsapp, repeatForm(["اعرف سعر {accent:منطقتك}.", "Get the price for {accent:your area}."]), footerOffer]);

const skin = page("p_bold_skin", "skin-care",
  ["إعلان باقة العناية بالبشرة — استشارة مع الطبيبة", "Ad: skin-care package — consultation with the doctor"],
  ["وصفة C: الطبيبة وخطة البشرة في أول شاشة، سعر الباقة والتقسيط، خطوات، آراء، أسئلة. أسعار مثال.", "Recipe C: the doctor and a skin plan first, package price and instalments, steps, reviews, FAQ. Example prices."],
  ["باقة العناية بالبشرة", "Skin-care package"],
  [headerLanding,
    doctorHero({ eyebrow: ["باقة البشرة", "Skin package"], h1: ["خطة لبشرتك {accent:من الطبيبة}.", "A plan for your skin, {accent:from the doctor}."],
      lead: ["كشف وتحليل بشرة، و4 جلسات حسب حالتك: تنظيف عميق، بيلينج أو ميزو.", "A check-up and skin analysis, then 4 sessions for your skin: deep cleansing, peeling or mesotherapy."],
      title: ["كشف + 4 جلسات", "Check-up + 4 sessions"], price: 2400, old: 3200,
      inst: ["أو 600 ج.م × 4 شهور بدون فوايد", "or 600 EGP × 4 months, no interest"], until: "2027-01-31", photo: "-bRyA4PRPKg",
      formTitle: ["احجز كشف البشرة", "Book the skin check-up"] }),
    trustBand,
    steps(["إيه اللي {accent:هيحصل}.", "What {accent:happens}."], [
      ["كشف وتحليل بشرة مع الطبيبة", "A check-up and skin analysis with the doctor"],
      ["خطة مكتوبة: الجلسات والمنتجات وسعرها", "A written plan: sessions, products and price"],
      ["4 جلسات، كل أسبوعين", "4 sessions, every two weeks"],
      ["متابعة وصور قبل وبعد بموافقتك", "Follow-up and before / after photos, with your consent"],
    ]),
    baPairs, trustReviews, faqObjections, ctaStrip, contactWhatsapp, footerOffer]);

const thankYou = page("p_bold_thanks", "thanks", ["صفحة شكرًا — جريء", "Thank-you page — Bold"],
  ["بعد الفورم: إيه اللي هيحصل، واتساب، الفروع. مخفية من جوجل.", "After the form: what happens next, WhatsApp, branches. Hidden from Google."],
  ["شكرًا", "Thank you"], [headerLanding, thanks(), footerOffer], "page");

export const LANDINGS: PageTemplate[] = [whitening, implants, hollywood, laser, laserPrices, skin, thankYou];
