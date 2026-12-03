// Atelier · list_ruled (art-direction § 4.3): a sticky intro column (section number, title, intro, a 3:2 side photo)
// beside the services as ruled rows — serif number, name in the display face, one line, «يبدأ من» price, arrow circle.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, photo, row, sec, T } from "../dsl.ts";

export const services: Design = {
  key: "atelier_services_list_ruled",
  theme: "atelier",
  category: "services",
  pattern: "list_ruled",
  name: T("الخدمات في قائمة بخطوط رفيعة", "Services as a ruled list"),
  tags: ["خدمات", "أسعار", "قائمة", "services", "prices", "ruled", "list"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("الخدمات", "Services", 1),
        h("h2", "كل اللي ابتسامتك محتاجاه، تحت سقف واحد.", "Everything your smile needs, under one roof."),
        p("كل خدمة ليها سعر بداية معلن، وخطة مكتوبة بتاخدها معاك قبل أي خطوة.", "Every service has a published starting price and a written plan you take home before any step."),
        photo("Fdku_oMrDvk", { ar: "3:2", mask: "round" }),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([el("services", { variant: "list_ruled", limit: 6, installments: T("تقسيط", "Instalments") })]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
