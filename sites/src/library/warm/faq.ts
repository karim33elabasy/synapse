// Warm · FAQ split (fix round: neutral questions by default, the parents' set for pediatrics; no instalment claim), the title and the
// WhatsApp question at the start, the accordion on hairlines at the end.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, sellsItem, T } from "../dsl.ts";
import { byV } from "../clinical/_vert.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const WAIT = qa(["هستنى كتير؟", "Will I wait long?"], ["المواعيد بالحجز، ولو فيه تأخير بنبلغك قبلها على واتساب.", "Visits are by appointment; if we run late we let you know on WhatsApp."]);
const PRICE = qa(["الكشف بكام؟ وفيه إعادة؟", "How much is a visit? Is there a return visit?"], ["لو الكشف ليه سعر منشور هتلاقيه في قائمة الخدمات، ونظام الإعادة بنقوله وقت الحجز.", "If the visit has a published price it is in the services list; we explain return visits when you book."]);
const URGENT = qa(["لو الحالة مستعجلة؟", "What if it is urgent?"], ["كلمنا على التليفون نشوف أقرب ميعاد، ولو طوارئ روح أقرب مستشفى على طول.", "Call us for the nearest slot; in an emergency go straight to the nearest hospital."]);

export const faq: Design = {
  key: "warm_faq_split",
  theme: "warm",
  category: "faq",
  pattern: "split",
  name: T("أسئلة الأهالي", "Parents' questions"),
  tags: ["أسئلة", "أهالي", "أطفال", "faq", "questions", "parents"],
  vertical: null,
  section: sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal" }), [row("1", [col([byV(el("faq", {
    title: T("أسئلة بتتكرر", "Questions we hear"),
    aside: T("لو سؤالك مش هنا، ابعته وإحنا نرد.", "If your question is not here, send it to us."),
    items: [WAIT, PRICE,
      qa(["أجيب معايا إيه؟", "What should I bring?"], ["البطاقة، وأي تحاليل أو أشعة قديمة، وأسماء الأدوية اللي بتاخدها.", "Your ID, any earlier tests or scans, and the names of the medicines you take."]),
      qa(["أقدر أسأل قبل ما أحجز؟", "Can I ask before booking?"], ["أكيد، ابعت سؤالك على واتساب ونرد عليك في مواعيد العمل.", "Of course: send your question on WhatsApp and we answer during opening hours."]),
      URGENT],
  }), {
    pediatrics: { title: T("أسئلة الأهالي", "Parents ask"), items: [
      qa(["لو الطفل سخن بالليل أعمل إيه؟", "My child has a fever at night — what now?"], ["ابعتلنا على واتساب بالحرارة والأعراض، وفي الحالات الطارئة روح أقرب طوارئ على طول.", "Message us on WhatsApp with the temperature and symptoms; in an emergency go straight to the nearest emergency room."]),
      sellsItem(qa(["بتعملوا التطعيمات؟", "Do you give vaccines?"], ["اسألنا على واتساب عن التطعيمات المتاحة ومواعيدها، وهات كارنيه التطعيمات معاك.", "Ask us on WhatsApp which vaccines we give and when, and bring the vaccination card."]), "vaccines"),
      WAIT, PRICE] },
  })])])]),
};
