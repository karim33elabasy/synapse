// Bold · trust band (credentials, payment, branches): a tight black band right after a landing hero — a heavy line at
// the start, the clinic's checkable promises as a ruled two-column list, the payment methods as text and the branch
// count from its own data. Lines, not boxes; no logos it has not uploaded.
import type { Design } from "../types.ts";
import { col, d, el, proof, promised, promiseHead, row, sec, T } from "../dsl.ts";
import { label } from "./_kit.ts";

export const trustBand: Design = {
  key: "bold_trust_band",
  theme: "bold",
  category: "trust",
  pattern: "band",
  name: T("شريط الثقة: ضمانات ودفع وفروع", "Trust band: promises, payment, branches"),
  tags: ["ثقة", "دفع", "فروع", "تعقيم", "trust", "payment", "branches", "credentials"],
  vertical: null,
  section: sec({ anchor: "why", surface: "dark" }, d({ pad: "tight" }, undefined, { pt: 8, pb: 8 }), [
    row("4-8", [
      col([
        label("ليه {clinic}", "Why {clinic}"),
        promiseHead("h2", ["العيادة {accent:قبل} ما تيجي.", "The clinic {accent:before} you come."], ["من غير {accent:مفاجآت}.", "No {accent:surprises}."]),
        proof(["doctors", "branches"]),
      ], d({ gap: 5 })),
      col([
        promised(["written_plan", "sterile", "same_doctor", "price_before"], { icon: "check", cls: ["hairline-list", "cols-2"] }),
        el("insurance", { variant: "payments", items: [] }),
      ], d({ gap: 5, valign: "center" })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
