// Warm · bento services: stacked header, a brand-coloured feature tile and soft tiles with duotone icons.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";

export const services: Design = {
  key: "warm_services_bento",
  theme: "warm",
  category: "services",
  pattern: "bento",
  name: T("خدمات بكروت ناعمة", "Services in soft tiles"),
  tags: ["خدمات", "أسعار", "عائلي", "services", "prices", "family"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات", "Services"), surface: "sunken" }, d({ pad: "normal" }), [
    stackHead(["خدماتنا", "Our services"], ["كل اللي العيلة {accent:محتاجاه} في مكان واحد.", "Everything the family {accent:needs} in one place."],
      ["أسعار البداية واضحة، والخطة بتتشرح للكبير والصغير.", "Clear starting prices, and a plan explained to grown-ups and children alike."]),
    row("1", [col([el("services", { variant: "bento" })])]),
  ]),
};
