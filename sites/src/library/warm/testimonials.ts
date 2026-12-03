// Warm · parents' words: stacked header, then three short quotes as soft cards with first names only (no faces, no
// invented rating). The quotes are EXAMPLES: only consented items show, and the clinic replaces them with real ones.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";

export const testimonials: Design = {
  key: "warm_trust_reviews",
  theme: "warm",
  category: "trust",
  pattern: "quotes",
  name: T("كلام الأهالي", "What parents say"),
  tags: ["آراء", "أهالي", "تقييمات", "reviews", "testimonials", "parents"],
  vertical: null,
  section: sec({ anchor: "reviews", menu: T("آراء", "Reviews"), surface: "sunken" }, d({ pad: "normal" }), [
    stackHead(["من الأهالي", "From parents"], ["كلام {accent:بنفرح} بيه.", "Words we are {accent:glad} to hear."],
      ["منشور بموافقة أصحابه، من غير تعديل.", "Published with consent, unedited."]),
    row("1", [col([el("testimonials", { variant: "cards", items: [
      { text: T("ابني كان بيعيط من أول ما يشوف البالطو. هنا الدكتورة سابته يلعب الأول، وخلص الكشف وهو بيضحك.", "My son used to cry at the sight of a white coat. Here the doctor let him play first and he finished laughing."), name: "أم يوسف", consented: true },
      { text: T("الميعاد كان في وقته بالظبط، ومحدش استعجلني وأنا بسأل عن الأكل والتطعيمات.", "The appointment was right on time, and no one rushed me while I asked about food and vaccines."), name: "أم ليلى", consented: true },
      { text: T("بعتت سؤال على واتساب بالليل واترد عليا الصبح بدري. حاجة بتطمّن.", "I sent a question on WhatsApp at night and got an answer early next morning. Reassuring."), name: "أبو آدم", consented: true },
    ] })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
