// Bold · FAQ for objections (art-direction § 4.10, recipe A step 7): the questions people ask on WhatsApp before they
// book — pain, sessions, how long it lasts, the final price, instalments, «لو معجبنيش» — honest answers with no
// guarantees, the split title with «لسه عندك سؤال؟» and WhatsApp at the start. FAQ JSON-LD from the widget.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, T } from "../dsl.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });

export const faqObjections: Design = {
  key: "bold_faq_objections",
  theme: "bold",
  category: "faq",
  pattern: "split",
  name: T("أسئلة قبل الحجز", "Questions before booking"),
  tags: ["أسئلة", "اعتراضات", "تقسيط", "ألم", "faq", "objections", "questions"],
  vertical: null,
  section: sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([el("faq", {
      variant: "split",
      title: T("قبل ما {accent:تحجز}.", "Before you {accent:book}."),
      aside: T("الأسئلة اللي بتوصلنا كل يوم على واتساب، بإجابات واضحة.", "The questions we get on WhatsApp every day, answered plainly."),
      items: [
        qa(["بيوجع؟", "Does it hurt?"], ["أغلب الناس بتحس بحاجة خفيفة. الطبيب بيشرحلك قبل ما يبدأ، وفيه بنج موضعي أو تبريد حسب العلاج.", "Most people feel something mild. The doctor explains first; local anaesthetic or cooling depending on the treatment."]),
        qa(["هحتاج كام جلسة؟", "How many sessions?"], ["بيتحدد بعد الكشف حسب حالتك. بنكتبلك العدد والسعر قبل ما تبدأ.", "Set after the check-up, for your case. We write down the number and the price before you start."]),
        qa(["النتيجة بتدوم قد إيه؟", "How long does it last?"], ["بتختلف من شخص للتاني وحسب العناية بعدها. الطبيب بيقولك المتوقع ليك بصراحة.", "It differs from person to person and with aftercare. The doctor tells you plainly what to expect."]),
        qa(["السعر ده نهائي؟", "Is this the final price?"], ["السعر المكتوب «يبدأ من». السعر النهائي بتعرفه بعد الكشف وقبل أي خطوة، ومفيش حاجة بتتضاف من غير ما توافق.", "The listed price is «from». You get the final one after the check-up, before any step; nothing is added without your consent."]),
        qa(["فيه تقسيط؟", "Can I pay in instalments?"], ["أيوه، عن طريق valU أو التقسيط مع البنوك حسب الموافقة. وكمان InstaPay وكاش وفيزا.", "Yes, through valU or bank instalments subject to approval; also InstaPay, cash and card."]),
        qa(["لو مش مرتاح بعد الكشف؟", "What if I'm not sure after the check-up?"], ["مش لازم تكمّل. بتدفع الكشف بس، وتاخد الخطة مكتوبة وتفكر براحتك.", "You don't have to continue. You pay for the check-up only and take the written plan home."]),
      ],
    })])]),
  ]),
};
