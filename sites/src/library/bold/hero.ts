// Bold · hero_offer (art-direction § 4.2.5): the price is the headline — a sticker eyebrow, a heavy H1, the offer card
// (price from the clinic's own service list, old price struck, validity, instalments line, WhatsApp first) and a
// square photo at the end. Phone: the offer before the photo, CTA in the thumb zone.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, lead, photo, proof, row, sec, T } from "../dsl.ts";

export const hero: Design = {
  key: "bold_hero_offer",
  theme: "bold",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو العرض بالسعر", "Offer hero with the price"),
  tags: ["هيرو", "عرض", "سعر", "إعلان", "hero", "offer", "price", "ads"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
    row("7-5", [
      col([
        eyebrow("عرض لفترة محدودة", "Limited offer"),
        h("h1", "ابتسامة أفتح | {accent:من أول زيارة}.", "A brighter smile | {accent:from the first visit}."),
        lead("كشف وخطة مكتوبة وسعر واضح قبل أي خطوة. احجز على واتساب في دقيقة.", "A check-up, a written plan and a clear price before any step. Book on WhatsApp in a minute."),
        el("offer", { variant: "card", sticker: T("عرض", "Offer"), installments: T("تقسيط متاح — اسأل على واتساب", "Instalments available — ask on WhatsApp") }),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6 }, undefined, undefined, { anim: "fade-up" })),
      col([photo("44jaETSVX2I", { ar: "1:1", mask: "none" })], d({ valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]),
};
