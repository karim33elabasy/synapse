// Clinical · bento services (art-direction § 4.3; fix round P1-7): split header, one dark feature tile and small tiles
// that lead with the service name and its «from» price — no icon tiles (core `icons: false`), no instalment chips. Phone: the feature tile full width, then two columns.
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
    splitHead(["الخدمات والأسعار", "Services & prices"], ["خدماتنا، {accent:واحدة واحدة}.", "Our services, {accent:one by one}."],
      ["الأسعار تبدأ من المذكور وبتتحدد نهائيًا بعد الكشف.", "Prices start from what is shown and are final after the check-up."]),
    row("1", [col([el("services", { variant: "bento", icons: false })])]),
  ]),
};
