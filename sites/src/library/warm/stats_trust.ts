// Warm · numbers and promises: a 4/8 split — a stacked title at the start, the clinic's real numbers on hairlines at
// the end (from its data, never invented); then what every family can count on (ruled two-column list) and the
// payers the clinic works with as quiet chips.
import type { Design } from "../types.ts";
import { cls, col, d, el, eyebrow, h, row, sec, statBand, T } from "../dsl.ts";

export const statsTrust: Design = {
  key: "warm_stats_promises",
  theme: "warm",
  category: "stats",
  pattern: "proof",
  name: T("أرقام العيادة ووعودها", "Numbers and promises"),
  tags: ["أرقام", "ثقة", "تأمين", "stats", "trust", "insurance"],
  vertical: null,
  section: sec({ anchor: "trust", menu: T("ليه إحنا", "Why us") }, d({ pad: "normal", rule: "top" }), [
    row("4-8", [
      col([eyebrow("بالأرقام", "In numbers"), h("h2", "عيادة {accent:صغيرة}، وفاضية ليك.", "A {accent:small} clinic, with time for you.")], d({ gap: 4 })),
      col([statBand(["doctors", "services", "branches"])], d({ valign: "end" })),
    ], d({ gap: 10, valign: "end" }, undefined, { gap: 6 })),
    row("1", [col([
      el("list", { icon: "hand-heart", items: [
        { text: T("وقت كافي لكل كشف، من غير استعجال", "Enough time for every visit, no rush") },
        { text: T("تعقيم الأدوات بعد كل طفل", "Instruments sterilised after every child") },
        { text: T("ركن انتظار هادي ونضيف للأطفال", "A calm, clean waiting corner for children") },
        { text: T("كل علاج بيتشرح ويتكتب قبل ما يبدأ", "Every treatment explained and written before it starts") },
      ] }, cls(["hairline-list", "cols-2"])),
      el("insurance", { variant: "inline", items: [
        { name: T("تأمين الشركات", "Corporate insurance") }, { name: T("النقابات", "Syndicates") }, { name: T("كروت الخصم الطبي", "Discount cards") },
      ] }),
    ], d({ gap: 6 }))], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
