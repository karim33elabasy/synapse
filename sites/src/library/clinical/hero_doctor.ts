// Clinical · hero_doctor (art-direction § 4.2.4): for a clinic led by one consultant. Text at the start (what, who,
// how to act, proof); at the end the clinic's first doctor as a portrait card (their photo, else the mono plate) with
// one small «أقرب ميعاد» card overlapping its corner. Phone: text first, the doctor card under it.
import type { Design } from "../types.ts";
import { cls, col, ctas, d, el, eyebrow, h, lead, proof, row, sec, T } from "../dsl.ts";

export const heroDoctor: Design = {
  key: "clinical_hero_doctor",
  theme: "clinical",
  category: "hero",
  pattern: "hero_doctor",
  name: T("هيرو الطبيب الاستشاري", "Consultant-led hero"),
  tags: ["هيرو", "طبيب", "استشاري", "دكتور", "hero", "doctor", "consultant"],
  vertical: null,
  section: sec({ anchor: "lead-doctor" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("7-5", [
      col([
        eyebrow("عيادة استشاري · {branch}", "A consultant's clinic · {branch}"),
        h("h1", "كشف واحد، {accent:وخطة مكتوبة} | تمشي بيها.", "One visit, {accent:a written plan} | you leave with."),
        lead("الاستشاري بيكشف بنفسه، بيشرحلك التشخيص بهدوء، وتعرف الخطة والتكلفة كاملة قبل أي خطوة.",
          "The consultant sees you in person, explains the diagnosis calmly, and you know the full plan and cost before any step."),
        ctas("احجز مع الدكتور", "Book with the doctor"),
        proof(["services", "specialties", "branches"]),
      ], d({ valign: "center", gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        el("doctor", { button: false }),
        el("callout", { label: T("أقرب ميعاد", "Next free slot"), value: T("بنأكده معاك في نفس اليوم", "Confirmed the same day"), dot: true }, cls(["overlap-top"])),
      ], d({ maxw: 420 })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 8 })),
  ]),
};
