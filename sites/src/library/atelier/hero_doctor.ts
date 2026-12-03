// Atelier · hero_doctor (art-direction § 4.2.4): for a single-doctor practice. Start: a promise in the doctor's voice,
// three ruled commitments and the CTA pair; end: the clinic's first doctor as a tall 4:5 portrait card (their photo, or
// the mono plate with their initial — never a stock face). Phone: the text first, the portrait under it.
import type { Design } from "../types.ts";
import { col, ctas, d, el, eyebrow, h, lead, row, sec, T, promised } from "../dsl.ts";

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
        h("h1", "{doctor} معاك | من {accent:الكشف} للنتيجة.", "{doctor}, with you | from {accent:exam} to result."),
        lead("تقدر تختار دكتورك وإنت بتحجز، وتسأله عن أي خطوة قبل ما تبدأ.",
          "Choose your doctor when you book, and ask about any step before you start."),
        { ...promised(["written_plan", "same_doctor", "followup_whatsapp"], { icon: "check", cls: ["hairline-list"] }), style: { cls: ["hairline-list"], desktop: { maxw: 560 } } },
        ctas("احجز مع {doctor}", "Book with {doctor}"),
      ], d({ gap: 6, valign: "center" }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([el("doctor", { button: false })], d({ valign: "end" }, undefined, { hide: true })),
    ], d({ gap: 11 }, undefined, { gap: 8 })),
  ]),
};
