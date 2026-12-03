// Bold · before / after pairs (art-direction § 4.8): a split header, two cases as labelled plate pairs (side by side on
// phone too), the consent line, and a WhatsApp ask for more cases. The clinic's own consented photos replace the plates;
// no stock before / after, no result promise in the heading.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";
import { BA_CONSENT, baRows } from "./_kit.ts";

export const baPairs: Design = {
  key: "bold_trust_ba_pairs",
  theme: "bold",
  category: "trust",
  pattern: "pairs",
  name: T("قبل وبعد — حالتين", "Before / after — two cases"),
  tags: ["قبل وبعد", "حالات", "نتايج", "before after", "cases", "results"],
  vertical: null,
  section: sec({ anchor: "cases", menu: T("حالات", "Cases") }, d({ pad: "normal" }), [
    splitHead(["قبل وبعد", "Before / after"], ["حالات {accent:حقيقية} من العيادة.", "{accent:Real} cases from the clinic."],
      ["كل حالة بتفرق عن التانية؛ الطبيب بيقولك المتوقع ليك بعد الكشف.", "Every case is different; the doctor tells you what to expect after the check-up."]),
    ...baRows([["مكان حالتك: تبييض · جلسة واحدة", "Your case: whitening · one session"], ["مكان حالتك: فينير · 8 وحدات", "Your case: veneers · 8 units"]], "16:10", "1:1"),
    row("7-5", [col([BA_CONSENT()]), col([el("button", { label: T("اطلب حالات أكتر على واتساب", "Ask for more cases on WhatsApp"), link: "@whatsapp", variant: "outline", size: "md", fallback: true })], d({ align: "end" }, undefined, { align: "start" }))], d({ valign: "center", gap: 5 })),
  ]),
};
