// Atelier · hero_offer (art-direction § 4.2.5, landing recipe A): the offer above the fold, calmly. Start: what the
// offer is in one Naskh line, why it is safe, WhatsApp first; end: the offer card with the example price struck
// against the usual one and the instalments line. The prices are EXAMPLES the clinic replaces (the note says so).
// The eyebrow and the CTA name the treatment, not «عرض الشهر» / «احجز العرض»: the offer card hides until confirmed.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, ifSells, ifSellsProps, lead, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { sellH1, sellOffer, sellPhoto } from "../sell.ts";

export const heroOffer: Design = {
  key: "atelier_hero_offer",
  theme: "atelier",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو عرض بسعر من بياناتك", "Offer hero with your own price"),
  tags: ["هيرو", "عرض", "سعر", "إعلان", "واتساب", "hero", "offer", "price", "ads", "landing"],
  vertical: "dental",
  // Fix round 2 (P0-1): the price comes from the clinic's own whitening service («يبدأ من»), the offer lines from the
  // owner's offer; the H1 claims no price; photo, price, WhatsApp / call fit the first phone screen, the form beside.
  section: sec({ anchor: "special" }, d({ pad: "airy" }, undefined, { pt: 4, pb: 9 }), [
    row("7-5", [
      col([
        // Fix round 4 (CRITIQUE4 P0-2): the treatment's words only while the clinic sells whitening.
        ifSells(eyebrow("{clinic} · {branch}", "{clinic} · {branch}"), "whitening", ["تبييض الأسنان · {branch}", "Teeth whitening · {branch}"]),
        sellH1(["ابتسامة أفتح، | {accent:بعد} كشف.", "A brighter smile, | {accent:after} a check-up."], ["{service}: | ابتسامة أفتح {accent:بعد} كشف.", "{service}: | a brighter smile {accent:after} a check-up."]),
        sellPhoto(pic("QA9fRIi6sFw", { ar: "16:9", mask: "round" })),
        ifSellsProps(sellOffer({ title: ["كشف وتنظيف", "Exam and scaling"], price: 2400, old: 3200 }), "whitening", { title: T("تنظيف وتبييض", "Scaling and whitening") }),
        ifSells(lead("كشف، وتنظيف وتلميع لو الدكتور شاف إنك محتاجهم — والخطوة الجاية بتتقال قبلها.",
          "An exam, then scaling and polishing if the dentist finds you need them — the next step is said first.", d({ fs: "md", maxw: 560 })), "whitening",
          ["كشف، تنظيف وتلميع، وبعدهم جلسة تبييض — لو الدكتور شاف إن سنانك ولثتك مناسبين.", "An exam, scaling and polishing, then a whitening session — if the dentist finds your teeth and gums suit it."]),
      ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([ifSellsProps(el("form", {
        variant: "short_lead",
        title: T("احجز كشفك", "Book your exam"),
        intro: T("الاسم والرقم، وهنكلمك نأكد الميعاد.", "Your name and number; we call to confirm."),
      }), "whitening", { title: T("احجز جلسة التبييض", "Book the whitening visit") })], d({ valign: "center", gap: 5 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
