// Warm · branches and hours: a 5/7 split head — a bright windowsill photo (rings plate without it) at the start, the
// title, a line about parking / access and the call button at the end; then the branch cards and one map.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, own, p, row, sec, T } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const contact: Design = {
  key: "warm_contact_branches",
  theme: "warm",
  category: "contact",
  pattern: "cards",
  name: T("الفروع بصورة ناعمة", "Branches with a soft photo"),
  tags: ["فروع", "عنوان", "مواعيد", "خريطة", "branches", "address", "hours", "map"],
  vertical: null,
  section: sec({ anchor: "branches", menu: T("الفروع", "Branches"), surface: "sunken" }, d({ pad: "normal" }), [
    row("5-7", [
      col([own(pic("aOnJSN230sA", { ar: "4:3", mask: "round", phoneAr: "16:9", plate: "rings" }))]),
      col([
        eyebrow("الفروع والمواعيد", "Branches and hours"),
        h("h2", "قريبين منكم، | {accent:وبنستناكم}.", "Close to you, | {accent:and expecting you}."),
        p("كل فرع بمواعيده وتليفونه. لو محتاجين مساعدة في الدخول أو الركنة، قولولنا قبلها.",
          "Every branch with its hours and phone. Need help getting in or parking? Tell us beforehand."),
        el("button", { label: T("كلّمونا", "Call us"), link: "@call", variant: "outline", size: "md", fallback: true }),
      ], d({ gap: 5, valign: "center" })),
    ], d({ gap: 10, valign: "center" }, undefined, { gap: 6 })),
    row("1", [col([el("branches", { map: true })])], d({ mt: 9 }, undefined, { mt: 6 })),
  ]),
};
