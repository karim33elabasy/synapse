// Warm · services as a «menu board» (fix round, critique P1-7: Warm is not Clinical in green). On the sunken cream: the
// intro at the start (eyebrow, title with the underlined word on its last line, one line on prices, «ask about a price»
// on WhatsApp); at the end one big white rounded board holding the clinic's price list as ruled rows with large prices
// — no icon tiles, no bento, no feature card. Phone: intro, then the board.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, row, sec, T } from "../dsl.ts";
import { vh, vp } from "../clinical/_vert.ts";

export const services: Design = {
  key: "warm_services_bento",
  theme: "warm",
  category: "services",
  pattern: "list_ruled",
  name: T("الخدمات على لوحة أسعار", "Services on a price board"),
  tags: ["خدمات", "أسعار", "قائمة", "عائلي", "services", "prices", "menu", "family"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات", "Services"), surface: "sunken" }, d({ pad: "normal" }), [
    row("5-7", [
      col([
        eyebrow("خدماتنا", "Our services"),
        vh("h2", ["كل اللي محتاجينه | في {accent:مكان} واحد.", "All you need, | in {accent:one} place."], {
          pediatrics: ["من أول كشف | لحد {accent:التطعيمات}.", "From the first visit | to the {accent:vaccines}."],
          dental: ["من التنضيف | لحد {accent:التركيبات}.", "From a clean | to {accent:crowns}."],
          physio: ["جلسات بتتكتب | على {accent:مقاسك}.", "Sessions written | for {accent:you}."],
        }),
        vp(["السعر المكتوب هو بداية الخدمة، والنهائي بنقوله بعد الكشف وقبل أي خطوة.", "The price shown is where a service starts; we tell you the final one after the check-up, before any step."]),
        el("button", { label: T("اسأل عن سعر على واتساب", "Ask about a price on WhatsApp"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
      ], d({ gap: 5, valign: "start" }, undefined, { gap: 4 }, { cls: ["sticky-intro"] })),
      col([
        el("services", { variant: "list_ruled", limit: 7 }),
        el("button", { label: T("كل الخدمات والأسعار", "All services and prices"), link: "/services", variant: "link", size: "md" }),
      ], d({ bg: { color: "surface" }, r: "xl", pt: 7, pb: 6, ps: 8, pe: 8, gap: 4 }, { ps: 6, pe: 6 }, { pt: 5, pb: 4, ps: 5, pe: 5 })),
    ], d({ gap: 11, valign: "start" }, { gap: 7 }, { gap: 7 })),
  ]),
};
