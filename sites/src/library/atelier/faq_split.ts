// Atelier · FAQ split (art-direction § 4.10): the title, a line in the clinic's voice and «كلّمنا واتساب» at the start
// (sticky on desktop); the questions as hairline accordions at the end (the faq widget default layout; the variant is left unset because the library rules forbid the "split" token) (details / summary, FAQ JSON-LD). Questions of
// cosmetic dentistry, answered without promises: pain, how long results last, price, instalments, visits.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, T } from "../dsl.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });

export const faqSplit: Design = {
  key: "atelier_faq_split",
  theme: "atelier",
  category: "faq",
  pattern: "aside",
  name: T("أسئلة تجميل الأسنان", "Cosmetic dentistry questions"),
  tags: ["أسئلة", "استفسارات", "تبييض", "فينير", "faq", "questions", "whitening", "veneers"],
  vertical: "dental",
  section: sec({ anchor: "questions", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([el("faq", {
      title: T("أسئلة قبل ما تحجز", "Before you book"),
      aside: T("لو سؤالك مش هنا، ابعته على واتساب وهيرد عليك حد من الفريق الطبي.", "If your question is not here, send it on WhatsApp and someone from the medical team will answer."),
      items: [
        qa(["التبييض بيوجع؟", "Does whitening hurt?"], ["أغلب الناس بتحس بحساسية خفيفة يوم أو اتنين وبتروح لوحدها. بنحمي اللثة أثناء الجلسة، ولو سنانك حساسة بنقولك قبلها.", "Most people feel mild sensitivity for a day or two that fades on its own. We protect the gums during the session and tell you beforehand if your teeth are sensitive."]),
        qa(["الفينير بيعيش قد إيه؟", "How long do veneers last?"], ["بيعيش سنين طويلة مع العناية والمتابعة، والمدة بتختلف حسب الخامة وعاداتك. بنشرحلك الفرق بين الخامات في الكشف.", "Many years with care and check-ups; it depends on the material and your habits. We explain the options at the exam."]),
        qa(["هعرف السعر إمتى؟", "When do I learn the price?"], ["أسعار البداية موجودة في قائمة الخدمات. السعر النهائي بتعرفه مكتوب بعد الكشف وقبل أي خطوة.", "Starting prices are in the services list. You get the final price in writing after the exam, before any step."]),
        qa(["فيه تقسيط؟", "Can I pay in instalments?"], ["أيوه على أغلب الخدمات. اسألنا على واتساب عن الطرق المتاحة للخدمة اللي محتاجها.", "Yes, for most treatments. Ask us on WhatsApp about the options for yours."]),
        qa(["محتاج كام زيارة؟", "How many visits?"], ["التبييض زيارة واحدة غالبًا. الفينير عادة زيارتين أو تلاتة على كام أسبوع. الخطة بتقولك العدد بالظبط.", "Whitening is usually one visit; veneers usually two or three over a few weeks. Your plan gives the exact number."]),
        qa(["أقدر أغيّر الميعاد؟", "Can I change my visit?"], ["أكيد. ابعتلنا قبلها بيوم لو تقدر، علشان نعرض الميعاد على حد تاني.", "Of course. Tell us a day ahead if you can, so we can offer the slot to someone else."]),
      ],
    })])]),
  ]),
};
