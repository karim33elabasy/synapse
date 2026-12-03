// Atelier · offer card with what is included (art-direction § 4.6): an 8/4 split — the offer card (picture or arch
// plate, title, example price against the usual one, instalments line, WhatsApp «احجز العرض») and, beside it, a ruled
// list of what the offer includes and its conditions in small print. Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, payments, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

const stock = (pic("44jaETSVX2I") as { props: Record<string, unknown> }).props.stock;

export const offerCard: Design = {
  key: "atelier_offer_card",
  theme: "atelier",
  category: "offer",
  pattern: "card",
  name: T("عرض بكارت وتفاصيله", "Offer card with what it includes"),
  tags: ["عرض", "سعر", "تقسيط", "خصم", "offer", "price", "instalments", "discount"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal" }), [
    row("1", [col([
      eyebrow("عرض الشهر", "This month"),
      h("h2", "خطوة {accent:صغيرة} لابتسامة أفتح.", "A {accent:small} step to a brighter smile."),
    ], d({ gap: 4, maxw: 760 }))]),
    row("8-4", [
      col([el("offer", {
        title: T("تنظيف وتلميع + جلسة تبييض", "Scaling and polishing + whitening"),
        body: T("جلسة واحدة حوالي ساعة ونص، بعد كشف بيأكد إن التبييض مناسب ليك.", "One visit of about ninety minutes, after an exam confirms whitening suits you."),
        price: 2400, old_price: 3200,
        installments: T("أو 400 ج.م شهريًا على 6 شهور", "or EGP 400 a month over 6 months"),
        note: T("الأسعار هنا مثال؛ السعر النهائي بيتحدد بعد الكشف.", "Prices shown are an example; the final price is set after the exam."),
        stock, alt: T("كرسي أسنان أبيض جنب شباك", "A white dental chair by a window"), plate: "auto",
      })]),
      col([
        p("إيه اللي في العرض", "What is included", d({ fw: 500, color: "text" })),
        el("list", { icon: "check", items: [
          { text: T("كشف وصور للأسنان قبل البدء", "An exam and photos before we start") },
          { text: T("تنظيف جير وتلميع", "Scaling and polishing") },
          { text: T("جلسة تبييض بالليزر", "A laser whitening session") },
          { text: T("زيارة متابعة بعد أسبوعين", "A follow-up visit two weeks later") },
        ] }, { cls: ["hairline-list"] }),
        p("العرض لمريض واحد ولزيارة واحدة. التبييض مش مناسب لكل الحالات، والكشف بيحدد ده.", "One patient, one visit. Whitening does not suit every case; the exam decides.", d({ fs: "sm", color: "muted" })),
        payments(),
      ], d({ gap: 4, valign: "center" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
