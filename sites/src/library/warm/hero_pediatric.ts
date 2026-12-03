// Warm · pediatric hero (hero_editorial, picture first): a bright children's corner in a soft blob frame at the start
// (the rings plate without it), the promise to parents at the end with three plain checks, the CTA pair and one small
// card overlapping the picture. No cartoons, no child's face. Phone: picture, then text.
import type { Design } from "../types.ts";
import { check, cls, col, ctas, d, el, eyebrow, h, lead, row, sec, T } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const heroPediatric: Design = {
  key: "warm_hero_pediatric",
  theme: "warm",
  category: "hero",
  pattern: "hero_editorial",
  name: T("هيرو عيادة أطفال", "Pediatric clinic hero"),
  tags: ["هيرو", "أطفال", "طفل", "حضانة", "تطعيم", "hero", "pediatrics", "children", "kids"],
  vertical: "pediatrics",
  section: sec({ anchor: "kids" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
    row("5-7", [
      col([
        pic("ibZ2QiKkEsg", { ar: "4:5", mask: "round", phoneAr: "4:3", plate: "rings" }),
        el("callout", { label: T("أول زيارة", "First visit"), value: T("بنسيب له وقت يتعرف علينا", "We give them time to get to know us"), dot: true }, cls(["overlap-corner"])),
      ]),
      col([
        eyebrow("عيادة أطفال · {branch}", "Children's clinic · {branch}"),
        h("h1", "كشف أطفال هادي، | من غير {accent:خوف}.", "A calm check-up, | without {accent:fear}."),
        lead("كشف أطفال بميعاد: النمو والأكل والنوم — واسألوا عن أي حاجة.",
          "Children's visits by appointment: growth, food and sleep — ask about anything."),
        check([["مواعيد مظبوطة من غير انتظار طويل", "On-time appointments, no long wait", "promise:on_time"], ["متابعة على واتساب بعد الكشف", "Follow-up on WhatsApp after the visit", "promise:followup_whatsapp"], ["ملف نمو وتطعيمات لكل طفل", "A growth and vaccine file for every child", ["promise:records", "service:vaccines"]], ["تذكير بمواعيد التطعيم", "Vaccine reminders", ["promise:vaccine_reminder", "service:vaccines"]]]),
        ctas("احجز كشف أطفال", "Book a children's visit"),
      ], d({ valign: "center", gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 8 })),
  ]),
};
