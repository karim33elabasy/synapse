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
        h("h1", "كشف واحد، {accent:وخطة واضحة} | تمشي بيها.", "One visit, {accent:a clear plan} | you leave with."),
        lead("احجز مع الاستشاري، واسأله عن التشخيص والخطة والتكلفة قبل أي خطوة.",
          "Book with the consultant and ask about the diagnosis, plan and cost before any step."),
        ctas("احجز مع {doctor}", "Book with {doctor}"),
        proof(["services", "specialties", "branches"]),
      ], d({ valign: "center", gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        el("doctor", { button: false }),
        el("callout", { label: T("أقرب ميعاد", "Next free slot"), value: T("الاستقبال بيأكده معاك", "Reception confirms it with you"), dot: true }, cls(["overlap-top"])),
      ], d({ maxw: 420 })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 8 })),
  ]),
};
