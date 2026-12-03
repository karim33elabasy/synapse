// Bold · price list (art-direction § 4.6): a statement header and the services as heavy ruled rows with big prices.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";

export const services: Design = {
  key: "bold_services_prices",
  theme: "bold",
  category: "services",
  pattern: "list_ruled",
  name: T("قائمة أسعار جريئة", "Bold price list"),
  tags: ["أسعار", "خدمات", "عروض", "prices", "services", "offers"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal" }), [
    row("1", [col([eyebrow("الأسعار", "Prices"), h("h2", "السعر {accent:قبل} ما تيجي.", "The price {accent:before} you come.")], d({ gap: 4 }))]),
    row("1", [col([el("services", { variant: "list_ruled" })])]),
  ]),
};
