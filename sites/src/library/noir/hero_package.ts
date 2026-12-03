// Noir · package hero for a request-the-price ad (art-direction § 5 B): a 7/5 split — at the start the caps label, the
// two-weight H1, one line and the package as a text-only offer card (price, old price, instalments, the example note);
// at the end a short call-back form (name, phone) under a quiet title. No photo: the type and the offer are the hero.
import type { Design } from "../types.ts";
import { col, d, el, equipment, ex, lead, proof, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { sellH1, sellOffer, sellPhoto } from "../sell.ts";

export const heroPackage: Design = {
  key: "noir_hero_package",
  theme: "noir",
  category: "hero",
  pattern: "hero_booking",
  name: T("هيرو باقة مع نموذج قصير", "Package hero with a short form"),
  tags: ["هيرو", "باقة", "ليزر", "نموذج", "hero", "package", "laser", "form"],
  vertical: "derma",
  // Fix round 2 (P0-1): «يبدأ من» the clinic's own laser price, the owner's package lines once typed, a photo, WhatsApp
  // and call in the first phone screen; the call-back form beside (under it on a phone).
  section: sec({ anchor: "package" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("7-5", [
      col([
        // Fix round 4 (CRITIQUE4 P0-2): laser named only for a clinic that sells it.
        ex(el("eyebrow", { tag: T("ليزر", "Laser"), text: T("إزالة الشعر بالليزر", "Laser hair removal") })),
        sellH1(["جلسات | **على {accent:مقاس} بشرتك.**", "Sessions | **set to {accent:your} skin.**"], ["{service} | **على {accent:مقاس} بشرتك.**", "{service} | **set to {accent:your} skin.**"],
          { "service:laser": ["جلسات ليزر | **على {accent:مقاس} بشرتك.**", "Laser sessions | **set to {accent:your} skin.**"] }),
        sellPhoto(pic("CoISJ7mQmp0", { ar: "16:9", mask: "round", treat: "mono", plate: "grain" })),
        sellOffer({ title: ["6 جلسات — الرجلين كاملة", "6 sessions — full legs"], price: 9000, old: 12000 }),
        lead("الإعدادات بتتظبط على لون بشرتك وشعرك بعد الكشف.", "Settings are chosen for your skin and hair colour after an exam.", d({ fs: "md", maxw: 560 })),
        equipment(),
        proof(["doctors", "branches"]),
      ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([el("form", {
        variant: "short_lead",
        title: T("اعرف سعر منطقتك", "Get the price for your area"),
        intro: T("اسمك ورقمك بس. هنكلمك في مواعيد العيادة.", "Just your name and number. We call during clinic hours."),
        button: T("كلّموني", "Call me back"),
      })], { ...d({ valign: "center" }), cls: ["sticky-intro"] }),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
