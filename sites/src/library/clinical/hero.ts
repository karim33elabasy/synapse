// Clinical · hero_booking (art-direction § 4.2.2): H1 + lead + checks at the start (insurers live once, in the trust grid); the booking card on a
// rings art plate at the end (no photo needed: the Clinical mockup has none). Phone: the card under the text.
import type { Design } from "../types.ts";
import { check, cls, col, d, el, eyebrow, h, lead, photo, row, sec, T } from "../dsl.ts";

export const hero: Design = {
  key: "clinical_hero_booking",
  theme: "clinical",
  category: "hero",
  pattern: "hero_booking",
  name: T("هيرو الحجز أولًا", "Booking-first hero"),
  tags: ["هيرو", "حجز", "مواعيد", "hero", "booking", "appointments"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("1-1", [
      col([
        eyebrow("حجز أونلاين · {branch}", "Online booking · {branch}"),
        h("h1", "احجز دكتورك المناسب | {accent:في دقيقة}.", "Book the right doctor | {accent:in a minute}."),
        lead("اختار الخدمة والفرع والمعاد اللي يناسبك، وهنأكد معاك بمكالمة أو رسالة واتساب.",
          "Choose the service, branch and time that suit you; we confirm by a call or a WhatsApp message."),
        check([["أسعار معلنة قبل الحجز", "Prices shown before you book", "prices"], ["تأكيد بمكالمة أو واتساب", "Confirmed by a call or WhatsApp"],
          ["خطة وسعر مكتوبين قبل البدء", "A written plan and price first", "promise:written_plan"], ["مواعيد الفروع واضحة", "Clear hours at every branch", "hours"]], true),
        // Fix round 3 (CRITIQUE3 P2-24): between 820 and 1240 the card falls under the fold — a compact next-slot strip
        // in the copy column keeps booking in the first screen (hidden at other widths).
        el("callout", { label: T("أقرب ميعاد متاح", "Next free slot"), value: T("احجز في دقيقة", "Book in a minute"), sub: T("{branch}", "{branch}"), dot: true, live: "next" }, cls(["nx-strip"])),
      // The text stands level with the card's title (P1-27): the full card is taller than the first screen, so a
      // centred column left the top half of the hero empty at 1440.
      ], d({ valign: "start", gap: 6, pt: 4 }, { pt: 0 }, { pt: 0 }, { anim: "fade-up" })),
      col([
        photo(null, { plate: "rings", cls: ["backdrop"] }),
        el("booking", { variant: "card" }),
      ]),
    // Tablet: the card under the text at full width (beside it, 5/12 of 768 px truncates the doctor and branch names).
    ], d({ gap: 10, valign: "start" }, { stack: true, gap: 8 }, { gap: 7 })),
  ]),
};
