// Noir · proof (art-direction § 4.9 band + § 4.11): a split head, the clinic's numbers in Instrument Serif on hairlines
// (doctors, treatments, specialities, branches — its own data), then a 7/5 row: a wide monochrome interior photo and the
// way the clinic works as a ruled list, with the insurers the clinic enters as a quiet marquee under it.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, statBand, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { vphoto, vt } from "../clinical/_vert.ts";

export const trustProof: Design = {
  key: "noir_trust_proof",
  theme: "noir",
  category: "stats",
  pattern: "band",
  name: T("أرقام العيادة وطريقة الشغل", "Numbers and how we work"),
  tags: ["أرقام", "ثقة", "تعقيم", "تأمين", "stats", "trust", "numbers", "insurance"],
  vertical: null,
  section: sec({ anchor: "trust", menu: T("ليه إحنا", "Why us") }, d({ pad: "normal" }), [
    splitHead(["ليه إحنا", "Why us"], ["الفخامة | **في {accent:الدقة}.**", "Luxury | **is {accent:precision}.**"],
      ["العيادة زي ما هي، وطريقة شغلنا مع كل مريض.", "The clinic as it is, and how we work with every patient."]),
    row("1", [col([statBand(["doctors", "services", "specialties", "branches"])])]),
    row("7-5", [
      // Fix round 2 (P1-14): the empty-armchair shot only where no vertical photo fits; dental and skin get treatment photos.
      col([vphoto(pic("4pWMzaiw4ek", { ar: "16:10", mask: "round", treat: "mono", plate: "grain", phoneAr: "4:3", cls: ["grain"] }), { dental: "0H-wN7m9y0k", derma: "CoISJ7mQmp0" })]),
      col([
        el("list", { icon: "seal-check", items: [
          { text: T("أدوات معقّمة لكل مريض، ومستهلكات بتتفتح قدامك", "Sterilised instruments for every patient; disposables opened in front of you") },
          { text: vt("خطة مكتوبة توافق عليها قبل أي خطوة", "A written plan you approve before any step", { dental: ["تصميم رقمي للابتسامة توافق عليه قبل أي تحضير", "A digital smile design you approve before any preparation"] }) },
          { text: T("خطة وتكلفة مكتوبين، والسعر اللي اتفقنا عليه ثابت", "A written plan and cost; the agreed price holds") },
          { text: T("متابعة بعد العلاج على واتساب", "Follow-up after treatment on WhatsApp") },
        ] }, { cls: ["hairline-list"] }),
        el("insurance", { variant: "marquee", source: "insurers", items: [] }),
      ], d({ gap: 6, valign: "center" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]),
};
