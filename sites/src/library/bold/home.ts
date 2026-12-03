// Bold · home / landing template (recipe A «عرض → واتساب», art-direction § 5): offer hero → price list → doctors →
// booking → FAQ → branches → centred CTA band on black.
import { themeTemplate, bookingSec, branchesSec, ctaBand, faqSec } from "../template.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";

export const home = themeTemplate({
  theme: "bold", key: "bold_home", position: 4,
  name: ["جريء — عروض وإعلانات", "Bold — offers and ads"],
  description: ["تباين عالي: السعر هو العنوان، ستيكر، واتساب أولًا، قائمة أسعار بخطوط سميكة.", "High contrast: the price is the headline, a sticker, WhatsApp first, a heavy ruled price list."],
  header: { whatsapp: true },
  sections: [hero, services, doctors, bookingSec(), faqSec(), branchesSec(), ctaBand("dark", "العرض لفترة محدودة. {accent:احجز مكانك}.", "A limited-time offer. {accent:Claim your place}.")],
  footer: ["العروض لفترة محدودة وبتخضع لتقييم الطبيب.", "Offers are for a limited time and subject to the doctor's assessment."],
});
