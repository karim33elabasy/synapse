// Warm · home page template: family hero → soft bento services → doctors → booking → FAQ → branches → centred CTA.
import { themeTemplate, bookingSec, branchesSec, ctaBand, faqSec } from "../template.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";

export const home = themeTemplate({
  theme: "warm", key: "warm_home", position: 3,
  name: ["دافي — عائلي", "Warm — family"],
  description: ["كريمي وناعم: عناوين مدوّرة، صورة بإطار ناعم، خدمات بكروت دافية، فريق بصور مربعة.", "Soft cream: rounded headings, a softly framed photo, warm service tiles, square team portraits."],
  sections: [hero, services, doctors, bookingSec(undefined, "default"), faqSec(), branchesSec(), ctaBand("dark", "مستنيينكم {accent:على راحتكم}.", "We look forward to seeing you, {accent:at your pace}.")],
  footer: ["عيادة عائلية بمواعيد مسبقة.", "A family clinic, by appointment."],
});
