// Noir · FAQ split (art-direction § 4.10): the two-weight title, a line and WhatsApp at the start (sticky), hairline
// accordions at the end (the faq widget default layout; the variant is left unset because the library rules forbid the "split" token) (details / summary, FAQ JSON-LD). Aesthetic questions — Hollywood smile, veneers, laser —
// answered without promises.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, sellsItem, T } from "../dsl.ts";
import { byV } from "../clinical/_vert.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const SEE = qa(["هعرف الخطة قبل ما نبدأ؟", "Will I know the plan first?"], ["أيوه. بعد الاستشارة بتعرف الخطوات والمدة والتكلفة، ومفيش خطوة قبل ما توافق.", "Yes. After the consultation you know the steps, timing and cost; nothing starts before you agree."]);
const VISITS = qa(["هحتاج كام زيارة؟", "How many visits?"], ["ده بيتحدد في الاستشارة حسب الحالة، والخطة بتقولك العدد والمدة.", "It is set at the consultation for your case; the plan gives the number and the time."]);
const PRICE = qa(["أعرف السعر إمتى؟", "When do I know the price?"], ["لو العلاج ليه سعر بداية هتلاقيه في القائمة، والسعر النهائي بيتحدد بعد الكشف وقبل أي خطوة.", "If a treatment has a starting price it is in the list; the final price is set after the exam, before any step."]);

export const faqSplit: Design = {
  key: "noir_faq_split",
  theme: "noir",
  category: "faq",
  pattern: "aside",
  name: T("أسئلة قبل ما تقرر", "Questions before you decide"),
  tags: ["أسئلة", "هوليوود", "فينير", "ليزر", "faq", "questions", "veneers", "laser"],
  vertical: null,
  section: sec({ anchor: "questions", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([byV(el("faq", {
      title: T("قبل ما تقرر", "Before you decide"),
      aside: T("سؤالك مش هنا؟ ابعته على واتساب ومعاه صورة لو تحب، وهيرد عليك حد من الفريق الطبي.", "Not here? Send it on WhatsApp, with a photo if you like; the medical team answers."),
      items: [SEE, VISITS, PRICE, qa(["أقدر أسأل قبل ما أحجز؟", "Can I ask before booking?"], ["أكيد، ابعت سؤالك على واتساب ونرد عليك في مواعيد العمل.", "Of course: send it on WhatsApp and we answer during opening hours."])],
    }), {
      dental: { items: [
        // Fix round 4 (CRITIQUE4 P0-2): the veneers questions only for a clinic that sells veneers; the rest hold for any.
        sellsItem(qa(["ابتسامة هوليوود يعني إيه بالظبط؟", "What is a Hollywood smile exactly?"], ["هي تصميم لشكل ولون وحجم الأسنان الأمامية، غالبًا بفينير أو كراون. الشكل بيتصمم على مقاس وشك، فالنتيجة مش لازم تبقى بيضا زيادة عن اللزوم.", "A design of the shape, colour and size of the front teeth, usually with veneers or crowns. It is designed for your face, so it need not look too white."]), "veneers"),
        sellsItem(qa(["هشوف النتيجة قبل ما نبدأ؟", "Will I see the result first?"], ["بنعمل تصميم وتجربة قبل التحضير، ومفيش خطوة قبل ما توافق على الشكل.", "We make a design and a try-in before any preparation; nothing happens before you approve the look."]), "veneers"),
        sellsItem(qa(["الفينير محتاج برد للسنان؟", "Do veneers need filing?"], ["حسب الحالة والخامة: أحيانًا برد بسيط جدًا وأحيانًا مش محتاج. ده بيتحدد في الكشف وبنقولك عليه قبلها.", "It depends on the case and material: sometimes very light, sometimes none. The exam decides and we tell you first."]), "veneers"),
        SEE, VISITS, PRICE] },
      derma: { items: [
        sellsItem(qa(["الليزر مناسب لكل أنواع البشرة؟", "Does laser suit every skin type?"], ["الإعدادات بتتختار حسب لون البشرة والشعر بعد الكشف.", "Settings are chosen for your skin and hair colour after an exam."]), "laser"),
        qa(["النتيجة هتبان طبيعية؟", "Will the result look natural?"], ["ده هدف الخطة من الأول: جرعات وجلسات على قد احتياجك، والطبيب بيقولك المتوقع بصراحة.", "That is the aim from the start: doses and sessions as you need them, and the doctor tells you honestly what to expect."]),
        VISITS, PRICE] },
    })])]),
  ]),
};
