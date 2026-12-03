// Bold · hero_countdown: the Meta laser ad («3 جلسات ليزر بـ 900») as a page — the price is the H1, the countdown counts
// to the clinic's own end date (no date, no countdown: an honest offer never fakes urgency), the CTA pair is
// WhatsApp-first, the photo (or a stripe plate) at the end. Price and date are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { btn, col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { fine, photo } from "./_kit.ts";

export const heroCountdown: Design = {
  key: "bold_hero_countdown",
  theme: "bold",
  category: "hero",
  pattern: "hero_countdown",
  name: T("هيرو العرض بعدّ تنازلي", "Offer hero with a countdown"),
  tags: ["هيرو", "عرض", "عد تنازلي", "ليزر", "سعر", "hero", "offer", "countdown", "laser", "price"],
  vertical: "derma",
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
    row("7-5", [
      col([
        eyebrow("لحد 31 يناير", "Until 31 January"),
        h("h1", "3 جلسات ليزر | {accent:بـ 900} جنيه.", "3 laser sessions | {accent:for 900} EGP."),
        el("text", { text: T("لمنطقة صغيرة: تحت الدراع، الشنب أو الدقن. جهاز ديود، والجلسة مع أخصائية.", "One small area: underarms, upper lip or chin. Diode laser, with a specialist.") }, d({ fs: "lg", maxw: 560 })),
        el("countdown", { until: "2027-01-31T23:59", label: T("العرض بيخلص بعد", "The offer ends in"), ended: T("العرض خلص — اسألنا على العروض الجديدة", "This offer has ended — ask us about the next one") }),
        el("buttons", { items: [btn("احجز العرض", "Book the offer", "@book", "primary"), btn("احجز على واتساب", "Book on WhatsApp", "@whatsapp", "outline")], fallback: true }),
        fine("* السعر والتاريخ مثال — اكتب عرض عيادتك. عدد الجلسات بيتحدد بعد الكشف.", "* Example price and date — type your clinic's offer. The number of sessions is set after the check-up."),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([photo("IgAa6frsVyQ", { ar: "4:5", phoneAr: "16:9", tabletAr: "16:9" })], d({ valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
