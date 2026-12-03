// Clinical · branches and hours (art-direction § 4.12): split header with a call button at the end, then the branch
// cards (district, address, phone, hours, directions, WhatsApp) and one consent-gated map.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const contact: Design = {
  key: "clinical_contact_branches",
  theme: "clinical",
  category: "contact",
  pattern: "cards",
  name: T("الفروع والمواعيد والخريطة", "Branches, hours and map"),
  tags: ["فروع", "عنوان", "مواعيد", "خريطة", "تواصل", "branches", "address", "hours", "map", "contact"],
  vertical: null,
  section: sec({ anchor: "branches", menu: T("الفروع", "Branches") }, d({ pad: "normal" }), [
    splitHead(["الفروع والمواعيد", "Branches and hours"], ["اختار أقرب فرع {accent:ليك}.", "Pick the branch {accent:nearest} you."],
      ["كل فرع بمواعيده وتليفونه. الاتجاهات بتفتح على خرايط جوجل.", "Every branch with its hours and phone. Directions open in Google Maps."],
      { label: T("اتصل بالاستقبال", "Call reception"), link: "@call", variant: "outline", size: "md", fallback: true }),
    row("1", [col([el("branches", { map: true })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
