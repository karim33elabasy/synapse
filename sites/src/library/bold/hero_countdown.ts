// Bold · hero_countdown: the Meta laser ad («3 جلسات ليزر بـ 900») as a page — the price is the H1, the countdown counts
// to the clinic's own end date (no date, no countdown: an honest offer never fakes urgency), the CTA pair is
// WhatsApp-first, the photo (or a stripe plate) at the end. Price and date are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { T, btn, col, d, el, ex, eyebrow, h, hint, ifSells, needs, row, sec, withFact } from "../dsl.ts";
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
        // Fix round 4 (CRITIQUE4 P0-2): laser named only while the clinic sells it.
        ifSells(eyebrow("بشرتك", "Your skin"), "laser", ["ليزر إزالة الشعر", "Laser hair removal"]),
        withFact(h("h1", "خطوة صغيرة | {accent:لبشرتك}.", "A small first step | {accent:for your skin}."), [
          ["service:laser+sold_price", ["ليزر لمنطقة صغيرة، | {accent:بسعر واضح}.", "Laser for a small area, | {accent:one clear price}."]],
          ["service:laser", ["ليزر لمنطقة صغيرة، | {accent:بخطوة صغيرة}.", "Laser for a small area, | {accent:a small first step}."]],
        ]),
        ex(el("offer", { variant: "band", title: T("3 جلسات لمنطقة صغيرة", "3 sessions, one small area"), price: 900, old_price: 1500, until: "2027-01-31", note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up.") })),
        needs(el("text", { text: T("لمنطقة صغيرة: تحت الدراع، الشنب أو الدقن.", "For a small area: underarms, upper lip or chin.") }, d({ fs: "lg", maxw: 560 })), "service:laser"),
        ex(el("countdown", { until: "2027-01-31T23:59", label: T("العرض بيخلص بعد", "The offer ends in"), ended: T("العرض خلص — اسألنا على العروض الجديدة", "This offer has ended — ask us about the next one") })),
        el("buttons", { items: [btn("احجز جلستك", "Book your session", "@book", "primary"), btn("احجز على واتساب", "Book on WhatsApp", "@whatsapp", "outline")], fallback: true }),
        hint("اكتب سعر عرضك وتاريخ انتهائه في كارت العرض والعدّاد، أو امسحهم.", "Type your offer's price and end date in the offer card and the countdown, or delete them."),
        fine("عدد الجلسات بيتحدد بعد الكشف.", "The number of sessions is set after the check-up."),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([photo("IgAa6frsVyQ", { ar: "4:5", phoneAr: "16:9", tabletAr: "16:9" })], d({ valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
