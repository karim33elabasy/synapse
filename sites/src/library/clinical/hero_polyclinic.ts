// Clinical · hero_statement for a multi-specialty polyclinic (art-direction § 4.2.6): one big sentence at the start, a
// ruled list of what every visit includes at the end, the specialties as quiet chips, then a wide reception photo (an
// art plate without one). Phone: statement, buttons, list, chips, then the photo.
import type { Design } from "../types.ts";
import { cls, col, ctas, d, el, eyebrow, h, lead, row, sec, T, orIf } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const heroPolyclinic: Design = {
  key: "clinical_hero_polyclinic",
  theme: "clinical",
  category: "hero",
  pattern: "hero_statement",
  name: T("هيرو مجمع العيادات", "Polyclinic statement hero"),
  tags: ["هيرو", "مجمع", "تخصصات", "مركز طبي", "hero", "polyclinic", "specialties", "medical centre"],
  vertical: "general",
  section: sec({ anchor: "clinic" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("8-4", [
      col([
        eyebrow("مجمع عيادات · {branch}", "Polyclinic · {branch}"),
        orIf(h("h1", "كل التخصصات، | {accent:في مكان واحد}.", "Every specialty, | {accent:in one place}."), "promise:one_file", ["كل التخصصات، | {accent:وملف واحد} ليك.", "Every specialty, | {accent:one file} for you."]),
        lead("تخصصات كتير في مكان واحد. دكتورك بيشوف تاريخك كله، وإنت بتحجز في دقيقة.",
          "Many specialties in one place. Your doctor sees your whole history; you book in a minute."),
        ctas(),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        el("list", { icon: "check-circle", items: [
          { text: T("مواعيد بالحجز المسبق، من غير طابور", "Appointments, no queue") },
          { text: T("أسعار الكشف معلنة قبل ما تيجي", "Visit prices shown before you come"), requires: "prices" },
          { text: T("تحاليل وأشعة في نفس المكان", "Lab and imaging in the same place"), example: true },
          { text: T("ملف طبي واحد بين كل العيادات", "One medical file across every clinic"), requires: "promise:one_file" },
        ] }, cls(["hairline-list"])),
      ], d({ valign: "end" })),
    ], d({ gap: 10, valign: "end" }, undefined, { gap: 7 })),
    row("1", [col([el("specialties", {})])], d({ mt: 7 }, undefined, { mt: 5 })),
    row("1", [col([pic("b3pjauNTbMw", { ar: "21:9", mask: "round", phoneAr: "4:3", plate: "grid" })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
