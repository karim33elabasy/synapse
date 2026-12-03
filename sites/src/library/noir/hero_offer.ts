// Noir · hero_offer (art-direction § 4.2.5, landing recipe A): the Hollywood-smile offer above the fold. Start: caps
// label, the thin / bold two-weight H1 with one champagne word, WhatsApp first, the clinic's numbers on hairlines; end:
// the offer card — example price in Instrument Serif against the usual one, the sticker, the instalments line.
// Prices are EXAMPLES the clinic replaces (the card's note says so).
import type { Design } from "../types.ts";
import { col, d, el, lead, proof, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { sellH1, sellOffer, sellPhoto } from "../sell.ts";

export const heroOffer: Design = {
  key: "noir_hero_offer",
  theme: "noir",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو ابتسامة هوليوود بسعر من بياناتك", "Hollywood smile hero with your own price"),
  tags: ["هيرو", "عرض", "هوليوود", "فينير", "إعلان", "hero", "offer", "hollywood smile", "veneers", "landing"],
  vertical: "dental",
  // Fix round 2 (P0-1): the two-weight H1 claims no price; the photo, «يبدأ من» the clinic's own veneers price (the
  // owner's offer lines once typed) and WhatsApp / call are in the first phone screen; the short form beside.
  section: sec({ anchor: "special" }, d({ pad: "airy" }, undefined, { pt: 6, pb: 9 }), [
    row("1", [col([
      el("eyebrow", { tag: T("فينير", "Veneers"), text: T("فينير إيماكس + تصميم ابتسامة رقمي", "E.max veneers + digital smile design") }),
      sellH1(["ابتسامة هوليوود | **بتصميم {accent:قبل} التنفيذ.**", "A Hollywood smile, | **designed {accent:before} it is made.**"],
        ["ابتسامة هوليوود | **من {price}.**", "A Hollywood smile | **from {price}.**"]),
    ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" }))]),
    row("7-5", [
      col([
        sellPhoto(pic("jbWCiZ6MU-c", { ar: "16:9", mask: "round", treat: "mono", plate: "grain" })),
        sellOffer({ title: ["فينير إيماكس — 10 أسنان", "E.max veneers — 10 teeth"], price: 32000, old: 40000 }),
        lead("جلسة تصميم رقمي تشوف فيها شكل ابتسامتك قبل ما نبدأ، وبعدها الخطة والتكلفة.",
          "A digital design session shows your smile before we start; then the plan and the cost.", d({ fs: "md", maxw: 560 })),
      ], d({ gap: 5 }, undefined, { gap: 4 })),
      col([el("form", {
        variant: "short_lead",
        title: T("احجز استشارة التصميم", "Book the design consultation"),
        intro: T("اسمك ورقمك بس. هنكلمك في مواعيد العيادة.", "Just your name and number. We call during clinic hours."),
        button: T("كلّموني", "Call me back"),
      }), proof(["doctors", "services", "branches"])], d({ valign: "start", gap: 6 })),
    ], d({ gap: 11, mt: 7 }, undefined, { gap: 7, mt: 5 })),
  ]),
};
