// Atelier · home page template: editorial hero → ruled services → doctors → booking → FAQ → branches → one centred
// statement band → footer. Rhythm: airy, normal, normal, sunken, ruled, ruled, airy (art-direction § 2.3).
import { themeTemplate, bookingSec, branchesSec, ctaBand, faqSec } from "../template.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";

export const home = themeTemplate({
  theme: "atelier", key: "atelier_home", position: 1,
  name: ["أتيليه — راقي وهادي", "Atelier — calm and refined"],
  description: ["تحريري: عنوان نسخ كبير، صورة بقوس، خدمات في قائمة بخطوط رفيعة، أطباء بصور طولية.", "Editorial: a large Naskh headline, an arched photo, services as a ruled list, tall doctor portraits."],
  sections: [hero, services, doctors, bookingSec(3), faqSec(), branchesSec(4), ctaBand("sunken", "ابتسامتك الجاية {accent:تبدأ برسالة}.", "Your next smile {accent:starts with a message}.")],
  footer: ["عيادة بمواعيد مسبقة، وخطة مكتوبة قبل أي خطوة.", "Visits by appointment, with a written plan before any step."],
});
