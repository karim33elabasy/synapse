// Noir · offer band (art-direction § 4.6): a wide offer card on the dark band — monochrome photo (or the grain plate),
// the title, the example price in Instrument Serif against the usual one, the instalments line and
// «احجز العرض» on WhatsApp — under a stacked head. Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, ifSells, payments, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { byV, stockProps, vh } from "../clinical/_vert.ts";

const stock = (pic("Ecky4VA_iss") as { props: Record<string, unknown> }).props.stock;

export const offerBand: Design = {
  key: "noir_offer_band",
  theme: "noir",
  category: "offer",
  pattern: "band",
  name: T("عرض بشريط غامق وصورة", "Offer on the dark band"),
  tags: ["عرض", "سعر", "خصم", "باقة", "offer", "price", "package"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal" }), [
    row("1", [col([
      eyebrow("باقة", "Package"),
      // Fix round 4 (CRITIQUE4 P0-2): whitening named only for a clinic that sells it.
      ifSells(vh("h2", ["استشارة وخطة | **قبل أي {accent:خطوة}.**", "A consultation and a plan | **before any {accent:step}.**"], {
        dental: ["ابتسامة أنضف | **بعد {accent:كشف}.**", "A cleaner smile, | **after a {accent:check-up}.**"],
        derma: ["نضارة البشرة | **بخطة {accent:على مقاسك}.**", "Radiant skin, | **a plan {accent:made for you}.**"],
      }), "whitening", ["تبييض الأسنان | **بعد {accent:كشف}.**", "Teeth whitening, | **after a {accent:check-up}.**"]),
    ], d({ gap: 4, maxw: 820 }))]),
    row("1", [col([byV(el("offer", {
      variant: "band",
      title: T("استشارة وخطة علاج مكتوبة", "Consultation and a written plan"),
      body: T("استشارة كاملة مع الطبيب، وخطة مكتوبة بعدد الجلسات والتكلفة.", "A full consultation with the doctor and a written plan with sessions and cost."),
      price: 900, old_price: 1200,
      note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up."),
      ...stockProps("4pWMzaiw4ek"), plate: "grain",
    }), {
      dental: { title: T("تنظيف وتبييض بالليزر", "Scaling and laser whitening"), body: T("كشف قبل الجلسة يتأكد إن سنانك ولثتك مناسبين، وبعدها تنظيف وتلميع وجلسة تبييض حوالي ساعة.", "An exam first to make sure your teeth and gums suit it, then scaling, polishing and a whitening session of about an hour."), price: 2800, old_price: 3500, stock, alt: T("أدوات أسنان في إضاءة خافتة", "Dental handpieces in low light") },
      derma: { title: T("تنظيف عميق وجلسة نضارة", "Deep cleansing and a radiance session"), body: T("كشف بشرة قبل الجلسة، تنظيف عميق، وجلسة نضارة مناسبة لنوع بشرتك.", "A skin check first, a deep cleanse and a radiance session suited to your skin."), price: 1800, old_price: 2400, ...stockProps("CoISJ7mQmp0") },
    }), payments([])], d({ gap: 5 }))]),
  ]),
};
