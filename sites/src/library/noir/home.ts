// Noir · home page template: cinematic hero under an overlay header → numbered treatments → a monochrome picture band
// → doctor spotlight → booking → FAQ → branches → centred CTA → footer. One dark page, champagne used sparingly.
import { themeTemplate, bookingSec, branchesSec, ctaBand, faqSec } from "../template.ts";
import { col, d, photo, row, sec } from "../dsl.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";

const band = sec({ anchor: "studio", width: "wide" }, d({ pad: "tight" }), [row("1", [col([photo("MCSmR0mw1CU", { ar: "21:9", treat: "mono", mask: "round", phoneAr: "4:5", cls: ["grain"] })])])]);

export const home = themeTemplate({
  theme: "noir", key: "noir_home", position: 5,
  name: ["نوار — فخم", "Noir — luxury"],
  description: ["أسود وشامبين: هيرو سينمائي، عنوان رفيع وتقيل، علاجات مرقّمة، الطبيب في الضوء.", "Black and champagne: a cinematic hero, a thin / bold headline, numbered treatments, the doctor in the spotlight."],
  header: { variant: "overlay" },
  sections: [hero, services, band, doctors, bookingSec(undefined, "default"), faqSec(), branchesSec(), ctaBand("sunken", "ابتسامتك الجاية | **تبدأ {accent:بصورة}.**", "Your next smile | **starts with a {accent:photo}.**")],
  footer: ["عيادة تجميل بمواعيد مسبقة.", "Aesthetic care, by appointment."],
});
