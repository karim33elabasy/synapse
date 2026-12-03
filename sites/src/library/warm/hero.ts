// Warm · hero_family (fix round): text at the start, a tall photo of care with people in a soft rounded frame at the end
// (the clinic's first doctor's uploaded portrait leads; the rings plate without any photo), one small card on the photo's corner. The accent
// word always sits on the LAST line of the H1, so the hand-drawn underline never crosses another line (critique P1-9).
// Copy and photo follow the clinic's vertical (neutral family copy by default). Phone: text and CTAs first, then the
// photo (critique P2-10).
import type { Design } from "../types.ts";
import { atDoctor, cls, col, ctas, d, el, eyebrow, proof, row, sec, T } from "../dsl.ts";
import { vh, vp, vphoto } from "../clinical/_vert.ts";
import { pic } from "./_pics.ts";

export const heroCopy = {
  h1: vh("h1", ["دكتور العيلة، | {accent:قريب} منكم.", "The family doctor, | {accent:close} to you."], {
    pediatrics: ["كشف أطفال هادي، | من غير {accent:خوف}.", "A calm children's visit, | without {accent:fear}."],
    dental: ["أسنان العيلة كلها | في {accent:عيادة} واحدة.", "The whole family's teeth, | in {accent:one} clinic."],
    physio: ["رجّع حركتك | {accent:خطوة} بخطوة.", "Get moving again, | {accent:step} by step."],
    derma: ["بشرة مرتاحة، | {accent:بهدوء}.", "Comfortable skin, | {accent:calmly}."],
  }),
  lead: vp(["كشف بميعاد، وشرح هادي لكل خطوة، للكبير والصغير.", "Visits by appointment and a calm explanation of every step, for grown-ups and children alike."], {
    pediatrics: ["بنكشف على الطفل وهو مرتاح، ونشرحلكم النمو والتطعيمات والأكل بالراحة.", "We examine your child at ease and explain growth, vaccines and food calmly."],
    dental: ["من أول سنة لبنية لحد تركيبات الكبار، وكل خطوة بتتشرح قبل ما تبدأ.", "From the first milk tooth to grown-ups' crowns, with every step explained before it starts."],
    physio: ["تقييم أول مع أخصائي، وبرنامج بعدد الجلسات بيتعدل مع تحسّنك.", "A first assessment with a specialist, then a programme that changes as you improve."],
    derma: ["كشف جلدية هادي، وخطة علاج بتتشرحلك خطوة بخطوة.", "A calm skin check-up, and a treatment plan explained step by step."],
  }, d({ fs: "lg", maxw: 560 })),
};

export const heroPhoto = () => vphoto(atDoctor(pic("Ey-IxmbZ5TQ", { ar: "4:5", mask: "round", phoneAr: "4:3", plate: "rings" })), {
  pediatrics: "iKCuym5Kt5o", dental: "Y_D9bmeX1V0", physio: "pSPsXo2rplI", derma: "Xxs9WvkUPLo",
});

export const hero: Design = {
  key: "warm_hero_family",
  theme: "warm",
  category: "hero",
  pattern: "hero_editorial",
  name: T("هيرو عائلي بصورة رعاية", "Family hero with a photo of care"),
  tags: ["هيرو", "عائلي", "أطفال", "صورة", "hero", "family", "kids", "photo"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "airy" }, undefined, { pt: 5, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow("{clinic} · {branch}", "{clinic} · {branch}"),
        heroCopy.h1,
        heroCopy.lead,
        ctas("احجز زيارة", "Book a visit"),
        proof(["doctors", "services", "branches"]),
      ], d({ valign: "center", gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        heroPhoto(),
        el("callout", { label: T("زيارتك الأولى", "Your first visit"), value: T("بميعاد تختاروه", "At a time you choose"), by_fact: { "promise:unhurried": { value: T("كشف هادي من غير استعجال", "A calm, unhurried check-up") } }, dot: true }, cls(["overlap-corner"])),
      ]),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 8 })),
  ]),
};
