// Bold · hero_offer (art-direction § 4.2.5): the price is the headline — a sticker eyebrow, a heavy H1, the offer card
// (price from the clinic's own service list, old price struck, validity, instalments line, WhatsApp first) and a
// square photo at the end. Phone: the offer before the photo, CTA in the thumb zone.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, lead, proof, row, sec, T, orIf } from "../dsl.ts";
import { photo } from "./_kit.ts";
import { vh, vphoto } from "../clinical/_vert.ts";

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
        eyebrow("{clinic} · {branch}", "{clinic} · {branch}"),
        orIf(vh("h1", ["اعرف علاجك | {accent:من أول زيارة}.", "Know your treatment | {accent:from the first visit}."], {
          dental: ["ابتسامة أفتح | {accent:من أول زيارة}.", "A brighter smile | {accent:from the first visit}."],
          derma: ["بشرة أنضف | {accent:من أول جلسة}.", "Clearer skin | {accent:from the first session}."],
        }), "page_price", ["سعر واضح | {accent:من أول زيارة}.", "A clear price | {accent:from the first visit}."]),
        orIf(lead("كشف، وبعده تعرف الخطة والتكلفة قبل أي خطوة. احجز على واتساب في دقيقة.", "A check-up, then the plan and the cost before any step. Book on WhatsApp in a minute."), "promise:written_plan", ["كشف وخطة مكتوبة وسعر واضح قبل أي خطوة. احجز على واتساب في دقيقة.", "A check-up, a written plan and a clear price before any step. Book on WhatsApp in a minute."]),
        el("offer", { variant: "card", sticker: T("عرض", "Offer") }),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6 }, undefined, undefined, { anim: "fade-up" })),
      col([vphoto(photo("fyD9fsd5gs4", { ar: "4:5", mask: "none", phoneAr: "4:3", tabletAr: "16:9" }), { dental: "Vx71zsOqtSU", derma: "aZliw_XDfUU" })], d({ valign: "start" })),
    // Tablet (P1-26): the photo under the offer at full width, not a small square beside it.
    ], d({ gap: 9 }, { stack: true, gap: 7 }, { gap: 6 })),
  ]),
};
