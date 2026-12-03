// Bold · package compare (art-direction § 4.6): three tappable offer cards side by side (cards are allowed for offers),
// the middle one the recommended package with the only sticker; phone: a snap row of 80 % cards is not available for
// offers, so the cards stack in the order most people buy (3 → 1 → 6). Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { fine } from "./_kit.ts";

const pack = (title: [string, string], price: number, old: number | null, body: [string, string], extra: Record<string, unknown> = {}) =>
  col([el("offer", { title: T(title[0], title[1]), price, ...(old ? { old_price: old } : {}), body: T(body[0], body[1]), ...extra })]);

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
      pack(["جلسة واحدة", "One session"], 350, null, ["- جلسة تجربة\n- مناسبة لو عايز تشوف الجهاز الأول", "- A trial session\n- To try the device first"]),
      pack(["3 جلسات", "3 sessions"], 900, 1050, ["- الأكتر طلبًا\n- جلسة كل 4–6 أسابيع\n- الباقي تقسيط على 3 شهور", "- Most chosen\n- One every 4–6 weeks\n- Pay over 3 months"], { sticker: T("الأكتر طلبًا", "Most chosen"), installments: T("أو 300 ج.م × 3 شهور", "or 300 EGP × 3 months") }),
      pack(["6 جلسات", "6 sessions"], 1600, 2100, ["- كورس كامل للمنطقة\n- متابعة مع الأخصائية", "- A full course for the area\n- Follow-up with the specialist"], { installments: T("أو 400 ج.م × 4 شهور", "or 400 EGP × 4 months") }),
    ], d({ gap: 5 }, undefined, { gap: 4 })),
    row("1", [col([fine("* الأسعار مثال — اكتب أسعار باقاتك. valU · InstaPay · فيزا · كاش.", "* Example prices — type your packages. valU · InstaPay · card · cash.")])]),
  ]),
};
