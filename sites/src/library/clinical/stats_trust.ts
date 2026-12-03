// Clinical · proof and trust (art-direction § 4.9 + § 4.11): the clinic's real numbers on hairlines (doctors,
// specialties, services, branches — from its data, never invented), then a split: what every visit is held to (ruled
// two-column list) and the payers the clinic works with (hairline cells, names the clinic edits).
import type { Design } from "../types.ts";
import { cls, col, d, el, eyebrow, h, p, row, sec, statBand, T } from "../dsl.ts";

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
    row("7-5", [
      col([
        eyebrow("معايير كل زيارة", "Every visit"),
        h("h2", "حاجات {accent:مش} بنتنازل عنها.", "Things we {accent:never} skip."),
        el("list", { icon: "seal-check", items: [
          { text: T("تعقيم كل أداة بجهاز أوتوكلاف", "Every instrument autoclave-sterilised") },
          { text: T("ملف طبي إلكتروني لكل مريض", "An electronic file for every patient") },
          { text: T("فاتورة وإيصال لكل زيارة", "An invoice and receipt for every visit") },
          { text: T("الخطة والتكلفة مكتوبين قبل البدء", "Plan and cost in writing before starting") },
        ] }, cls(["hairline-list", "cols-2"])),
      ], d({ gap: 5 })),
      col([
        h("h3", "التأمين والدفع", "Insurance and payment"),
        p("بنتعامل مع الجهات دي. اسألنا على واتساب لو جهتك مش موجودة.", "We work with these. Ask us on WhatsApp if yours is not listed."),
        el("insurance", { variant: "grid", items: [
          { name: T("تأمين الشركات", "Corporate insurance") }, { name: T("النقابات المهنية", "Professional syndicates") },
          { name: T("كروت الخصم الطبي", "Medical discount cards") }, { name: T("تقسيط بالبطاقات البنكية", "Bank-card instalments") },
        ] }),
      ], d({ gap: 4 })),
    ], d({ gap: 11, mt: 9 }, undefined, { gap: 8, mt: 7 })),
  ]),
};
