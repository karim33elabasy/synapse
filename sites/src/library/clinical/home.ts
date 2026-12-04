// Clinical · the whole-site template «عيادة — نظيف وواضح»: home (booking-first hero → bento services → doctor rows →
// numbers and standards → offer → reviews → FAQ → branches → the one centred CTA band), plus the inner
// pages About, Services, Doctors, Contact and the privacy page. Works with no clinic photo at all (art plates).
import { bookingDoctorSec, bookingSec } from "../template.ts";
import { check, cls, col, d, el, eyebrow, eyebrowOnly, h, headless, p, photo, row, sec, T } from "../dsl.ts";
import { ex } from "./_vert.ts";
import { pageHead, siteTemplate } from "./_site.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { offer } from "./offer.ts";
import { testimonials } from "./testimonials.ts";
import { statsTrust } from "./stats_trust.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

// Fix round 4 (CRITIQUE4 P1-13): no captionless stock care band between the doctors and the numbers.

const story = sec({ anchor: "story" }, d({ pad: "normal", rule: "top" }), [
  row("5-7", [
    col([eyebrow("ليه بدأنا", "Why we started"), h("h2", "عيادة {accent:بتحترم} وقتك.", "A clinic that {accent:respects} your time.")], d({ gap: 4 })),
    col([
      // Fix round 2 (P0-3): the founding story is the template's example; the owner writes their own.
      ex(p("بدأنا {clinic} علشان الزيارة الطبية تبقى واضحة من أولها: تعرف هتكشف عند مين، وهتدفع كام، وهتستنى قد إيه. كل حاجة بتتقال قبل ما تحصل.",
        "We started {clinic} so a medical visit is clear from the start: who you will see, what you will pay and how long you will wait. Everything is said before it happens.")),
      p("تعرف هتكشف عند مين وإمتى قبل ما تيجي، وكل خطوة بتتشرحلك قبل ما تحصل.",
        "You know who you will see and when before you come, and every step is explained before it happens."),
      el("list", { icon: "check-circle", items: [
        { text: T("ميعاد بيتأكد معاك", "A confirmed appointment"), requires: "promise:confirm_call" },
        { text: T("سعر معلن قبل الكشف", "A price shown before the visit"), requires: "prices" },
        { text: T("خطة مكتوبة قبل العلاج", "A written plan before treatment"), requires: "promise:written_plan" },
        { text: T("متابعة بعد الزيارة", "Follow-up after the visit"), requires: "promise:follow_up" },
      ], promises: true, limit: 4 }, cls(["cols-2"])),
    ], d({ gap: 5 })),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);

// Fix round 6 (CRITIQUE6 P1-4): one wide, caption-free photo of a place (a waiting room, no people; photofit swaps it
// for the clinic's vertical) after the services, so the home reads as a clinic, not only a booking tool.
const placeBand = sec({ anchor: "place" }, d({ pad: "tight" }), [row("1", [col([photo("VBzRklOb7JA", { ar: "21:9", phoneAr: "4:3" })])])]);

export const home = siteTemplate({
  key: "clinical_home", position: 2,
  name: ["عيادة — نظيف وواضح", "Clinical — clean and clear"],
  description: ["موقع كامل منظّم: الحجز في أول الصفحة، خدمات بأسعارها، أطباء بأقرب ميعاد، صورة رعاية، معايير الزيارة، باقة، فروع — وصفحات من نحن والخدمات والأطباء والتواصل.",
    "A complete, systematic site: booking first, services with prices, doctors with the next slot, a photo of care, visit standards, a package, branches — plus About, Services, Doctors and Contact pages."],
  home: [hero, services, placeBand, doctors, statsTrust, offer, testimonials, faq, contact,
    cta],
  pages: [
    { slug: "services", title: ["الخدمات والأسعار", "Services & prices"], sections: [
      pageHead(["الخدمات", "Services"], ["كل خدمة {accent:بسعرها}، قبل ما تحجز.", "Every service {accent:with its price}, before you book."],
        ["أسعار البداية اللي العيادة نشرتها. السعر النهائي بيتحدد بعد الكشف.", "The starting prices the clinic publishes. The final price is set after the check-up."], null),
      { ...servicesList, section: headless(servicesList.section) }, offer, faq, cta] },
    { slug: "doctors", title: ["الأطباء", "Doctors"], sections: [
      pageHead(["الأطباء", "Doctors"], ["دكاترة {accent:تعرفهم} قبل ما تحجز.", "Doctors {accent:you know} before you book."],
        ["اختار الدكتور حسب التخصص والفرع، واحجز معاه مباشرة. كل طبيب بمؤهلاته ومواعيده.", "Choose by specialty and branch and book directly. Every doctor with their degrees and hours."]),
      // Fix round 4 (CRITIQUE4 P1-14): one H1 (the hero); the spotlight keeps only its eyebrow, no CTA band. Fix round 6
      // (CRITIQUE6 P1-3): the booking block that closes the page is headed «احجز مع دكتورك».
      { ...doctorsSpotlight, section: eyebrowOnly(doctorsSpotlight.section) }, doctors, bookingDoctorSec("default")] },
    { slug: "about", title: ["من نحن", "About us"], sections: [
      pageHead(["من نحن", "About us"], ["زيارة طبية {accent:واضحة} من أولها.", "A medical visit that is {accent:clear} from the start."],
        ["إحنا {clinic}: عيادات بمواعيد مسبقة وأسعار معلنة، في {branch}.", "We are {clinic}: clinics by appointment with published prices, in {branch}."], "b3pjauNTbMw", { own: true }),
      story, statsTrust, doctorsSpotlight, testimonials, cta] },
    { slug: "contact", title: ["الفروع والتواصل", "Branches & contact"], sections: [
      pageHead(["تواصل معانا", "Contact us"], ["احجز، اسأل، {accent:أو تعالى}.", "Book, ask, {accent:or drop by}."],
        ["ابعت على واتساب أو احجز أونلاين؛ الاستقبال بيرد في مواعيد العمل.", "Message on WhatsApp or book online; reception replies during opening hours."], null),
      contact, bookingSec(undefined, "sunken"), faq] },
  ],
  footer: ["مواعيد بالحجز المسبق، وفروع قريبة منك.", "By appointment, with branches near you."],
});
