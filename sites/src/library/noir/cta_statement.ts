// Noir · the closing statement (art-direction § 4.13): the page's ONE centred section, on the sunken black — a thin /
// bold two-weight line with one champagne word, the CTA pair («ابعت صورة ابتسامتك» on WhatsApp) and a caps line.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, row, sec, T } from "../dsl.ts";
import { byV, vh } from "../clinical/_vert.ts";

export const ctaStatement: Design = {
  key: "noir_cta_statement",
  theme: "noir",
  category: "cta",
  pattern: "statement",
  name: T("خاتمة بعنوان رفيع وتقيل", "Closing two-weight statement"),
  tags: ["دعوة", "حجز", "خاتمة", "واتساب", "cta", "book", "closing", "whatsapp"],
  vertical: null,
  section: sec({ anchor: "next", surface: "sunken" }, d({ pad: "airy", align: "center" }), [row("1", [col([
    eyebrow("استشارة بالحجز", "By appointment"),
    vh("h2", ["الخطوة الجاية | **تبدأ {accent:باستشارة}.**", "The next step | **starts with a {accent:consultation}.**"], { dental: ["ابتسامتك الجاية | **تبدأ {accent:بصورة}.**", "Your next smile | **starts with a {accent:photo}.**"] }),
    byV(ctas("احجز استشارة", "Book a consultation", ["اسأل على واتساب", "Ask on WhatsApp"]), { dental: { items: (ctas("احجز استشارة", "Book a consultation", ["ابعت صورة ابتسامتك", "Send a photo of your smile"]).props as { items: unknown }).items } }),
  ], d({ gap: 6, align: "center", maxw: 960 }))])]),
};
