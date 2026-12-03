// Noir · offer band (art-direction § 4.6): a wide offer card on the dark band — monochrome photo (or the grain plate),
// the rotated sticker, the title, the example price in Instrument Serif against the usual one, the instalments line and
// «احجز العرض» on WhatsApp — under a stacked head. Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

const stock = (pic("Ecky4VA_iss") as { props: Record<string, unknown> }).props.stock;

export const offerBand: Design = {
  key: "noir_offer_band",
  theme: "noir",
  category: "offer",
  pattern: "band",
  name: T("عرض بشريط غامق وصورة", "Offer on the dark band"),
  tags: ["عرض", "سعر", "تقسيط", "خصم", "تبييض", "offer", "price", "instalments", "whitening"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal" }), [
    row("1", [col([
      eyebrow("عرض الشهر", "This month"),
      h("h2", "تبييض بالليزر | **في {accent:جلسة} واحدة.**", "Laser whitening | **in {accent:one} visit.**"),
    ], d({ gap: 4, maxw: 820 }))]),
    row("1", [col([el("offer", {
      variant: "band",
      title: T("تنظيف + تبييض بالليزر", "Scaling + laser whitening"),
      body: T("كشف قبل الجلسة يتأكد إن سنانك ولثتك مناسبين، وبعدها تنظيف وتلميع وجلسة تبييض حوالي ساعة.", "An exam first to make sure your teeth and gums suit it, then scaling, polishing and a whitening session of about an hour."),
      price: 2800, old_price: 3500, sticker: T("-20%", "-20%"),
      installments: T("أو 470 ج.م شهريًا على 6 شهور", "or EGP 470 a month over 6 months"),
      note: T("الأسعار هنا مثال؛ السعر النهائي بيتحدد بعد الكشف.", "Prices shown are an example; the final price is set after the exam."),
      stock, alt: T("أدوات أسنان في إضاءة خافتة", "Dental handpieces in low light"), plate: "grain",
    })])]),
  ]),
};
