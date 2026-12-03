// Warm · footer on the sunken cream (the closing CTA band above is the deep-sage one): wordmark, one line, the hotline,
// services, branches with phones, hours. Phone: accordions.
import type { Design } from "../types.ts";
import { footer, T } from "../dsl.ts";

export const footerSunken: Design = {
  key: "warm_footer_sunken",
  theme: "warm",
  category: "footer",
  pattern: "columns",
  name: T("فوتر كريمي بالأعمدة", "Cream footer with columns"),
  tags: ["فوتر", "footer", "contact"],
  vertical: null,
  section: footer("عيادة عائلية بمواعيد مسبقة ووقت كافي لكل زيارة.", "A family clinic by appointment, with time for every visit.", { variant: "sunken" }),
};
