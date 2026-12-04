// Clinical · doctor spotlight (art-direction § 4.4): the clinic's lead doctor large — portrait (or mono plate) at the
// start, their words in the display face, name and title, how they work as a ruled two-column list, book button.
import type { Design } from "../types.ts";
import type { Item } from "../dsl.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

/** The eyebrow / heading of `x` read `solo` only on a clinic with one doctor (`!doctors:2`). */
function soloClaim(x: Item, solo: { eyebrow: unknown; heading: unknown }): Item {
  const walk = (n: Item): Item => {
    const k = n.type === "eyebrow" ? "eyebrow" : n.type === "heading" ? "heading" : null;
    if (k) return { ...n, props: { ...(n.props ?? {}), by_fact: { "!doctors:2": { text: solo[k] } } } };
    return n.children ? { ...n, children: (n.children as Item[]).map(walk) as never } : n;
  };
  return walk(x);
}

export const doctorsSpotlight: Design = {
  key: "clinical_doctors_spotlight",
  theme: "clinical",
  category: "doctors",
  pattern: "spotlight",
  name: T("الطبيب المسؤول في الصدارة", "Lead doctor spotlight"),
  tags: ["طبيب", "استشاري", "مؤهلات", "doctor", "consultant", "spotlight", "credentials"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الدكتور", "The doctor") }, d({ pad: "normal" }), [
    // Fix round 5 (CRITIQUE5 P1-5): «الطبيب المسؤول» / «who follows your case» is said only of a one-doctor clinic; with
    // more doctors the spotlight is one of the team, said neutrally.
    soloClaim(splitHead(["من أطباء العيادة", "From our doctors"], ["اتعرّف على {accent:دكتور} من الفريق.", "Meet {accent:a doctor} on the team."],
      ["اعرف دكتورك قبل ما تحجز: تخصصه ومؤهلاته ومواعيده.", "Know your doctor before you book: specialty, qualifications and hours."]),
      { eyebrow: T("الطبيب المسؤول", "Lead doctor"), heading: T("مين {accent:هيتابع} حالتك.", "Who {accent:follows} your case.") }),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      button: true,
    })])], d({ mt: 9 }, undefined, { mt: 6 })),
  ]),
};
