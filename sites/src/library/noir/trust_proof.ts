// Noir · proof (art-direction § 4.9 band + § 4.11): a split head, the clinic's numbers in Instrument Serif on hairlines
// (doctors, treatments, specialities, branches — its own data), then a 7/5 row: a wide monochrome interior photo and the
// way the clinic works as a ruled list, with the insurers the clinic enters as a quiet marquee under it.
import type { Design } from "../types.ts";
import { col, d, el, promised, row, sec, splitHead, statBand, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { vphoto } from "../clinical/_vert.ts";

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
      // Fix round 4 (CRITIQUE4 P0-3): no line that frames the (starter) photo as the clinic or its team.
      ["كل رقم هنا من بيانات العيادة نفسها.", "Every number here comes from the clinic's own data."]),
    row("1", [col([statBand(["doctors", "services", "specialties", "branches"])])]),
    row("7-5", [
      // Fix round 2 (P1-14): the empty-armchair shot only where no vertical photo fits; dental and skin get treatment photos.
      col([vphoto(pic("4pWMzaiw4ek", { ar: "16:10", mask: "round", treat: "mono", plate: "grain", phoneAr: "4:3", cls: ["grain"] }), { dental: "0H-wN7m9y0k", derma: "CoISJ7mQmp0" })]),
      col([
        promised(["sterile", "smile_design", "written_plan", "agreed_price", "followup_whatsapp"], { cls: ["hairline-list"] }),
        el("insurance", { variant: "marquee", source: "insurers", items: [] }),
      ], d({ gap: 6, valign: "center" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]),
};
