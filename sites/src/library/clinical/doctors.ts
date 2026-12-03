// Clinical · doctor rows (art-direction § 4.4): horizontal cards — monogram or photo, name, title, a meta row
// (specialty, credentials), then «أقرب ميعاد» and the book button. Phone: snap carousel.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const doctors: Design = {
  key: "clinical_doctors_row",
  theme: "clinical",
  category: "doctors",
  pattern: "row",
  name: T("كروت الأطباء بالحجز", "Doctor cards with booking"),
  tags: ["أطباء", "حجز", "doctors", "booking", "cards"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["الأطباء", "Doctors"], ["اختار دكتورك {accent:واحجز معاه}.", "Choose your doctor {accent:and book}."],
      ["كل طبيب بتخصصه ومؤهلاته. الحجز بيتأكد معاك خلال ساعات العمل.", "Each doctor with their specialty and degrees. Bookings are confirmed during opening hours."]),
    row("1", [col([el("doctors", { variant: "row" })])]),
  ]),
};
