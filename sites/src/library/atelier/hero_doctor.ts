// Atelier · hero_doctor (art-direction § 4.2.4): for a single-doctor practice. Start: a promise in the doctor's voice,
// three ruled commitments and the CTA pair; end: the clinic's first doctor as a tall 4:5 portrait card (their photo, or
// the mono plate with their initial — never a stock face). Phone: the text first, the portrait under it.
import type { Design } from "../types.ts";
import { col, ctas, d, el, eyebrow, h, lead, row, sec, T } from "../dsl.ts";

export const heroDoctor: Design = {
  key: "atelier_hero_doctor",
  theme: "atelier",
  category: "hero",
  pattern: "hero_doctor",
  name: T("هيرو الطبيب المعالج", "Single-doctor hero"),
  tags: ["هيرو", "طبيب", "دكتور واحد", "عيادة خاصة", "hero", "doctor", "single doctor", "portrait"],
  vertical: null,
  section: sec({ anchor: "doctor-top" }, d({ pad: "airy" }, undefined, { pt: 6, pb: 9 }), [
    row("7-5", [
      col([
        eyebrow("عيادة بمواعيد مسبقة · {branch}", "By appointment · {branch}"),
        h("h1", "دكتور واحد يتابعك | من {accent:الكشف} للنتيجة.", "One doctor with you | from {accent:exam} to result."),
        lead("مش هتتنقل بين أطباء. نفس الدكتور اللي كشف عليك هو اللي بيعمل الخطة وبيتابع كل جلسة.",
          "No passing between doctors: the one who examines you writes the plan and follows every session."),
        el("list", { icon: "check", items: [
          { text: T("خطة مكتوبة بالخطوات والتكلفة قبل ما نبدأ", "A written plan with steps and cost before we start") },
          { text: T("نفس الدكتور في كل جلسة، بمواعيد ثابتة", "The same doctor at every session, at fixed times") },
          { text: T("متابعة بعد العلاج برسالة على واتساب", "Follow-up after treatment by WhatsApp") },
        ] }, { cls: ["hairline-list"], desktop: { maxw: 560 } }),
        ctas("احجز مع الدكتور", "Book with the doctor"),
      ], d({ gap: 6, valign: "center" }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([el("doctor", { button: false })], d({ valign: "end" }, undefined, { hide: true })),
    ], d({ gap: 11 }, undefined, { gap: 8 })),
  ]),
};
