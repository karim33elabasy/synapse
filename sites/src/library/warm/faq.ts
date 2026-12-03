// Warm · FAQ split: the questions families really ask (fever at night, vaccines, waiting, payment), the title and the
// WhatsApp question at the start, the accordion on hairlines at the end.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, T } from "../dsl.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });

export const faq: Design = {
  key: "warm_faq_split",
  theme: "warm",
  category: "faq",
  pattern: "split",
  name: T("أسئلة الأهالي", "Parents' questions"),
  tags: ["أسئلة", "أهالي", "أطفال", "faq", "questions", "parents"],
  vertical: null,
  section: sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal" }), [row("1", [col([el("faq", {
    title: T("أسئلة الأهالي", "Parents ask"),
    aside: T("لو سؤالك مش هنا، ابعته وإحنا نرد.", "If your question is not here, send it to us."),
    items: [
      qa(["لو الطفل سخن بالليل أعمل إيه؟", "My child has a fever at night — what now?"], ["ابعتلنا على واتساب بالحرارة والأعراض، وفي الحالات الطارئة روح أقرب طوارئ على طول.", "Message us on WhatsApp with the temperature and symptoms; in an emergency go straight to the nearest emergency room."]),
      qa(["بتعملوا التطعيمات؟", "Do you give vaccines?"], ["أيوه، بنتابع جدول التطعيمات وبنفكرك بالميعاد. التطعيمات بتتحسب لوحدها حسب نوعها.", "Yes; we follow the schedule and remind you. Vaccines are charged separately by type."]),
      qa(["هستنى كتير؟", "Will I wait long?"], ["المواعيد بالحجز، ولو فيه تأخير بنبعتلك قبلها على واتساب.", "Visits are by appointment; if we run late we message you beforehand."]),
      qa(["الكشف بكام؟ وفيه إعادة؟", "How much is a visit? Is there a follow-up?"], ["سعر الكشف في قائمة الخدمات، والإعادة خلال أسبوع لنفس الشكوى من غير رسوم.", "The visit price is in the services list; a follow-up within a week for the same complaint is free."]),
      qa(["أقدر أقسّط؟", "Can I pay in instalments?"], ["الباقات والعلاجات الطويلة ممكن تتقسّط. اسألنا عن التفاصيل.", "Packages and longer treatments can be paid in instalments. Ask us for details."]),
    ],
  })])])]),
};
