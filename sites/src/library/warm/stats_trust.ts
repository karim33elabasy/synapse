// Warm · numbers and promises (fix round): a 4/8 split — a title at the start, the clinic's real numbers on hairlines at
// the end (from its data, never invented; core shows each value once per page); then what every family can count on
// (a ruled two-column list of practices, not claims) and the clinic's insurers from its trust data (nothing without).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, orIf, promised, row, sec, statBand, T } from "../dsl.ts";
import { vh } from "../clinical/_vert.ts";

export const statsTrust: Design = {
  key: "warm_stats_promises",
  theme: "warm",
  category: "stats",
  pattern: "proof",
  name: T("أرقام العيادة ووعودها", "Numbers and promises"),
  tags: ["أرقام", "ثقة", "تأمين", "stats", "trust", "insurance"],
  vertical: null,
  section: sec({ anchor: "trust", menu: T("ليه إحنا", "Why us") }, d({ pad: "normal", rule: "top" }), [
    row("4-8", [
      col([orIf(eyebrow("العيادة", "The clinic"), "promises:3", ["وعدنا ليكم", "Our promise"]), orIf(vh("h2", ["العيادة | {accent:بالأرقام}.", "The clinic | {accent:in numbers}."]), "promises:3", ["اللي تقدروا | {accent:تعتمدوا} عليه.", "What you can | {accent:count} on."]),
        statBand(["doctors", "services", "branches"])], d({ gap: 5 })),
      col([
      promised(["unhurried", "sterile", "waiting_area", "explained"], { icon: "hand-heart", cls: ["hairline-list"] }),
      ], d({ gap: 6 })),
    ], d({ gap: 10, valign: "start" }, undefined, { gap: 6 })),
    row("1", [col([el("insurance", { variant: "inline", source: "insurers", label: T("بنتعامل مع", "We work with"), items: [] })])], d({ mt: 7 }, undefined, { mt: 5 })),
  ]),
};
