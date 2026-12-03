// Clinical · proof and trust (art-direction § 4.9 + § 4.11): the clinic's real numbers on hairlines (doctors,
// specialties, services, branches — from its data, never invented), then a split: what every visit is held to (ruled
// two-column list) and the payers the clinic works with (hairline cells, names the clinic edits).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, needs, orIf, promised, promiseHead, row, sec, statBand, T } from "../dsl.ts";

export const statsTrust: Design = {
  key: "clinical_stats_trust",
  theme: "clinical",
  category: "stats",
  pattern: "band",
  name: T("أرقام العيادة والاعتمادات والتأمين", "Numbers, standards and insurance"),
  tags: ["أرقام", "ثقة", "تأمين", "اعتماد", "stats", "trust", "insurance", "standards"],
  vertical: null,
  section: sec({ anchor: "trust", menu: T("ليه إحنا", "Why us") }, d({ pad: "normal" }), [
    row("1", [col([statBand(["doctors", "specialties", "services", "branches"])])]),
    row("4-8", [
      col([
        orIf(eyebrow("ليه تطمن", "Why you can rest easy"), "promises:3", ["معايير كل زيارة", "Every visit"]),
        promiseHead("h2", ["العيادة | {accent:بالأرقام}.", "The clinic | {accent:in numbers}."], ["حاجات مش | {accent:بنتنازل} عنها.", "Things we | {accent:never} skip."]),
      ], d({ gap: 4 })),
      col([
        promised(["sterile", "records", "receipt", "written_plan"], { cls: ["hairline-list", "cols-2"] }),
        needs(el("insurance", { variant: "grid", source: "insurers", label: T("التأمين اللي بنتعامل معاه", "Insurance we accept"), items: [] }), "insurers"),
      ], d({ gap: 7 })),
    ], d({ gap: 11, mt: 9 }, undefined, { gap: 6, mt: 7 })),
  ]),
};
