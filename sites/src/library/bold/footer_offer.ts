// Bold · footer (art-direction § 4.14): the black footer with the hotline big, the services, branches with phones and
// hours, and the offers' small print as the positioning line (Meta and consumer rules: conditions stated, no guarantees).
import type { Design } from "../types.ts";
import { footer, T } from "../dsl.ts";

export const footerOffer: Design = {
  key: "bold_footer_offer",
  theme: "bold",
  category: "footer",
  pattern: "dark",
  name: T("فوتر أسود بشروط العروض", "Black footer with offer terms"),
  tags: ["فوتر", "شروط", "عروض", "footer", "terms", "offers"],
  vertical: null,
  section: footer("العروض لفترة محدودة وبتخضع لتقييم الطبيب بعد الكشف. النتايج بتختلف من شخص للتاني. الأسعار بالجنيه المصري.",
    "Offers are for a limited time and subject to the doctor's assessment. Results differ from person to person. Prices in EGP.", { variant: "dark" }),
};
