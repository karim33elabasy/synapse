// Warm · package card (fix round): a package the clinic offers, by vertical (a first-year follow-up for babies, a
// family dental check, a block of physio sessions, a skin plan; a family check-up by default). Every number is the
// template's EXAMPLE: the card shows in the editor with a «مثال» badge and is not published until the owner types or
// confirms the clinic's own (core honesty layer); instalments only when the clinic offers them.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";
import { byV, ex } from "../clinical/_vert.ts";
import { altOf, stockOf } from "./_pics.ts";

const pack = (title: [string, string], body: [string, string], price: number, old: number) =>
  ({ title: T(title[0], title[1]), body: T(body[0], body[1]), price, old_price: old });

export const offer: Design = {
  key: "warm_offer_followup",
  theme: "warm",
  category: "offer",
  pattern: "card",
  name: T("باقة متابعة للعيلة", "A family follow-up package"),
  tags: ["عرض", "باقة", "متابعة", "عائلي", "offer", "package", "follow-up", "family"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("الباقات", "Packages") }, d({ pad: "normal" }), [
    stackHead(["باقة", "Package"], ["متابعة منتظمة | {accent:بسعر} واحد.", "Regular check-ups | at {accent:one} price."],
      ["الزيارات في مواعيدها، والدكتور متاح لأسئلتكم بين الزيارات.", "Visits on schedule, and the doctor there for your questions in between."]),
    row("1", [col([ex(byV(el("offer", {
      ...pack(["كشف شامل للعيلة", "A family check-up"], ["كشف لكل فرد، قياس الضغط والسكر والوزن، ومراجعة الأدوية مع الدكتور.", "A visit for each member, blood pressure, sugar and weight, and a medicines review with the doctor."], 1200, 1500),
      note: T("السعر يبدأ من، والنهائي بعد الكشف", "Starting price; the final price after the check-up"),
      stock: stockOf("V2UzEUfMo2M"), alt: altOf("V2UzEUfMo2M"), plate: "rings",
    }), {
      pediatrics: pack(["6 كشوفات متابعة للرضيع", "6 baby follow-up visits"], ["قياس الوزن والطول ومحيط الراس، متابعة التطعيمات، ونصايح الرضاعة والأكل في كل زيارة.", "Weight, length and head circumference, the vaccine schedule and feeding advice at every visit."], 2400, 3000),
      dental: pack(["كشف وتنضيف لفردين", "A check-up and clean for two"], ["كشف وأشعة صغيرة وتنضيف وتلميع، وخطة مكتوبة لكل واحد.", "A check-up, a small X-ray, a clean and polish, and a written plan for each."], 900, 1200),
      physio: pack(["باقة 10 جلسات", "A 10-session package"], ["تقييم، 10 جلسات علاج يدوي وتمارين، وبرنامج للبيت.", "An assessment, 10 sessions of manual therapy and exercise, and a home programme."], 3000, 3500),
      derma: pack(["خطة بشرة 3 جلسات", "A 3-session skin plan"], ["كشف، 3 جلسات تنضيف عميق، وروتين مكتوب للبيت.", "A consultation, 3 deep-cleansing sessions and a written home routine."], 1800, 2250),
    }))])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
