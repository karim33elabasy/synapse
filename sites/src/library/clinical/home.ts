// Clinical · home page template: booking-first hero → bento services → doctor rows → photo band → numbers → FAQ →
// branches → centred CTA band on the dark band → footer. Works with no clinic photo at all (art plates).
import { themeTemplate, branchesSec, ctaBand, faqSec } from "../template.ts";
import { col, d, photo, row, sec, statBand } from "../dsl.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";

const band = sec({ anchor: "place", width: "wide" }, d({ pad: "tight" }), [row("1", [col([photo("VBzRklOb7JA", { ar: "21:9", mask: "round", phoneAr: "4:3" })])])]);
const numbers = sec({ anchor: "numbers" }, d({ pad: "tight" }), [row("1", [col([statBand()])])]);

export const home = themeTemplate({
  theme: "clinical", key: "clinical_home", position: 2,
  name: ["عيادة — نظيف وواضح", "Clinical — clean and clear"],
  description: ["منظّم: الحجز في أول الصفحة، خدمات بنتو بأسعارها، كروت أطباء بالحجز، أرقام العيادة، الفروع.", "Systematic: booking first, bento services with prices, doctor cards with booking, numbers, branches."],
  header: { util: true, whatsapp: true },
  sections: [hero, services, doctors, band, numbers, faqSec(), branchesSec(), ctaBand("dark", "محتاج تسأل قبل ما تحجز؟ {accent:كلّمنا}.", "A question before you book? {accent:Talk to us}.")],
  footer: ["مركز متعدد التخصصات بمواعيد مسبقة وأسعار معلنة.", "A multi-specialty centre with appointments and published prices."],
});
