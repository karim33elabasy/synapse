// Clinical · doctor spotlight (art-direction § 4.4): the clinic's lead doctor large — portrait (or mono plate) at the
// start, their words in the display face, name and title, how they work as a ruled two-column list, book button.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const doctorsSpotlight: Design = {
  key: "clinical_doctors_spotlight",
  theme: "clinical",
  category: "doctors",
  pattern: "spotlight",
  name: T("الطبيب المسؤول في الصدارة", "Lead doctor spotlight"),
  tags: ["طبيب", "استشاري", "مؤهلات", "doctor", "consultant", "spotlight", "credentials"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الدكتور", "The doctor") }, d({ pad: "normal" }), [
    splitHead(["الطبيب المسؤول", "Lead doctor"], ["مين {accent:هيتابع} حالتك.", "Who {accent:follows} your case."],
      ["الدكتور بيشوفك بنفسه من أول كشف، وبيتابع معاك لحد آخر زيارة.", "The doctor sees you from the first visit and follows up until the last one."]),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      quote: T("أي قرار علاجي بيتاخد بعد ما المريض يفهم حالته كويس ويعرف التكلفة. ده حقه قبل ما يكون نظامنا.",
        "Every treatment decision is made once the patient understands the case and knows the cost. That is their right before it is our policy."),
      signature: T("Consultant", "Consultant"),
      creds: [
        { text: T("عضو نقابة أطباء مصر", "Member of the Egyptian Medical Syndicate") },
        { text: T("بيكشف بنفسه في كل زيارة", "Sees you in person at every visit") },
        { text: T("خطة وتكلفة مكتوبين قبل البدء", "A written plan and cost before starting") },
        { text: T("متابعة على واتساب بعد الكشف", "Follow-up on WhatsApp after the visit") },
      ],
      button: true,
    })])], d({ mt: 9 }, undefined, { mt: 6 })),
  ]),
};
