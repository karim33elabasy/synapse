// Noir · FAQ split (art-direction § 4.10): the two-weight title, a line and WhatsApp at the start (sticky), hairline
// accordions at the end (the faq widget default layout; the variant is left unset because the library rules forbid the "split" token) (details / summary, FAQ JSON-LD). Aesthetic questions — Hollywood smile, veneers, laser —
// answered without promises.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, T } from "../dsl.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });

export const faqSplit: Design = {
  key: "noir_faq_split",
  theme: "noir",
  category: "faq",
  pattern: "aside",
  name: T("أسئلة ابتسامة هوليوود والليزر", "Hollywood smile and laser questions"),
  tags: ["أسئلة", "هوليوود", "فينير", "ليزر", "faq", "questions", "veneers", "laser"],
  vertical: null,
  section: sec({ anchor: "questions", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([el("faq", {
      title: T("قبل ما تقرر", "Before you decide"),
      aside: T("سؤالك مش هنا؟ ابعته على واتساب ومعاه صورة لو تحب، وهيرد عليك حد من الفريق الطبي.", "Not here? Send it on WhatsApp, with a photo if you like; the medical team answers."),
      items: [
        qa(["ابتسامة هوليوود يعني إيه بالظبط؟", "What is a Hollywood smile exactly?"], ["هي تصميم لشكل ولون وحجم الأسنان الأمامية، غالبًا بفينير أو كراون. الشكل بيتصمم على مقاس وشك، فالنتيجة مش لازم تبقى بيضا زيادة عن اللزوم.", "A design of the shape, colour and size of the front teeth, usually with veneers or crowns. It is designed for your face, so it need not look too white."]),
        qa(["هشوف النتيجة قبل ما نبدأ؟", "Will I see the result first?"], ["أيوه. بنعمل تصميم رقمي وتجربة مؤقتة في بقك، ومفيش تحضير قبل ما توافق على الشكل.", "Yes: a digital design and a temporary try-in in your mouth; no preparation before you approve the look."]),
        qa(["الفينير محتاج برد للسنان؟", "Do veneers need filing?"], ["حسب الحالة والخامة: أحيانًا برد بسيط جدًا وأحيانًا مش محتاج. ده بيتحدد في الكشف وبنقولك عليه قبلها.", "It depends on the case and material: sometimes very light, sometimes none. The exam decides and we tell you first."]),
        qa(["الليزر مناسب لكل أنواع البشرة؟", "Does laser suit every skin type?"], ["الجهاز وإعداداته بتتختار حسب لون البشرة والشعر، ولازم كشف وتجربة صغيرة قبل أول جلسة.", "The device and settings are chosen for your skin and hair colour, after an exam and a small patch test."]),
        qa(["فيه تقسيط؟", "Can I pay in instalments?"], ["أيوه على أغلب العلاجات. اسألنا على واتساب عن المدة والطريقة اللي تناسبك.", "Yes, on most treatments. Ask on WhatsApp about the term and method that suit you."]),
        qa(["هحتاج كام زيارة؟", "How many visits?"], ["الفينير عادة 2–3 زيارات على أسبوعين لتلاتة. الليزر جلسات كل 4–6 أسابيع حسب المنطقة. الخطة بتقولك العدد.", "Veneers usually take 2–3 visits over two to three weeks; laser sessions every 4–6 weeks by area. Your plan gives the number."]),
      ],
    })])]),
  ]),
};
