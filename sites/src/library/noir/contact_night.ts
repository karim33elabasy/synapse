// Noir · contact and branches (art-direction § 4.12): a 5/7 split — a tall monochrome photo of light in a dark corridor
// at the start (grain plate without it), and at the end the caps label, two-weight H2, a line, then the branch cards
// (address, phone, hours folded, directions, WhatsApp) and one map behind its consent facade.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, own, p, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const contactNight: Design = {
  key: "noir_contact_night",
  theme: "noir",
  category: "contact",
  pattern: "cards",
  name: T("الفروع بصورة طولية", "Branches beside a tall photo"),
  tags: ["تواصل", "فروع", "خريطة", "مواعيد", "contact", "branches", "map", "hours"],
  vertical: null,
  section: sec({ anchor: "visit", menu: T("الفروع", "Branches") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([own(pic("VfVEFi9oBig", { ar: "4:5", mask: "round", treat: "mono", plate: "grain", cls: ["grain"] }))], { ...d({}, undefined, { hide: true }), cls: ["sticky-intro"] }),
      col([
        eyebrow("الفروع", "Branches"),
        h("h2", "مواعيد بالحجز، | **و{accent:عنوان} واضح.**", "By appointment, | **at a {accent:clear} address.**"),
        p("كل فرع بمواعيده ورقمه وواتسابه. الاتجاهات بتفتح على خرائط جوجل.", "Each branch with its hours, number and WhatsApp. Directions open in Google Maps."),
        el("branches", { map: true }),
      ], d({ gap: 5 })),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]),
};
