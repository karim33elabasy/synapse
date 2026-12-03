// Atelier · a skin-care package offer (art-direction § 4.6 with § 5 B): a 5/7 split — a natural-light still life of an
// amber dropper at the start (the arch plate without it), and at the end the eyebrow, a Naskh H2, a text-only offer
// card (package price, old price, instalments, the example note) and a short «what's included» hairline list.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, payments, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const offerSkin: Design = {
  key: "atelier_offer_skin",
  theme: "atelier",
  category: "offer",
  pattern: "package",
  name: T("باقة جلسات بشرة بالتقسيط", "Skin-session package with instalments"),
  tags: ["عرض", "باقة", "بشرة", "تقسيط", "جلدية", "offer", "package", "skin", "instalments", "derma"],
  vertical: "derma",
  section: sec({ anchor: "package" }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([pic("Mxy5gokl8mE", { ar: "4:5", mask: "arch", plate: "arch", phoneAr: "3:2" })]),
      col([
        eyebrow("باقة الشهر", "This month's package"),
        h("h2", "4 جلسات نضارة، | {accent:بخطة} من أول جلسة.", "Four glow sessions, | {accent:planned} from the first."),
        el("offer", {
          variant: "card",
          title: T("هيدرافيشال + تقشير خفيف — 4 جلسات", "HydraFacial + light peel — 4 sessions"),
          body: T("كشف بالجهاز قبل أول جلسة، وجلسة كل أسبوعين، ومتابعة على واتساب بين الجلسات.", "A device skin check first, a session every two weeks and WhatsApp follow-up in between."),
          price: 4800, old_price: 6000, sticker: T("-20%", "-20%"),
          installments: T("أو 800 ج.م شهريًا على 6 شهور", "or EGP 800 a month over 6 months"),
          note: T("الأسعار هنا مثال؛ السعر النهائي بيتحدد بعد الكشف.", "Prices here are an example; the final price is set after the exam."),
        }),
        payments(),
        el("list", { icon: "check", items: [
          { text: T("المنتجات المستخدمة بتتقالك بالاسم", "The products used are named for you") },
          { text: T("لو بشرتك مش مناسبة للتقشير بنغيّر الخطة قبل ما تدفع", "If your skin is not ready for a peel, we change the plan before you pay") },
        ] }, { cls: ["hairline-list"] }),
      ], d({ gap: 6 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
