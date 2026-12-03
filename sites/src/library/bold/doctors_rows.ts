// Bold · doctors as rows (art-direction § 4.4): «who treats you» with the next step on every card — avatar (photo or
// mono plate), name, title, specialty, credentials, «احجز في دقيقة» and a filled book button. On the sunken surface,
// so it sits between two white sections; phone: a snap row.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const doctorsRows: Design = {
  key: "bold_doctors_rows",
  theme: "bold",
  category: "doctors",
  pattern: "row",
  name: T("الأطباء والحجز المباشر", "Doctors with direct booking"),
  tags: ["أطباء", "دكاترة", "حجز", "doctors", "team", "booking"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["الأطباء", "Doctors"], ["مين {accent:هيعالجك}.", "Who {accent:treats} you."], ["الطبيب اللي بيكشف عليك هو اللي بيكمل معاك الخطة.", "The doctor who examines you follows your plan through."]),
    row("1", [col([el("doctors", { variant: "row", button: true })])]),
  ]),
};
