// Noir · site footer (art-direction § 4.14): on the black with a hairline above — light wordmark, one line, the hotline
// in Instrument Serif, then treatments, branches with phones and hours; accordions on phone.
import type { Design } from "../types.ts";
import { footer, T } from "../dsl.ts";

export const footerDark: Design = {
  key: "noir_footer_dark",
  theme: "noir",
  category: "footer",
  pattern: "dark",
  name: T("فوتر أسود بخط رفيع", "Black footer with a hairline"),
  tags: ["فوتر", "مواعيد", "فروع", "footer", "hours", "branches"],
  vertical: null,
  section: footer("عيادة تجميل بمواعيد مسبقة: تصميم قبل التنفيذ، وسعر مكتوب قبل أي خطوة.", "Aesthetic care by appointment: design before treatment, a written price before any step."),
};
