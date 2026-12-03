// Noir · two ad landing pages (art-direction § 5). Both: no main nav (chrome minimal), one goal, the phone action bar,
// WhatsApp-first, the offer and its instalments above the fold, a short form, trust, and an honest urgency line.
//   A «ابتسامة هوليوود → واتساب»  veneers: offer hero → before / after slider → the doctor → proof → patients' words →
//                                  FAQ → branches → closing statement.
//   B «باقة ليزر → نموذج»         laser hair removal: package hero with the call-back form → the cinematic band → the
//                                  treatments ledger → proof → FAQ → branches → closing statement.
import type { Item } from "../dsl.ts";
import { col, d, el, h, p, row, sec, T } from "../dsl.ts";
import { landing, waFirst } from "./kit.ts";
import { sells } from "../sell.ts";
import { needs } from "../dsl.ts";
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
import { noirBooking } from "./pages.ts";

/** The closing statement of a landing: the urgency in one line (no invented date), WhatsApp first, a caps note. */
const lastCall = (ar: string, en: string, small: [string, string], form = false) => sec({ anchor: "last", surface: "sunken" }, d({ pad: "airy", align: "center" }), [row("1", [col([
  h("h2", ar, en),
  form
    ? el("form", { variant: "whatsapp_handoff", button: T("كمّل على واتساب", "Continue on WhatsApp") })
    : waFirst("ابعت صورة ابتسامتك", "Send a photo of your smile", ["احجز استشارة", "Book a consultation"]),
  p(small[0], small[1], d({ fs: "sm", color: "muted" })),
], d({ gap: 6, align: "center", maxw: 880 }))])]);

/** A design without its insurers marquee (cosmetic pages, P2-25). */
const noInsurers = (x: typeof trustProof): Item => {
  const strip = (n: Item): Item => ({ ...n, ...(n.children ? { children: (n.children as Item[]).filter((c) => c.type !== "insurance").map(strip) as never } : {}) });
  return strip(x.section);
};
void needs;

export const LANDINGS = [
  landing({
    key: "p_noir_hollywood", slug: "hollywood",
    name: ["هبوط — ابتسامة هوليوود (نوار)", "Landing — Hollywood smile (Noir)"],
    description: ["إعلان فيسبوك/إنستجرام: الباقة (لما تأكد سعرها) فوق، ابعت صورة ابتسامتك على واتساب، قبل وبعد، الدكتور، الأسئلة والفروع.",
      "Meta ad: price and instalments above the fold, send a smile photo on WhatsApp, before / after, the doctor, FAQ and branches."],
    title: ["ابتسامة هوليوود", "Hollywood smile"], seo: ["ابتسامة هوليوود — ابعت صورة ابتسامتك على واتساب واحجز استشارة.", "Hollywood smile — send a photo of your smile on WhatsApp and book a consultation."],
    // P2-25: no insurers block on a cosmetic page (trust proof without its marquee).
    sections: [heroOffer, trustSlider, doctors, noirBooking, noInsurers(trustProof), trustVoices, faqSplit, contactNight,
      lastCall("شوف ابتسامتك | **قبل ما {accent:تبدأ}.**", "See your smile | **before you {accent:start}.**",
        ["بنأكد ميعادك بمكالمة قبل ما تيجي.", "We confirm your visit by phone before you come."])],
    page: sells("هوليو|فينير|لومينير|hollywood|veneer|lumineer", "dental"),
  }),
  landing({
    key: "p_noir_laser", slug: "laser",
    name: ["هبوط — باقة ليزر (نوار)", "Landing — laser package (Noir)"],
    description: ["إعلان جوجل/ميتا: الباقة ونموذج قصير فوق، الأسعار، الثقة، الأسئلة والفروع.",
      "Google/Meta ad: the package, price, instalments and a short form above the fold, prices, trust, FAQ and branches."],
    title: ["باقة الليزر", "Laser package"], seo: ["جلسات إزالة شعر بالليزر — اعرف سعر منطقتك.", "Laser hair removal sessions — get the price for your area."],
    sections: [heroPackage, contentLight, servicesLedger, noInsurers(trustProof), faqSplit, contactNight,
      lastCall("اعرف سعر | **منطقتك {accent:النهارده}.**", "Get the price | **for your area {accent:today}.**",
        ["ابعت المنطقة اللي عايزها، ونرد بالسعر والمواعيد المتاحة.", "Send the area you want; we reply with the price and open times."], true)],
    page: sells("ليزر|laser", "derma"),
  }),
];
