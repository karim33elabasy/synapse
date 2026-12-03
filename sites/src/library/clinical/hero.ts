// Clinical · hero_booking (art-direction § 4.2.2): H1 + lead + checks + insurers at the start; the booking card on a
// rings art plate at the end (no photo needed: the Clinical mockup has none). Phone: the card under the text.
import type { Design } from "../types.ts";
import { check, col, d, el, eyebrow, h, lead, photo, row, sec, T } from "../dsl.ts";

export const hero: Design = {
  key: "clinical_hero_booking",
  theme: "clinical",
  category: "hero",
  pattern: "hero_booking",
  name: T("هيرو الحجز أولًا", "Booking-first hero"),
  tags: ["هيرو", "حجز", "مواعيد", "hero", "booking", "appointments"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("7-5", [
      col([
        eyebrow("حجز أونلاين · {branch}", "Online booking · {branch}"),
        h("h1", "احجز دكتورك المناسب | {accent:في دقيقة}.", "Book the right doctor | {accent:in a minute}."),
        lead("اختار الخدمة والفرع والمعاد اللي يناسبك، وهنأكد معاك بمكالمة أو رسالة واتساب.",
          "Choose the service, branch and time that suit you; we confirm by a call or a WhatsApp message."),
        check([["أسعار معلنة قبل الحجز", "Prices shown before you book"], ["تأكيد بمكالمة أو واتساب", "Confirmed by a call or WhatsApp"],
          ["خطة وسعر مكتوبين قبل البدء", "A written plan and price first"], ["مواعيد الفروع واضحة", "Clear hours at every branch"]], true),
        el("insurance", { variant: "inline", items: [] }),
      ], d({ valign: "center", gap: 6 }, undefined, undefined, { anim: "fade-up" })),
      col([
        photo(null, { plate: "rings", cls: ["backdrop"] }),
        el("booking", { variant: "card" }),
      ]),
    // Tablet: the card under the text at full width (beside it, 5/12 of 768 px truncates the doctor and branch names).
    ], d({ gap: 10, valign: "center" }, { stack: true, gap: 8 }, { gap: 7 })),
  ]),
};
