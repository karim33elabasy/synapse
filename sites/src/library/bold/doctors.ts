// Bold · doctors grid: square portraits with 2 px frames, names heavy, a book button under each.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";

export const doctors: Design = {
  key: "bold_doctors_grid",
  theme: "bold",
  category: "doctors",
  pattern: "grid",
  name: T("الأطباء بإطارات جريئة", "Doctors with bold frames"),
  tags: ["أطباء", "doctors", "team"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors"), surface: "sunken" }, d({ pad: "normal" }), [
    row("1", [col([eyebrow("الأطباء", "Doctors"), h("h2", "هتتعالج مع {accent:مين}؟", "Who {accent:treats} you?")], d({ gap: 4 }))]),
    row("1", [col([el("doctors", { variant: "grid", button: true })])]),
  ]),
};
