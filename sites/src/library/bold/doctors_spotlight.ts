// Bold · doctor spotlight (art-direction § 4.4): one doctor, large — portrait (or the mono plate with the initial),
// the doctor's own sentence, credentials as a ruled two-column list the doctor fills in, «احجز» filled. A split header
// above it. For single-doctor clinics and the doctor-led landing (recipe C) after the hero.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const doctorsSpotlight: Design = {
  key: "bold_doctors_spotlight",
  theme: "bold",
  category: "doctors",
  pattern: "spotlight",
  name: T("الطبيب في الصورة الكبيرة", "Doctor spotlight"),
  tags: ["طبيب", "دكتور", "مؤهلات", "doctor", "spotlight", "credentials"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الطبيب", "Doctor"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["الطبيب", "The doctor"], ["اعرف {accent:مين} هيعالجك.", "Know {accent:who} treats you."], ["المؤهلات والخبرة مكتوبة، ومن حقك تسأل عن أي حاجة.", "Credentials and experience in writing; ask about anything."]),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      button: true,
    })])]),
  ]),
};
