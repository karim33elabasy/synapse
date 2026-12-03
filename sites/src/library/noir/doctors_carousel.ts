// Noir · the team as a carousel (art-direction § 4.4 carousel): a split head (caps label + two-weight H2 at the start,
// one line at the end), then 4:5 portraits in a scroll-snap row with arrows on desktop and the next card peeking on
// phone; doctors without a photo show the mono plate with their initial — never a stock face.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const doctorsCarousel: Design = {
  key: "noir_doctors_carousel",
  theme: "noir",
  category: "doctors",
  pattern: "carousel",
  name: T("الفريق في شريط صور", "The team as a carousel"),
  tags: ["أطباء", "فريق", "شريط", "doctors", "team", "carousel"],
  vertical: null,
  section: sec({ anchor: "team", menu: T("الفريق", "Team") }, d({ pad: "normal" }), [
    splitHead(["الفريق الطبي", "The team"], ["أسماء تعرفها، | **قبل ما {accent:تقابلها}.**", "Names you know | **before you {accent:meet} them.**"],
      ["كل دكتور بتخصصه. اختار اللي يناسب علاجك واحجز معاه على طول.", "Each doctor with their speciality. Choose the one for your treatment and book directly."]),
    row("1", [col([el("doctors", { variant: "carousel", button: true })])]),
  ]),
};
