// Bold · before / after band: one case, big, on the dark band — the only dark section of a page that uses it. A stacked
// start header, the pair across the full width (16:10 plates, side by side on phone), and the clinic's photo rules on hairlines. Plates until the clinic adds its consented photos.
import type { Design } from "../types.ts";
import { T, col, d, el, ex, h, row, sec } from "../dsl.ts";
import { BA_CONSENT, baRows, label } from "./_kit.ts";

export const baBand: Design = {
  key: "bold_trust_ba_band",
  theme: "bold",
  category: "trust",
  pattern: "slider",
  name: T("حالة واحدة كبيرة على الأسود", "One big case on black"),
  tags: ["قبل وبعد", "حالة", "نتيجة", "أسود", "before after", "case", "dark"],
  vertical: null,
  section: sec({ anchor: "case", surface: "dark" }, d({ pad: "normal" }), [
    row("1", [col([label("حالة من العيادة", "A case from the clinic"), h("h2", "نفس المريض، {accent:نفس} الإضاءة.", "Same patient, {accent:same} light.")], d({ gap: 4 }))]),
    ...baRows([["مكان حالتك: اكتب العلاج هنا", "Your case: write the treatment here"]], "16:10", "4:5", true),
    row("1", [col([
      ex(el("list", { icon: "check", items: [
        { text: T("بموافقة مكتوبة من المريض", "With the patient's written consent") },
        { text: T("نفس الزاوية والإضاءة قبل وبعد", "Same angle and light before and after") },
        { text: T("من غير فلاتر ولا تعديل", "No filters, no retouching") },
      ] }, { cls: ["hairline-list", "cols-2"] })),
      BA_CONSENT(),
    ], d({ gap: 5 }))]),
  ]),
};
