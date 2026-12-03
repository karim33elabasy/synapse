// Noir · doctor spotlight (art-direction § 4.4): a large 4:5 portrait (the clinic's photo, else the mono plate) beside
// the doctor's own words, name and credentials as a ruled two-column list. The quote is the doctor's to write.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";

export const doctors: Design = {
  key: "noir_doctors_spotlight",
  theme: "noir",
  category: "doctors",
  pattern: "spotlight",
  name: T("الطبيب في الضوء", "Doctor spotlight"),
  tags: ["طبيب", "مؤسس", "doctor", "founder", "spotlight"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الطبيب", "The doctor") }, d({ pad: "normal" }), [
    row("1", [col([eyebrow("الطبيب", "The doctor"), h("h2", "اللي {accent:هيصمّم} ابتسامتك.", "Who {accent:designs} your smile.")], d({ gap: 4 }))]),
    row("1", [col([el("doctors", { variant: "spotlight", button: true })])]),
  ]),
};
