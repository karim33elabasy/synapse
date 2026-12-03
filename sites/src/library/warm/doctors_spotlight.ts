// Warm · doctor spotlight: the lead doctor large on the sunken cream — portrait (mono plate without it), a few warm
// words in the rounded display face, how they work as a ruled list, the book button.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";

export const doctorsSpotlight: Design = {
  key: "warm_doctors_spotlight",
  theme: "warm",
  category: "doctors",
  pattern: "spotlight",
  name: T("الدكتور في الصدارة بكلمة منه", "Doctor spotlight with their words"),
  tags: ["طبيب", "دكتور", "أطفال", "عائلي", "doctor", "spotlight", "family"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الدكتور", "The doctor"), surface: "sunken" }, d({ pad: "normal" }), [
    stackHead(["هتقابل مين", "Who you will meet"], ["دكتور بيسمع | قبل ما {accent:يكتب}.", "A doctor who listens | before {accent:writing}."]),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      button: true,
    })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
