// Clinical · FAQ split (art-direction § 4.10): the title and «لسه عندك سؤال؟» + WhatsApp at the start, the accordion on
// hairlines at the end (details / summary, no JS, FAQ JSON-LD). Questions a booking clinic is really asked.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, T } from "../dsl.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });

export const faq: Design = {
  key: "clinical_faq_split",
  theme: "clinical",
  category: "faq",
  pattern: "split",
  name: T("أسئلة الحجز والأسعار", "Booking and price questions"),
  tags: ["أسئلة", "استفسارات", "حجز", "faq", "questions", "booking"],
  vertical: null,
  section: sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", {
    variant: "split",
    title: T("قبل ما تحجز", "Before you book"),
    aside: T("أكتر حاجات بنتسأل عنها على التليفون.", "What we are asked most on the phone."),
    items: [
      qa(["الحجز بيتأكد إزاي؟", "How is a booking confirmed?"], ["بعد ما تختار الميعاد، حد من الاستقبال بيكلمك أو يبعتلك على واتساب خلال ساعات العمل يأكد معاك.", "After you pick a time, reception calls or messages you on WhatsApp during opening hours to confirm."]),
      qa(["سعر الكشف بكام؟", "How much is a visit?"], ["سعر كل كشف مكتوب في قائمة الخدمات. لو محتاج تحاليل أو أشعة، الدكتور بيقولك تكلفتها قبل ما تعملها.", "Every visit price is in the services list. If you need tests or imaging, the doctor tells you their cost first."]),
      qa(["أقدر أقسّط؟", "Can I pay in instalments?"], ["أيوه، في علاجات كتير. اسألنا على واتساب عن الخدمة اللي محتاجها وطرق التقسيط المتاحة ليها.", "Yes, for many treatments. Ask us on WhatsApp about your treatment and its options."]),
      qa(["بتقبلوا تأمين؟", "Do you take insurance?"], ["بنتعامل مع جهات تأمين ونقابات. ابعتلنا اسم جهتك ونرد عليك بالتغطية قبل الزيارة.", "We work with several insurers and syndicates. Send us yours and we confirm the cover before the visit."]),
      qa(["لو اتأخرت أو عايز أغيّر الميعاد؟", "Running late or need to change?"], ["كلّمنا أو ابعت على واتساب، وهنلاقيلك أقرب ميعاد متاح من غير أي رسوم.", "Call or message us and we find you the next free slot, with no fee."]),
      qa(["أجيب معايا إيه؟", "What should I bring?"], ["البطاقة، أي تحاليل أو أشعة قديمة، وأسماء الأدوية اللي بتاخدها.", "Your ID, any previous tests or scans, and the names of the medicines you take."]),
    ],
  })])])]),
};
