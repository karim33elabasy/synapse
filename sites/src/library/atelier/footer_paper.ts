// Atelier · site footer (art-direction § 4.14) on the sunken paper instead of ink: the wordmark and one line of
// positioning, the hotline in serif digits, then services, branches (with phones) and hours; accordions on phone.
import type { Design } from "../types.ts";
import { footer, T } from "../dsl.ts";

export const footerPaper: Design = {
  key: "atelier_footer_paper",
  theme: "atelier",
  category: "footer",
  pattern: "sunken",
  name: T("فوتر على ورق فاتح", "Footer on light paper"),
  tags: ["فوتر", "مواعيد", "فروع", "footer", "hours", "branches"],
  vertical: null,
  section: footer("عيادة بمواعيد مسبقة: خطة مكتوبة وسعر واضح قبل أي خطوة.", "By appointment: a written plan and a clear price before any step.", { variant: "sunken" }),
};
