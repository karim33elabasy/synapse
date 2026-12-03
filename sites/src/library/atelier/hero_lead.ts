// Atelier · hero with the short request form (landing recipe B, «طلب سعر»): start-aligned promise, three hairline
// facts and the clinic's proof row; at the end the three-field request card (name, phone, treatment) with WhatsApp as
// the alternative under it. Phone: the H1 and the form both inside the first two screens.
import type { Design } from "../types.ts";
import { T, col, d, el, eyebrow, h, lead, needs, p, proof, row, sec } from "../dsl.ts";

export const heroLead: Design = {
  key: "atelier_hero_lead",
  theme: "atelier",
  category: "hero",
  pattern: "hero_booking",
  name: T("هيرو بطلب سعر سريع", "Hero with a quick price request"),
  tags: ["هيرو", "فورم", "طلب سعر", "إعلان", "جلدية", "hero", "form", "lead", "price request", "landing", "derma"],
  vertical: "derma",
  section: sec({ anchor: "ask" }, d({ pad: "airy" }, undefined, { pt: 6, pb: 9 }), [
    row("7-5", [
      col([
        eyebrow("جلدية وتجميل · {branch}", "Dermatology · {branch}"),
        h("h1", "بشرة أهدى، | بسعر {accent:واضح} من الأول.", "Calmer skin, | a {accent:clear} price up front."),
        lead("سيب رقمك ونوع الجلسة، وهنكلمك نقولك السعر والمدة وعدد الجلسات المتوقع قبل ما تيجي.",
          "Leave your number and the treatment; we call you with the price, the length and the likely number of sessions before you come."),
        needs(p("الباقات ممكن تتقسّط، اسألنا عن التفاصيل.", "Packages can be paid in instalments; ask us for details.", d({ fs: "sm", color: "muted" })), "instalments"),
        el("list", { icon: "check", items: [
          { text: T("كشف بالجهاز قبل أي جلسة، علشان نختار اللي يناسب بشرتك", "A device skin check before any session, to choose what suits your skin") },
          { text: T("السعر بيتقال قبل ما تبدأ، ومفيش إضافات من غير ما تعرف", "The price is said before you start, with no surprise extras") },
        ] }, { cls: ["hairline-list"], desktop: { maxw: 560 } }),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([el("form", {
        variant: "short_lead",
        title: T("اعرف سعر جلستك", "Get your price"),
        intro: T("3 خانات بس، وهنكلمك في نفس اليوم في مواعيد العيادة.", "Three fields; we call you the same day during clinic hours."),
        button: T("ابعت الطلب", "Send"),
      })], d({ valign: "center" })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
