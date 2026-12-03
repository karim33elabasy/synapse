// Bold · home template (art-direction § 5 recipe A as a whole site): offer hero → trust band on black → services
// bento with prices → before / after cases → doctors with booking → reviews with numbers → booking → objections FAQ →
// WhatsApp and branches → the one centred CTA band. Alternating white / black / sunken, never two compositions alike.
import { bookingSec, ctaBand, themeTemplate } from "../template.ts";
import type { Design } from "../types.ts";
import { btn, col, d, el, eyebrow, lead, proof, row, sec, splitHead, T, orIf } from "../dsl.ts";
import { photo } from "./_kit.ts";
import { vh, vphoto } from "../clinical/_vert.ts";
import { trustBand } from "./trust_band.ts";
import { servicesBento } from "./services_bento.ts";
import { baPairs } from "./ba_pairs.ts";
import { doctorsRows } from "./doctors_rows.ts";
import { trustReviews } from "./trust_reviews.ts";
import { faqObjections } from "./faq_objections.ts";
import { contactWhatsapp } from "./contact_whatsapp.ts";

/**
 * Fix round 2 (critique P1-10/P1-11, «Bold home as its own composition»): a poster, not the landing hero again — the
 * H1 set across the whole width in oversized type, then a hard-edged block of the offer (the clinic's own price of its
 * check-up) beside a full-bleed photo with an offset accent slab. Offer-led: the price is the second thing read.
 */
const poster: Design = {
  key: "bold_home_poster", theme: "bold", category: "hero", pattern: "hero_offer",
  name: T("بوستر العرض", "Offer poster"), tags: ["هيرو", "عرض", "سعر", "hero", "offer", "poster"], vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 4 }, { cls: ["poster"] }), [
    row("1", [col([
      eyebrow("{clinic} · {branch}", "{clinic} · {branch}"),
      orIf(vh("h1", ["اعرف علاجك | {accent:من أول زيارة}.", "Know your treatment | {accent:from the first visit}."], {
        dental: ["ابتسامة أفتح | {accent:من أول زيارة}.", "A brighter smile | {accent:from the first visit}."],
        derma: ["بشرة أنضف | {accent:من أول جلسة}.", "Clearer skin | {accent:from the first session}."],
      }), "page_price", ["سعر واضح | {accent:من أول زيارة}.", "A clear price | {accent:from the first visit}."]),
    ], d({ gap: 4 }))]),
    row("5-7", [
      col([
        el("offer", { variant: "card", sticker: T("عرض", "Offer") }),
        orIf(lead("كشف، وبعده تعرف الخطة والتكلفة قبل أي خطوة. احجز على واتساب في دقيقة.", "A check-up, then the plan and the cost before any step. Book on WhatsApp in a minute."), "promise:written_plan", ["كشف وخطة مكتوبة وسعر واضح قبل أي خطوة. احجز على واتساب في دقيقة.", "A check-up, a written plan and a clear price before any step. Book on WhatsApp in a minute."]),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6 })),
      col([vphoto(photo("fyD9fsd5gs4", { ar: "1:1", mask: "none", phoneAr: "4:3" }), { dental: "Vx71zsOqtSU", derma: "aZliw_XDfUU" })], d({ valign: "start" })),
    ], d({ gap: 9 }, { stack: true, gap: 7 }, { gap: 6 })),
  ]),
};

/** Fix round 2 (P1-10): the home's services as big price rows — the name, a huge price, the arrow to book — no icon tiles. */
const servicesRows: Design = {
  ...servicesBento, key: "bold_services_rows", pattern: "list_ruled", name: T("الخدمات صفوف بالسعر الكبير", "Services as big price rows"),
  section: sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pad: "normal" }), [
    splitHead(["الخدمات", "Treatments"], ["اختار، {accent:واعرف السعر}.", "Choose, {accent:see the price}."], undefined,
      btn("كل الأسعار على واتساب", "All prices on WhatsApp", "@whatsapp", "outline", "md")),
    row("1", [col([el("services", { variant: "list_ruled", limit: 6, installments: T("تقسيط متاح", "Instalments available") }, { cls: ["poster"] })])]),
  ]),
};

export const homeNext = themeTemplate({
  theme: "bold", key: "bold_home", position: 4,
  name: ["جريء — عروض وإعلانات", "Bold — offers and ads"],
  description: ["تباين عالي: العرض في أول شاشة بسعر كبير، واتساب أولًا، أسعار واضحة، والحالات لما تضيفها.", "High contrast: the offer first with a big price, WhatsApp first, clear prices, and your cases once you add them."],
  header: { whatsapp: true },
  sections: [poster, trustBand, servicesRows, baPairs, doctorsRows, trustReviews, bookingSec(), faqObjections, contactWhatsapp,
    ctaBand("dark", "الخطوة الأولى كشف. {accent:احجز النهارده}.", "Start with a check-up. {accent:Book today}.")],
  footer: ["العروض بتخضع لتقييم الطبيب بعد الكشف. النتايج بتختلف من شخص للتاني.", "Offers are subject to the doctor's assessment. Results differ from person to person."],
  footerOpts: { variant: "dark" },
});
