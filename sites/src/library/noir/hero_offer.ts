// Noir · hero_offer (art-direction § 4.2.5, landing recipe A): the Hollywood-smile offer above the fold. Start: caps
// label, the thin / bold two-weight H1 with one champagne word, WhatsApp first, the clinic's numbers on hairlines; end:
// the offer card — example price in Instrument Serif against the usual one, the sticker, the instalments line.
// Prices are EXAMPLES the clinic replaces (the card's note says so).
import type { Design } from "../types.ts";
import { col, d, el, ex, ifSellsProps, lead, needs, p, proof, row, sec, T } from "../dsl.ts";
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
      // Fix round 4 (CRITIQUE4 P0-2): the tag eyebrow is the template's example; «ابتسامة هوليوود» only for a clinic
      // that sells veneers (the H1's base is a neutral smile line).
      ex(el("eyebrow", { tag: T("فينير", "Veneers"), text: T("ابتسامة هوليوود · {branch}", "Hollywood smile · {branch}") })),
      sellH1(["ابتسامة متصممة | **بخطة {accent:قبل} التنفيذ.**", "A designed smile, | **planned {accent:before} it is made.**"],
        ["{service} | **بخطة {accent:قبل} التنفيذ.**", "{service}, | **planned {accent:before} it is made.**"],
        { "service:veneers+promise:smile_design": ["ابتسامة هوليوود | **بتصميم {accent:قبل} التنفيذ.**", "A Hollywood smile, | **designed {accent:before} it is made.**"],
          "service:veneers": ["ابتسامة هوليوود | **بخطة {accent:قبل} التنفيذ.**", "A Hollywood smile, | **planned {accent:before} it is made.**"] }),
    ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" }))]),
    row("7-5", [
      col([
        sellPhoto(pic("jbWCiZ6MU-c", { ar: "16:9", mask: "round", treat: "mono", plate: "grain" })),
        ifSellsProps(sellOffer({ title: ["تصميم ابتسامة", "Smile design"], price: 32000, old: 40000 }), "veneers", { title: T("فينير — 10 أسنان", "Veneers — 10 teeth") }),
        lead("استشارة مع الدكتور تعرف فيها الخطة والتكلفة قبل ما تبدأ.",
          "A consultation with the doctor: the plan and the cost before you start.", d({ fs: "md", maxw: 560 })),
        needs(p("جلسة تصميم رقمي تشوف فيها شكل ابتسامتك قبل التنفيذ.", "A digital design session shows your smile before anything is made.", d({ fs: "sm", color: "muted" })), "promise:smile_design"),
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
