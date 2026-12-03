// Noir · numbered treatment cards (art-direction § 4.3 photo_cards): split header with a two-weight H2, three tall
// cards with a ghost serif number, the name, a line and a serif price; the first one glows.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const services: Design = {
  key: "noir_services_cards",
  theme: "noir",
  category: "services",
  pattern: "photo_cards",
  name: T("علاجات بكروت مرقّمة", "Numbered treatment cards"),
  tags: ["علاجات", "خدمات", "فخم", "treatments", "services", "luxury"],
  vertical: null,
  section: sec({ anchor: "treatments", menu: T("العلاجات", "Treatments") }, d({ pad: "normal" }), [
    splitHead(["العلاجات", "Treatments"], ["تلات علاجات، | **نتيجة واحدة {accent:طبيعية}.**", "Three treatments, | **one {accent:natural} result.**"],
      ["كل علاج بيبدأ بجلسة تصميم — بتشوف شكل ابتسامتك النهائي على الشاشة وتوافق عليه قبل أي خطوة.", "Every treatment starts with a design session: you see your final smile on screen and approve it first."]),
    row("1", [col([el("services", { variant: "photo_cards" })])]),
  ]),
};
