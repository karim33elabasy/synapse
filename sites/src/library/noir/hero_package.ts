// Noir · package hero for a request-the-price ad (art-direction § 5 B): a 7/5 split — at the start the caps label, the
// two-weight H1, one line and the package as a text-only offer card (price, old price, instalments, the example note);
// at the end a short call-back form (name, phone) under a quiet title. No photo: the type and the offer are the hero.
import type { Design } from "../types.ts";
import { col, d, el, h, lead, payments, proof, row, sec, T } from "../dsl.ts";

export const heroPackage: Design = {
  key: "noir_hero_package",
  theme: "noir",
  category: "hero",
  pattern: "hero_booking",
  name: T("هيرو باقة مع نموذج قصير", "Package hero with a short form"),
  tags: ["هيرو", "باقة", "ليزر", "نموذج", "تقسيط", "hero", "package", "laser", "form", "instalments"],
  vertical: "derma",
  section: sec({ anchor: "package" }, d({ pad: "normal" }, undefined, { pt: 11 }), [
    row("7-5", [
      col([
        el("eyebrow", { tag: T("باقة", "Package"), text: T("إزالة الشعر بالليزر", "Laser hair removal") }),
        h("h1", "6 جلسات ليزر، | **بسعر {accent:مكتوب} من الأول.**", "Six laser sessions, | **a price {accent:written} up front.**"),
        lead("جهاز ديود بتبريد، وإعدادات بتتظبط على لون بشرتك وشعرك بعد كشف وتجربة صغيرة.", "A cooled diode device, set for your skin and hair colour after an exam and a patch test."),
        el("offer", {
          variant: "card",
          title: T("6 جلسات — الرجلين كاملة", "6 sessions — full legs"),
          body: T("كشف وتجربة صغيرة مجانًا قبل أول جلسة، وجلسة كل 4–6 أسابيع.", "A free exam and patch test before the first session; one session every 4–6 weeks."),
          price: 9000, old_price: 12000, sticker: T("-25%", "-25%"),
          installments: T("أو 1,500 ج.م شهريًا على 6 شهور", "or EGP 1,500 a month over 6 months"),
          note: T("الأسعار هنا مثال؛ السعر النهائي بيتحدد بعد الكشف.", "Prices here are an example; the final price is set after the exam."),
        }),
        payments(),
        proof(["doctors", "branches"]),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([el("form", {
        variant: "short_lead",
        title: T("اعرف سعر منطقتك", "Get the price for your area"),
        intro: T("اسمك ورقمك بس. هنكلمك في مواعيد العيادة.", "Just your name and number. We call during clinic hours."),
        button: T("كلّموني", "Call me back"),
      })], { ...d({ valign: "center" }), cls: ["sticky-intro"] }),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
