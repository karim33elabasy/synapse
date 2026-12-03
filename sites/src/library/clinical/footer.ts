// Clinical · footer (art-direction § 4.14): dark band — wordmark, one-line positioning, the hotline large; columns for
// services, branches with phones and hours; legal line. Phone: the columns become accordions.
import type { Design } from "../types.ts";
import { footer, T } from "../dsl.ts";

export const footerDark: Design = {
  key: "clinical_footer_dark",
  theme: "clinical",
  category: "footer",
  pattern: "columns",
  name: T("فوتر داكن بالأعمدة", "Dark footer with columns"),
  tags: ["فوتر", "footer", "contact"],
  vertical: null,
  section: footer("مواعيد بالحجز المسبق، أسعار معلنة، وفروع قريبة منك.", "By appointment, with published prices and branches near you."),
};
