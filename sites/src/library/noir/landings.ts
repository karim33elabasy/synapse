// Noir · two ad landing pages (art-direction § 5). Both: no main nav (chrome minimal), one goal, the phone action bar,
// WhatsApp-first, the offer and its instalments above the fold, a short form, trust, and an honest urgency line.
//   A «ابتسامة هوليوود → واتساب»  veneers: offer hero → before / after slider → the doctor → proof → patients' words →
//                                  FAQ → branches → closing statement.
//   B «باقة ليزر → نموذج»         laser hair removal: package hero with the call-back form → the cinematic band → the
//                                  treatments ledger → proof → FAQ → branches → closing statement.
import { col, d, el, h, p, row, sec, T } from "../dsl.ts";
import { landing, waFirst } from "./kit.ts";
import { heroOffer } from "./hero_offer.ts";
import { heroPackage } from "./hero_package.ts";
import { trustSlider } from "./trust_slider.ts";
import { doctors } from "./doctors.ts";
import { trustProof } from "./trust_proof.ts";
import { trustVoices } from "./trust_voices.ts";
import { faqSplit } from "./faq_split.ts";
import { contactNight } from "./contact_night.ts";
import { contentLight } from "./content_light.ts";
import { servicesLedger } from "./services_ledger.ts";

/** The closing statement of a landing: the urgency in one line (no invented date), WhatsApp first, a caps note. */
const lastCall = (ar: string, en: string, small: [string, string], form = false) => sec({ anchor: "last", surface: "sunken" }, d({ pad: "airy", align: "center" }), [row("1", [col([
  h("h2", ar, en),
  form
    ? el("form", { variant: "whatsapp_handoff", button: T("كمّل على واتساب", "Continue on WhatsApp") })
    : waFirst("ابعت صورة ابتسامتك", "Send a photo of your smile", ["احجز استشارة", "Book a consultation"]),
  p(small[0], small[1], d({ fs: "sm", color: "muted" })),
], d({ gap: 6, align: "center", maxw: 880 }))])]);

export const LANDINGS = [
  landing({
    key: "p_noir_hollywood", slug: "hollywood",
    name: ["هبوط — ابتسامة هوليوود (نوار)", "Landing — Hollywood smile (Noir)"],
    description: ["إعلان فيسبوك/إنستجرام: السعر والتقسيط فوق، ابعت صورة ابتسامتك على واتساب، قبل وبعد، الدكتور، الأسئلة والفروع.",
      "Meta ad: price and instalments above the fold, send a smile photo on WhatsApp, before / after, the doctor, FAQ and branches."],
    title: ["ابتسامة هوليوود", "Hollywood smile"], seo: ["فينير إيماكس بالتقسيط — ابعت صورة ابتسامتك على واتساب.", "E.max veneers in instalments — send a photo of your smile on WhatsApp."],
    sections: [heroOffer, trustSlider, doctors, trustProof, trustVoices, faqSplit, contactNight,
      lastCall("مواعيد الاستشارة الشهر ده | **{accent:محدودة}.**", "Consultation slots this month | **are {accent:limited}.**",
        ["بنحجز عدد محدود من حالات التصميم كل أسبوع، وبنأكد ميعادك برسالة.", "We take a limited number of design cases each week and confirm your visit by message."])],
  }),
  landing({
    key: "p_noir_laser", slug: "laser",
    name: ["هبوط — باقة ليزر (نوار)", "Landing — laser package (Noir)"],
    description: ["إعلان جوجل/ميتا: الباقة والسعر والتقسيط ونموذج قصير فوق، الأسعار، الثقة، الأسئلة والفروع.",
      "Google/Meta ad: the package, price, instalments and a short form above the fold, prices, trust, FAQ and branches."],
    title: ["باقة الليزر", "Laser package"], seo: ["6 جلسات إزالة شعر بالليزر بسعر مكتوب وتقسيط — اعرف سعر منطقتك.", "Six laser hair removal sessions, a written price and instalments — get your price."],
    sections: [heroPackage, contentLight, servicesLedger, trustProof, faqSplit, contactNight,
      lastCall("سعر الباقة ده | **لحد آخر {accent:الشهر}.**", "This package price | **runs to the end of the {accent:month}.**",
        ["ابعت المنطقة اللي عايزها على واتساب، ونرد بالسعر والمواعيد المتاحة.", "Send the area you want on WhatsApp; we reply with the price and open times."], true)],
  }),
];
