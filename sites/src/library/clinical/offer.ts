// Clinical · offer card (art-direction § 4.6; fix round): a visit package per vertical — what it includes, the price as
// typography with the old price struck, WhatsApp «احجز العرض» + book; the grid plate with the price numeral at the end (no equipment stock). The price is the
// template's EXAMPLE (core hides the offer on publish until the owner confirms it; the section then collapses).
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";
import { byV } from "./_vert.ts";

export const offer: Design = {
  key: "clinical_offer_checkup",
  theme: "clinical",
  category: "offer",
  pattern: "card",
  name: T("باقة زيارة بسعر واحد", "A visit package at one price"),
  tags: ["عرض", "باقة", "سعر", "خصم", "offer", "package", "price"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العروض", "Offers"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["باقة", "Package"], ["زيارة واحدة، | {accent:بسعر واحد}.", "One visit, | {accent:one price}."],
      ["كل اللي في الباقة مكتوب قدامك، والسعر النهائي بيتأكد عند الحجز.", "Everything in the package is written down; the final price is confirmed when you book."]),
    row("1", [col([byV(el("offer", {
      title: T("كشف استشاري وزيارة متابعة", "Consultant visit and a follow-up visit"),
      body: T("كشف كامل مع الاستشاري، خطة مكتوبة بالتكلفة، وزيارة متابعة خلال أسبوعين.", "A full visit with the consultant, a written plan with its cost, and a follow-up visit within two weeks."),
      price: 600, old_price: 800,
      note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up."),
      plate: "grid",
    }), {
      dental: { title: T("كشف وتنظيف جير وتلميع", "Check-up and scaling and polish"), body: T("كشف وأشعة صغيرة لو محتاج، تنظيف جير وتلميع، وخطة علاج مكتوبة بالتكلفة.", "A check-up with a small X-ray if needed, scaling and polish, and a written treatment plan with its cost."), price: 700, old_price: 950 },
      derma: { title: T("كشف جلدية وجلسة تنظيف بشرة", "Skin consultation and a facial cleansing session"), body: T("كشف مع أخصائي الجلدية، تحليل نوع البشرة، وجلسة تنظيف عميق.", "A visit with the dermatologist, a skin-type assessment and a deep-cleansing session."), price: 900, old_price: 1200 },
      general: { title: T("كشف باطنة وتحاليل أساسية", "Internal medicine visit and core lab tests"), body: T("كشف عند استشاري باطنة، صورة دم كاملة، سكر تراكمي، وظائف كلى وكبد، ومتابعة النتايج مع الدكتور.", "A visit with an internal medicine consultant, full blood count, HbA1c, kidney and liver function, and a results review with the doctor."), price: 850, old_price: 1200 },
    })])], d({ mt: 9 }, undefined, { mt: 6 })),
  ]),
};
