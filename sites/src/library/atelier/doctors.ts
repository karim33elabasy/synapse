// Atelier · doctors grid (art-direction § 4.4): split header, then 4:5 portraits — the clinic's photo, or the mono
// plate with the doctor's initial — name in the display face, role, credentials under a hairline. Phone: snap carousel.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const doctors: Design = {
  key: "atelier_doctors_grid",
  theme: "atelier",
  category: "doctors",
  pattern: "grid",
  name: T("الأطباء بصور طولية", "Doctors as tall portraits"),
  tags: ["أطباء", "فريق", "doctors", "team", "portraits"],
  vertical: null,
  section: sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, d({ pad: "normal", rule: "top" }), [
    row("7-5", [
      col([eyebrow("الأطباء", "Doctors", 2), h("h2", "الدكتور اللي هتقابله، باسمه وشهادته.", "The doctor you will meet, by name and degree.")], d({ gap: 4 })),
      col([p("كل طبيب بخبرته وتخصصه. اختار اللي يناسبك واحجز معاه مباشرة.", "Each doctor with their own training. Choose and book directly.")], d({ valign: "end" })),
    ], d({ valign: "end", gap: 9 })),
    row("1", [col([el("doctors", { variant: "grid" })])]),
  ]),
};
