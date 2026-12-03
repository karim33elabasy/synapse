// Warm · the whole-site template «دافي — عائلي» (family medicine / family clinic): home (family hero → soft bento
// services → the first visit step by step → parents' words → doctors → follow-up package → numbers and promises →
// booking → FAQ → branches → the one centred CTA band → cream footer), plus About, Services, Doctors, Contact and the
// privacy page. Works with no photo at all (rings plates, mono portraits).
import { bookingSec } from "../template.ts";
import { check, col, d, eyebrow, h, needs, p, row, sec, T } from "../dsl.ts";
import { pageHead, siteTemplate } from "./_site.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { firstVisit } from "./first_visit.ts";
import { offer } from "./offer.ts";
import { testimonials } from "./testimonials.ts";
import { statsTrust } from "./stats_trust.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

/** The FAQ design with a hairline on top (a page section, not the library row: it follows a section on the same surface). */
export const faqRuled = { ...faq.section, style: d({ pad: "normal", rule: "top" }) };

export const story = sec({ anchor: "story" }, d({ pad: "normal" }), [
  row("5-7", [
    col([eyebrow("حكايتنا", "Our story"), h("h2", "عيادة تعرف | العيلة {accent:كلها}.", "A clinic that knows | the whole {accent:family}.")], d({ gap: 4 })),
    col([
      p("فتحنا {clinic} علشان يبقى للعيلة دكتور واحد بيعرف تاريخها: الأطفال وهم بيكبروا، والكبار في متابعتهم. مش رقم في طابور.",
        "We opened {clinic} so a family has one doctor who knows its history: children as they grow, grown-ups in their follow-ups. Not a number in a queue."),
      p("المواعيد عندنا بالحجز، والكشف واخد وقته، وكل علاج بيتشرح ويتكتب. ولو عندك سؤال بعد الزيارة، واتساب موجود.",
        "Visits are by appointment, each takes its time, and every treatment is explained and written down. A question after the visit? WhatsApp is there."),
      check([["دكتور بيعرف تاريخكم", "A doctor who knows your history"], ["وقت كافي لكل زيارة", "Time for every visit"], ["مكان مريح للأطفال", "A place comfortable for children"], ["متابعة بعد الكشف", "Follow-up after the visit"]], true),
    ], d({ gap: 5 })),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);

export const home = siteTemplate({
  key: "warm_home", position: 3,
  name: ["دافي — عائلي", "Warm — family"],
  description: ["موقع عيادة عائلية كامل: هيرو دافي بصورة رعاية، لوحة أسعار، أول زيارة خطوة بخطوة، كلام المرضى، الأطباء، باقة، الفروع — وصفحات من نحن والخدمات والأطباء والتواصل.",
    "A complete family-clinic site: a warm hero with a photo of care, a price board, the first visit step by step, patients' words, doctors, a package, branches — plus About, Services, Doctors and Contact."],
  home: [hero, services, firstVisit, testimonials, doctors, offer, statsTrust, bookingSec(undefined, "sunken"), faqRuled, contact, cta],
  pages: [
    { slug: "services", title: ["الخدمات", "Services"], sections: [
      pageHead(["الخدمات", "Services"], ["كل اللي العيلة | {accent:محتاجاه}.", "Everything the family | {accent:needs}."],
        ["كشوفات الكبار والصغيرين والمتابعة — بأسعار بداية واضحة.", "Visits for grown-ups and children, and follow-ups — with clear starting prices."], "E0xu1n9yiPk"),
      servicesList, offer, faqRuled, cta] },
    { slug: "doctors", title: ["الأطباء", "Doctors"], sections: [
      pageHead(["الأطباء", "Doctors"], ["ناس بتحب | {accent:شغلها}.", "People who love | their {accent:work}."],
        ["اتعرّف على اللي هيكشف عليكم قبل ما تيجوا.", "Meet the people who will see you before you come."]),
      doctorsSpotlight, { ...doctors, section: needs(doctors.section, "doctors2") }, bookingSec(undefined, "default"), cta] },
    { slug: "about", title: ["من نحن", "About us"], sections: [
      pageHead(["من نحن", "About us"], ["دكتور العيلة، | {accent:قريب منكم}.", "The family doctor, | {accent:close to you}."],
        ["{clinic} في {branch}: عيادة عائلية بمواعيد مسبقة ووقت كافي لكل زيارة.", "{clinic} in {branch}: a family clinic by appointment, with time for every visit."], "aOnJSN230sA"),
      story, doctorsSpotlight, statsTrust, testimonials, cta] },
    { slug: "contact", title: ["الفروع والتواصل", "Branches & contact"], sections: [
      pageHead(["تواصلوا معانا", "Contact us"], ["ابعتوا، اتصلوا، | {accent:أو تعالوا}.", "Message, call, | {accent:or drop by}."],
        ["واتساب أسرع طريقة، والحجز أونلاين مفتوح طول الوقت.", "WhatsApp is fastest; online booking is always open."], null),
      contact, bookingSec(undefined, "default"), faqRuled] },
  ],
  footer: ["عيادة عائلية بمواعيد مسبقة ووقت كافي لكل زيارة.", "A family clinic by appointment, with time for every visit."],
});
