// Clinical · bento services (art-direction § 4.3): split header, one dark feature tile (instalments chips, price) and
// small tiles with an inline icon, name and «from» price. Phone: the feature tile full width, then two columns.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const services: Design = {
  key: "clinical_services_bento",
  theme: "clinical",
  category: "services",
  pattern: "bento",
  name: T("الخدمات بنتو بكارت مميز", "Bento services with a feature tile"),
  tags: ["خدمات", "أسعار", "بنتو", "services", "prices", "bento"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات والأسعار", "Services & prices") }, d({ pad: "normal" }), [
    splitHead(["الخدمات والأسعار", "Services & prices"], ["كل خدمة بسعرها، {accent:من غير مفاجآت}.", "Every service with its price, {accent:no surprises}."],
      ["الأسعار تبدأ من المذكور وبتتحدد نهائيًا بعد الكشف. كل الخطط بتتكتب وتتسلّملك.", "Prices start from what is shown and are final after the check-up. Every plan is written and handed to you."]),
    row("1", [col([el("services", { variant: "bento", installments: T("تقسيط متاح · اسأل عن التفاصيل", "Instalments available · ask us") })])]),
  ]),
};
