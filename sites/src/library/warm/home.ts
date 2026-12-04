// Warm · the whole-site template «دافي — عائلي» (family medicine / family clinic): home (family hero → soft bento
// services → the first visit step by step → parents' words → doctors → follow-up package → numbers and promises →
// booking → FAQ → branches → the one centred CTA band → cream footer), plus About, Services, Doctors, Contact and the
// privacy page. Works with no photo at all (rings plates, mono portraits).
import { bookingDoctorSec, bookingSec } from "../template.ts";
import { check, cls, col, d, el, eyebrow, eyebrowOnly, h, headless, needs, own, p, retitle, row, sec, T } from "../dsl.ts";
import { ex, vh, vp } from "../clinical/_vert.ts";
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
    col([eyebrow("حكايتنا", "Our story"), vh("h2", ["عيادة تعرف | مرضاها {accent:بالاسم}.", "A clinic that knows | its patients {accent:by name}."], {
      pediatrics: ["عيادة تعرف | العيلة {accent:كلها}.", "A clinic that knows | the whole {accent:family}."], general: ["عيادة تعرف | العيلة {accent:كلها}.", "A clinic that knows | the whole {accent:family}."] })], d({ gap: 4 })),
    col([
      // Fix round 2 (P0-3): the founding story is the template's — an example the owner rewrites in their own words.
      ex(vp(["فتحنا {clinic} علشان يبقى لكل مريض دكتور بيعرف تاريخه ومتابعته. مش رقم في طابور.",
        "We opened {clinic} so every patient has a doctor who knows their history and follow-ups. Not a number in a queue."], {
        pediatrics: ["فتحنا {clinic} علشان يبقى للعيلة دكتور واحد بيعرف تاريخها: الأطفال وهم بيكبروا. مش رقم في طابور.", "We opened {clinic} so a family has one doctor who knows its history: children as they grow. Not a number in a queue."],
        general: ["فتحنا {clinic} علشان يبقى للعيلة دكتور واحد بيعرف تاريخها: الأطفال وهم بيكبروا، والكبار في متابعتهم.", "We opened {clinic} so a family has one doctor who knows its history: children as they grow, grown-ups in their follow-ups."],
      })),
      p("المواعيد عندنا بالحجز، واسألوا عن أي علاج قبل ما يبدأ.", "Visits are by appointment; ask about any treatment before it starts."),
      el("list", { icon: "check-circle", items: [
        { text: T("نفس الدكتور من الكشف للمتابعة", "The same doctor from check-up to follow-up"), requires: "promise:same_doctor" },
        { text: T("وقت كافي لكل زيارة", "Time for every visit"), requires: "promise:unhurried" },
        { text: T("مكان مريح للأطفال", "A place comfortable for children"), requires: "promise:kids_space" },
        { text: T("متابعة بعد الكشف", "Follow-up after the visit"), requires: "promise:follow_up" },
      ], promises: true, limit: 4 }, cls(["cols-2"])),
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
      pageHead(["الخدمات", "Services"], ["كل خدماتنا، | {accent:في مكان واحد}.", "All our services, | {accent:in one place}."],
        ["الكشوفات والجلسات والمتابعة.", "Visits, sessions and follow-ups."], null, {
          title: { pediatrics: ["كل اللي الأطفال | {accent:محتاجينه}.", "Everything children | {accent:need}."], general: ["كل اللي العيلة | {accent:محتاجاه}.", "Everything the family | {accent:needs}."] },
          intro: { pediatrics: ["كل كشوفات الأطفال في مكان واحد.", "Every children's visit in one place."], general: ["كشوفات الكبار والصغيرين والمتابعة.", "Visits for grown-ups and children, and follow-ups."] },
        }),
      { ...servicesList, section: headless(servicesList.section) }, offer, faqRuled, cta] },
    { slug: "doctors", title: ["الأطباء", "Doctors"], sections: [
      pageHead(["الأطباء", "Doctors"], ["ناس بتحب | {accent:شغلها}.", "People who love | their {accent:work}."],
        ["اتعرّف على اللي هيكشف عليكم قبل ما تيجوا.", "Meet the people who will see you before you come."]),
      // Fix round 6 (CRITIQUE6 P1-3): the grid has its own H2 (not a second «ناس…», not a lone eyebrow); the booking block a heading.
      // Fix round 4 (CRITIQUE4 P1-14): one H1; the spotlight has no head of its own (the grid after it carries the eyebrow), no CTA band.
      { ...doctorsSpotlight, section: headless(doctorsSpotlight.section) }, { ...doctors, section: needs(retitle(doctors.section, "وباقي {accent:الفريق}.", "And the rest of {accent:the team}."), "doctors2") }, bookingDoctorSec("default")] },
    { slug: "about", title: ["من نحن", "About us"], sections: [
      own(pageHead(["من نحن", "About us"], ["عيادة قريبة، | {accent:بميعاد}.", "A clinic nearby, | {accent:by appointment}."],
        ["{clinic} في {branch}: عيادة بمواعيد مسبقة، وشرح هادي لكل خطوة.", "{clinic} in {branch}: a clinic by appointment, with a calm explanation of every step."], "aOnJSN230sA", {
          title: { pediatrics: ["دكتور الأطفال، | {accent:قريب منكم}.", "The children's doctor, | {accent:close to you}."], general: ["دكتور العيلة، | {accent:قريب منكم}.", "The family doctor, | {accent:close to you}."], dental: ["دكتور أسنان العيلة، | {accent:قريب منكم}.", "The family dentist, | {accent:close to you}."] },
          intro: { general: ["{clinic} في {branch}: عيادة عائلية بمواعيد مسبقة، وشرح هادي لكل خطوة.", "{clinic} in {branch}: a family clinic by appointment, with a calm explanation of every step."] },
        })),
      story, doctorsSpotlight, statsTrust, testimonials, cta] },
    { slug: "contact", title: ["الفروع والتواصل", "Branches & contact"], sections: [
      pageHead(["تواصلوا معانا", "Contact us"], ["ابعتوا، اتصلوا، | {accent:أو تعالوا}.", "Message, call, | {accent:or drop by}."],
        ["اختاروا الأسهل ليكم: مكالمة، حجز، أو زيارة للفرع.", "Pick what suits you: a call, a booking or a visit to the branch."], null),
      contact, bookingSec(undefined, "default"), faqRuled] },
  ],
  footer: ["عيادة بمواعيد مسبقة.", "A clinic by appointment."],
});
