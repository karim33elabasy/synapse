// Atelier · contact and branches (art-direction § 4.12): a 7/5 split — at the start the head, the branch cards (address,
// phone, hours folded, directions, the branch's WhatsApp) and one map behind its consent facade; at the end a quiet
// three-field request card for people who prefer a call back, with WhatsApp under it.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const contactVisit: Design = {
  key: "atelier_contact_visit",
  theme: "atelier",
  category: "contact",
  pattern: "cards",
  name: T("الفروع وطلب مكالمة", "Branches and a call-back request"),
  tags: ["تواصل", "فروع", "خريطة", "مواعيد", "contact", "branches", "map", "hours"],
  vertical: null,
  section: sec({ anchor: "visit", menu: T("الفروع", "Branches") }, d({ pad: "normal", rule: "top" }), [
    row("7-5", [
      col([
        eyebrow("الفروع والمواعيد", "Branches and hours"),
        h("h2", "تعالى زورنا، | أو {accent:اسألنا} الأول.", "Visit us, | or {accent:ask} first."),
        p("كل فرع بمواعيده ورقمه. الاتجاهات بتفتح على خرائط جوجل، والواتساب بيوصلك بالفرع على طول.", "Each branch with its hours and number. Directions open in Google Maps; WhatsApp reaches the branch directly."),
        el("branches", { map: true }),
      ], d({ gap: 5 })),
      col([el("form", {
        variant: "short_lead",
        title: T("تحب نكلمك؟", "Shall we call you?"),
        intro: T("سيب اسمك ورقمك والخدمة، وهنكلمك في مواعيد العيادة.", "Leave your name, number and the treatment; we call during clinic hours."),
        button: T("كلّموني", "Call me"),
      })], { ...d({}), cls: ["sticky-intro"] }),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
