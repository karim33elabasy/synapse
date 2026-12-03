// Bold · package compare (art-direction § 4.6): three tappable offer cards side by side (cards are allowed for offers),
// each under a sticker label (trial · most chosen · full course); phone: the cards stack (no snap row for offers —
// see NEEDS.md). Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { T, col, d, el, eyebrow, h, hint, row, sec } from "../dsl.ts";
import { fine } from "./_kit.ts";

const pack = (tag: [string, string], title: [string, string], price: number, old: number | null, body: [string, string], extra: Record<string, unknown> = {}) =>
  col([eyebrow(tag[0], tag[1]), el("offer", { title: T(title[0], title[1]), price, ...(old ? { old_price: old } : {}), body: T(body[0], body[1]), ...extra })], d({ gap: 3 }));

export const offerPackages: Design = {
  key: "bold_offer_packages",
  theme: "bold",
  category: "offer",
  pattern: "package_compare",
  name: T("مقارنة الباقات", "Package comparison"),
  tags: ["باقات", "عروض", "ليزر", "جلسات", "مقارنة", "packages", "compare", "laser", "sessions"],
  vertical: "derma",
  section: sec({ anchor: "packages", menu: T("الباقات", "Packages"), surface: "sunken" }, d({ pad: "normal" }), [
    row("7-5", [
      col([eyebrow("الباقات", "Packages"), h("h2", "اختار عدد {accent:الجلسات}.", "Choose the number of {accent:sessions}.")], d({ gap: 4 })),
      col([fine("الأسعار لمنطقة صغيرة. أغلب الناس بتحتاج 6 جلسات أو أكتر — الأخصائية بتحدد بعد الكشف.", "Prices for one small area. Most people need 6 sessions or more — set after the check-up.")], d({ valign: "end" })),
    ], d({ valign: "end", gap: 9 }, undefined, { gap: 4 })),
    row("1-1-1", [
      pack(["تجربة", "Trial"], ["1 جلسة", "1 session"], 350, null, ["- جلسة تجربة\n- مناسبة لو عايز تشوف الجهاز الأول", "- A trial session\n- To try the device first"]),
      pack(["الأكتر طلبًا", "Most chosen"], ["3 جلسات", "3 sessions"], 900, 1050, ["- الأكتر طلبًا\n- جلسة كل 4–6 أسابيع\n- متابعة مع الأخصائية", "- Most chosen\n- One every 4–6 weeks\n- Follow-up with the specialist"]),
      pack(["كورس كامل", "Full course"], ["6 جلسات", "6 sessions"], 1600, 2100, ["- كورس كامل للمنطقة\n- متابعة مع الأخصائية", "- A full course for the area\n- Follow-up with the specialist"]),
    ], d({ gap: 5 }, { gap: 3, stack: false }, { gap: 4, stack: true })),
    row("1", [col([hint("اكتب أسعار باقاتك في الكروت، أو امسح القسم.", "Type your packages' prices in the cards, or delete the section.")])]),
  ]),
};
