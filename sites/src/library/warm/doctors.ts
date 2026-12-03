// Warm · doctors grid with square portraits (the clinic's photos, else a mono plate), soft and roomy.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";

export const doctors: Design = {
  key: "warm_doctors_grid",
  theme: "warm",
  category: "doctors",
  pattern: "grid",
  name: T("فريق الأطباء بصور مربعة", "Doctors with square portraits"),
  tags: ["أطباء", "فريق", "doctors", "team"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, d({ pad: "normal" }), [
    stackHead(["الأطباء", "Doctors"], ["ناس {accent:بتحب شغلها}، وبتعرف اسمك.", "People who {accent:love their work}, and know your name."]),
    row("1", [col([el("doctors", { variant: "grid", button: true })])]),
  ]),
};
