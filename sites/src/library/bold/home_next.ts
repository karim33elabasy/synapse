// Bold · home template (art-direction § 5 recipe A as a whole site): offer hero → trust band on black → services
// bento with prices → before / after cases → doctors with booking → reviews with numbers → booking → objections FAQ →
// WhatsApp and branches → the one centred CTA band. Alternating white / black / sunken, never two compositions alike.
import { bookingSec, ctaBand, themeTemplate } from "../template.ts";
import { hero } from "./hero.ts";
import { trustBand } from "./trust_band.ts";
import { servicesBento } from "./services_bento.ts";
import { baPairs } from "./ba_pairs.ts";
import { doctorsRows } from "./doctors_rows.ts";
import { trustReviews } from "./trust_reviews.ts";
import { faqObjections } from "./faq_objections.ts";
import { contactWhatsapp } from "./contact_whatsapp.ts";

export const homeNext = themeTemplate({
  theme: "bold", key: "bold_home", position: 4,
  name: ["جريء — عروض وإعلانات", "Bold — offers and ads"],
  description: ["تباين عالي: السعر هو العنوان، قبل وبعد بدري، واتساب أولًا، أسعار وتقسيط واضحين.", "High contrast: the price is the headline, before / after early, WhatsApp first, clear prices and instalments."],
  header: { whatsapp: true },
  sections: [hero, trustBand, servicesBento, baPairs, doctorsRows, trustReviews, bookingSec(), faqObjections, contactWhatsapp,
    ctaBand("dark", "سعر واضح، وخطة مكتوبة. {accent:احجز النهارده}.", "A clear price, a written plan. {accent:Book today}.")],
  footer: ["العروض لفترة محدودة وبتخضع لتقييم الطبيب بعد الكشف. النتايج بتختلف من شخص للتاني.", "Offers are for a limited time and subject to the doctor's assessment. Results differ from person to person."],
  footerOpts: { variant: "dark" },
});
