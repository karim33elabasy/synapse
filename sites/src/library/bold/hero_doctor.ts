// Bold · hero_doctor (art-direction § 4.2.4, recipe C): doctor-led trust on the dark band — a statement H1 across the
// page, then the doctor spotlight (portrait or a mono plate with the initial, name, title, credentials as a ruled
// two-column list, the doctor's own line, «احجز» filled). In Egypt the doctor is the brand; never a stock face.
import type { Design } from "../types.ts";
import { col, d, el, h, row, sec, T } from "../dsl.ts";
import { label } from "./_kit.ts";

export const heroDoctor: Design = {
  key: "bold_hero_doctor",
  theme: "bold",
  category: "hero",
  pattern: "hero_doctor",
  name: T("هيرو الطبيب على الأسود", "Doctor-led hero on black"),
  tags: ["هيرو", "الطبيب", "استشارة", "دكتور", "hero", "doctor", "consultation"],
  vertical: null,
  section: sec({ anchor: "top", surface: "dark" }, d({ pad: "normal" }, undefined, { pt: 6 }), [
    row("8-4", [
      col([
        label("استشارة مع الطبيب", "A consultation with the doctor"),
        h("h1", "الاستشارة مع {accent:الدكتور} نفسه.", "Your consultation with {accent:the doctor} himself."),
      ], d({ gap: 5 })),
      col([el("text", { text: T("كشف وخطة مكتوبة وسعر قبل أي خطوة. الطبيب اللي بيكشف هو اللي بيعالج.", "A check-up, a written plan and a price before any step. The doctor who examines you treats you.") })], d({ valign: "end" })),
    ], d({ valign: "end", gap: 9 }, undefined, { gap: 5 })),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      quote: T("هقولك بصراحة إيه اللي هيفرق معاك وإيه اللي ملوش لازمة، قبل ما تدفع أي حاجة.", "I tell you plainly what will make a difference and what will not, before you pay anything."),
      creds: [
        { text: T("اكتب شهادتك (مثلًا: ماجستير جامعة القاهرة)", "Your degree (e.g. MSc, Cairo University)") },
        { text: T("اكتب الزمالة أو العضوية", "Your fellowship or membership") },
        { text: T("سنين الخبرة", "Years of practice") },
        { text: T("الفروع اللي بتكشف فيها", "The branches you see patients in") },
      ],
      button: true,
    })])]),
  ]),
};
