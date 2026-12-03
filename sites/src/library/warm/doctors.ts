// Warm · doctors (fix round): a split head (title with its underlined word on the last line; one line and «all doctors»
// at the end), then across the full width the clinic's doctors as soft cards (portraits when the clinic has
// them, else core's text card: name, title, credentials, next slot, book — never a row of letter plates).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, p, row, sec, T } from "../dsl.ts";
import { vh } from "../clinical/_vert.ts";

export const doctors: Design = {
  key: "warm_doctors_grid",
  theme: "warm",
  category: "doctors",
  pattern: "grid",
  name: T("الأطباء بمقدمة دافية", "Doctors with a warm intro"),
  tags: ["أطباء", "فريق", "doctors", "team"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, d({ pad: "normal" }), [
    row("7-5", [
      col([
        eyebrow("هتقابل مين", "Who you will meet"),
        vh("h2", ["ناس بتعرف | {accent:اسمك}.", "People who know | your {accent:name}."], {
          pediatrics: ["دكاترة الأطفال | {accent:بيحبوهم}.", "Doctors children | {accent:like}."],
        }),
      ], d({ gap: 4 })),
      col([
        p("كل دكتور بتخصصه ومؤهلاته وأقرب ميعاد عنده. احجز مع اللي يريحك.", "Every doctor with their speciality, degrees and next free slot. Book with the one you are comfortable with."),
        el("button", { label: T("كل الأطباء", "All doctors"), link: "/doctors", variant: "outline", size: "md" }),
      ], d({ gap: 4, valign: "end" })),
    ], d({ gap: 9, valign: "end" }, undefined, { gap: 5 })),
    row("1", [col([el("doctors", { variant: "grid", button: true })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
