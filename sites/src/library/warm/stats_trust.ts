// Warm · numbers and promises (fix round): a 4/8 split — a title at the start, the clinic's real numbers on hairlines at
// the end (from its data, never invented; core shows each value once per page); then what every family can count on
// (a ruled two-column list of practices, not claims) and the clinic's insurers from its trust data (nothing without).
import type { Design } from "../types.ts";
import { cls, col, d, el, eyebrow, row, sec, statBand, T } from "../dsl.ts";
import { vh } from "../clinical/_vert.ts";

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
      col([eyebrow("وعدنا ليكم", "Our promise"), vh("h2", ["اللي تقدروا | {accent:تعتمدوا} عليه.", "What you can | {accent:count} on."]),
        statBand(["doctors", "services", "branches"])], d({ gap: 5 })),
      col([
      el("list", { icon: "hand-heart", items: [
        { text: T("وقت كافي لكل كشف، من غير استعجال", "Enough time for every visit, no rush") },
        { text: T("الأدوات بتتعقم بعد كل زيارة", "Instruments sterilised after every visit") },
        { text: T("مكان انتظار هادي ونضيف", "A calm, clean waiting area") },
        { text: T("كل علاج بيتشرح ويتكتب قبل ما يبدأ", "Every treatment explained and written before it starts") },
      ] }, cls(["hairline-list"])),
      ], d({ gap: 6 })),
    ], d({ gap: 10, valign: "start" }, undefined, { gap: 6 })),
    row("1", [col([el("insurance", { variant: "inline", source: "insurers", label: T("بنتعامل مع", "We work with"), items: [] })])], d({ mt: 7 }, undefined, { mt: 5 })),
  ]),
};
