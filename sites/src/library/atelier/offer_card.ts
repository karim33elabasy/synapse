// Atelier · offer card with what is included (art-direction § 4.6): an 8/4 split — the offer card (picture or arch
// plate, title, example price against the usual one, instalments line, WhatsApp «احجز العرض») and, beside it, a ruled
// list of what the offer includes and its conditions in small print. Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { T, col, d, el, ex, eyebrow, h, p, payments, row, sec } from "../dsl.ts";
import { pic } from "./kit.ts";
import { byV, stockProps, vh, vt } from "../clinical/_vert.ts";

const stock = (pic("44jaETSVX2I") as { props: Record<string, unknown> }).props.stock;

export const offerCard: Design = {
  key: "atelier_offer_card",
  theme: "atelier",
  category: "offer",
  pattern: "card",
  name: T("عرض بكارت وتفاصيله", "Offer card with what it includes"),
  tags: ["عرض", "سعر", "خصم", "باقة", "offer", "price", "discount", "package"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal" }), [
    row("1", [col([
      eyebrow("باقة", "Package"),
      vh("h2", ["خطوة {accent:صغيرة} للبداية.", "A {accent:small} first step."], { dental: ["خطوة {accent:صغيرة} لابتسامة أفتح.", "A {accent:small} step to a brighter smile."], derma: ["خطوة {accent:صغيرة} لبشرة أنضف.", "A {accent:small} step to clearer skin."] }),
    ], d({ gap: 4, maxw: 760 }))]),
    row("8-4", [
      col([byV(el("offer", {
        title: T("كشف وخطة علاج مكتوبة", "A check-up and a written plan"),
        body: T("كشف كامل مع الطبيب، وخطة مكتوبة بالخطوات والتكلفة، وزيارة متابعة.", "A full check-up with the doctor, a written plan with steps and cost, and a follow-up visit."),
        price: 900, old_price: 1200,
        note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up."),
        ...stockProps("E0xu1n9yiPk"), plate: "auto",
      }), {
        dental: { title: T("تنظيف وتلميع وجلسة تبييض", "Scaling and polishing and whitening"), body: T("جلسة واحدة حوالي ساعة ونص، بعد كشف بيأكد إن التبييض مناسب ليك.", "One visit of about ninety minutes, after an exam confirms whitening suits you."), price: 2400, old_price: 3200, stock, alt: T("كرسي أسنان أبيض جنب شباك", "A white dental chair by a window") },
        derma: { title: T("تنظيف بشرة عميق وجلسة نضارة", "Deep cleansing and a radiance session"), body: T("كشف بشرة قبل الجلسة، وبعدها تنظيف عميق وجلسة نضارة مناسبة لنوعها.", "A skin check first, then a deep cleanse and a radiance session suited to your skin."), price: 1600, old_price: 2100, ...stockProps("hCNMZ0F9XtE") },
      })]),
      ex(col([
        p("إيه اللي في العرض", "What is included", d({ fw: 500, color: "text" })),
        el("list", { icon: "check", items: [
          { text: vt("كشف كامل قبل أي خطوة", "A full exam before any step", { dental: ["كشف وصور للأسنان قبل البدء", "An exam and photos before we start"] }) },
          { text: vt("خطة مكتوبة بالتكلفة", "A written plan with its cost", { dental: ["تنظيف جير وتلميع", "Scaling and polishing"], derma: ["تنظيف بشرة عميق", "A deep skin cleanse"] }) },
          { text: vt("زيارة متابعة", "A follow-up visit", { dental: ["جلسة تبييض بالليزر", "A laser whitening session"], derma: ["جلسة نضارة", "A radiance session"] }) },
          { text: vt("متابعة على واتساب بعد الزيارة", "Follow-up on WhatsApp after the visit", { dental: ["زيارة متابعة بعد أسبوعين", "A follow-up visit two weeks later"], derma: ["زيارة متابعة بعد أسبوعين", "A follow-up visit two weeks later"] }) },
        ] }, { cls: ["hairline-list"] }),
        p("العرض لمريض واحد ولزيارة واحدة. الكشف بيحدد إذا كان مناسب ليك.", "One patient, one visit. The exam decides whether it suits you.", d({ fs: "sm", color: "muted" })),
        payments([]),
      ], d({ gap: 4, valign: "center" }))),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
