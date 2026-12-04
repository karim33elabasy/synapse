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
  tags: ["أسئلة", "اعتراضات", "ألم", "faq", "objections", "questions"],
  vertical: null,
  section: sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([el("faq", {
      variant: "split",
      title: T("قبل ما تحجز.", "Before you book."),
      aside: T("الأسئلة اللي بتوصلنا كل يوم على واتساب، بإجابات واضحة.", "The questions we get on WhatsApp every day, answered plainly."),
      // Fix round 5 (CRITIQUE5 P1-5): every question names its subject (never a bare «بيوجع؟» on a dental home).
      items: [
        qa(["العلاج بيوجع؟", "Does the treatment hurt?"], ["أغلب الناس بتحس بحاجة خفيفة. اسأل الطبيب قبل ما يبدأ عن البنج الموضعي أو التبريد حسب العلاج.", "Most people feel something mild. Ask the doctor before starting about local anaesthetic or cooling for your treatment."]),
        qa(["العلاج هيحتاج كام جلسة؟", "How many sessions will the treatment take?"], ["بيتحدد بعد الكشف حسب حالتك، وتعرف العدد والسعر قبل ما تبدأ.", "It is set after the check-up for your case; you know the number and the price before you start."]),
        qa(["نتيجة العلاج بتدوم قد إيه؟", "How long do the results last?"], ["بتختلف من شخص للتاني وحسب العناية بعدها. الطبيب بيقولك المتوقع ليك بصراحة.", "It differs from person to person and with aftercare. The doctor tells you plainly what to expect."]),
        qa(["السعر ده نهائي؟", "Is this the final price?"], ["السعر اللي على الموقع «يبدأ من». السعر النهائي بيتحدد بعد الكشف، ومن حقك تسأل عن أي إضافة قبل ما توافق.", "The price on the site is a «from» price. The final price is set after the check-up; ask about any extra before you agree."]),
        qa(["لو مش مرتاح بعد الكشف؟", "What if I'm not sure after the check-up?"], ["مش لازم تكمّل. بتدفع الكشف بس، وتفكر براحتك.", "No. You pay for the check-up only and take your time."]),
      ],
    })])]),
  ]),
};
