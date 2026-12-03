// Atelier · FAQ split (art-direction § 4.10): the title, a line in the clinic's voice and «كلّمنا واتساب» at the start
// (sticky on desktop); the questions as hairline accordions at the end (the faq widget default layout; the variant is left unset because the library rules forbid the "split" token) (details / summary, FAQ JSON-LD). Questions of
// cosmetic dentistry, answered without promises: pain, how long results last, price, instalments, visits.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, sellsItem, T } from "../dsl.ts";
import { byV } from "../clinical/_vert.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const PRICE = qa(["هعرف السعر إمتى؟", "When do I learn the price?"], ["لو الخدمة ليها سعر بداية هتلاقيه في قائمة الخدمات، والسعر النهائي بيتحدد بعد الكشف.", "If a service has a starting price you will find it in the services list; the final price is set after the check-up."]);
const VISITS = qa(["محتاج كام زيارة؟", "How many visits?"], ["ده بيتحدد في الكشف حسب حالتك، والخطة بتقولك العدد بالظبط.", "It is set at the exam for your case; your plan gives the exact number."]);
const CHANGE = qa(["أقدر أغيّر الميعاد؟", "Can I change my visit?"], ["أكيد. ابعتلنا قبلها بيوم لو تقدر، علشان نعرض الميعاد على حد تاني.", "Of course. Tell us a day ahead if you can, so we can offer the slot to someone else."]);

export const faqSplit: Design = {
  key: "atelier_faq_split",
  theme: "atelier",
  category: "faq",
  pattern: "aside",
  name: T("أسئلة قبل ما تحجز", "Questions before you book"),
  tags: ["أسئلة", "استفسارات", "تبييض", "فينير", "faq", "questions", "whitening", "veneers"],
  vertical: null,
  section: sec({ anchor: "questions", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([byV(el("faq", {
      title: T("أسئلة قبل ما تحجز", "Before you book"),
      aside: T("لو سؤالك مش هنا، ابعته على واتساب وهيرد عليك حد من الفريق الطبي.", "If your question is not here, send it on WhatsApp and someone from the medical team will answer."),
      items: [PRICE, VISITS, CHANGE, qa(["أجيب معايا إيه؟", "What should I bring?"], ["أي تقارير أو أشعة أو تحاليل قديمة، وأسماء الأدوية اللي بتاخدها.", "Any earlier reports, scans or tests, and the names of the medicines you take."])],
    }), {
      dental: { items: [
        // Fix round 4 (CRITIQUE4 P0-2): treatment questions only for a clinic that sells the treatment.
        sellsItem(qa(["التبييض بيوجع؟", "Does whitening hurt?"], ["أغلب الناس بتحس بحساسية خفيفة يوم أو اتنين وبتروح لوحدها. بنحمي اللثة أثناء الجلسة، ولو سنانك حساسة بنقولك قبلها.", "Most people feel mild sensitivity for a day or two that fades on its own. We protect the gums during the session and tell you beforehand if your teeth are sensitive."]), "whitening"),
        sellsItem(qa(["الفينير بيعيش قد إيه؟", "How long do veneers last?"], ["بيعيش سنين مع العناية، والمدة بتختلف حسب الخامة وعاداتك. اسأل الدكتور عن الفرق بين الخامات في الكشف.", "It lasts years with care; how long depends on the material and your habits. Ask the dentist about the materials at the check-up."]), "veneers"),
        PRICE, VISITS, CHANGE] },
      derma: { items: [
        qa(["الجلسة مناسبة لبشرتي؟", "Does the session suit my skin?"], ["بنكشف على نوع البشرة الأول، ولو الجلسة مش مناسبة بنقولك وبنقترح البديل.", "We check your skin type first; if a session does not suit you we say so and suggest another."]),
        PRICE, VISITS, CHANGE] },
    })])]),
  ]),
};
