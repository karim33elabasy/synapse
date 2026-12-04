// Whole-site templates of the design language (spec 026): one home page per theme built from the theme's reference
// designs plus the shared closing sections below (booking, FAQ, branches, one centred CTA band), the site header and
// footer, and the privacy page. Ids are fixed per page (deterministic seed for `site_templates`).

import type { Node, PageDraftV2 } from "../catalog.ts";
import type { ThemeKey } from "../themes/index.ts";
import type { Item } from "./dsl.ts";
import type { Design, ThemeTemplate } from "./types.ts";
import { col, ctas, d, designPrefix, el, eyebrow, footer, h, header, p, row, sec, T, withIds } from "./dsl.ts";
import v1general from "../templates/v1/general.json" with { type: "json" };

const privacyBody = (v1general as unknown as { pages: { slug: string; draft: { sections: { type: string; content: { body: Record<string, string> } }[] } }[] })
  .pages.find((x) => x.slug === "privacy")!.draft.sections.find((s) => s.type === "text")!.content.body;
const richEsc = (s: string) => s.replace(/([\\*_[\]()])/g, "\\$1");

function privacyPage(prefix: string) {
  const s = sec({ anchor: "privacy" }, d({ pad: "normal" }), [row("1", [col([
    h("h1", "سياسة الخصوصية", "Privacy policy", d({ fs: "3xl" })),
    el("text", { text: { ar: richEsc(privacyBody.ar), en: richEsc(privacyBody.en) } }),
  ], d({ maxw: 760, gap: 5 }))])]);
  const draft: PageDraftV2 = { schema: 2, sections: [withIds(s, prefix)], page: { seo_title: T("سياسة الخصوصية", "Privacy policy") } };
  return { slug: "privacy", kind: "page" as const, title: T("سياسة الخصوصية", "Privacy policy"), draft };
}

// ------------------------------------------------------------------------------------------------ shared closing sections
/** Booking beside a short promise (where every «احجز» button of the page leads). */
export const bookingSec = (num?: number, surface = "sunken"): Item =>
  sec({ anchor: "book", menu: T("احجز", "Book"), surface }, d({ pad: "normal" }), [
    row("5-7", [
      col([
        eyebrow("الحجز", "Booking", num),
        h("h2", "احجز ميعادك، {accent:وإحنا نأكد معاك}.", "Book your visit, {accent:we confirm it}."),
        p("اختار الخدمة واليوم المناسب. هنكلمك أو نبعتلك على واتساب نأكد الميعاد.", "Pick the service and a day that suits you. We call or message you on WhatsApp to confirm."),
      ], d({ gap: 5 })),
      col([el("booking", {})]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]);

/** Fix round 6 (CRITIQUE6 P1-3): the booking block that closes a doctors page, with its own heading (it no longer
 * starts with a bare stepper). */
export const bookingDoctorSec = (surface = "default"): Item =>
  sec({ anchor: "book", menu: T("احجز", "Book"), surface }, d({ pad: "normal" }), [
    row("5-7", [
      col([
        h("h2", "احجز مع {accent:دكتورك}.", "Book with {accent:your doctor}."),
        p("اختار الدكتور واليوم المناسب، وهنأكد معاك الميعاد بمكالمة أو على واتساب.", "Pick the doctor and a day that suits you; we confirm by a call or on WhatsApp."),
      ], d({ gap: 5 })),
      col([el("booking", {})]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]);

export const faqSec = (): Item =>
  sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", {
    variant: "split",
    title: T("أسئلة بتتسأل كتير", "Common questions"),
    items: [
      { question: T("أحجز إزاي؟", "How do I book?"), answer: T("احجز من الموقع أو ابعتلنا على واتساب، وهنأكد معاك الميعاد بمكالمة أو رسالة.", "Book on the site or message us on WhatsApp; we confirm by a call or a message.") },
      { question: T("الكشف بكام؟", "How much is a visit?"), answer: T("أسعار البداية موجودة في قائمة الخدمات، والسعر النهائي بيتحدد بعد الكشف وبتعرفه قبل أي خطوة.", "Starting prices are in the services list; the final price is set after the check-up, before any step.") },
      { question: T("فيه تقسيط؟", "Can I pay in instalments?"), answer: T("اسألنا على واتساب عن طرق الدفع والتقسيط المتاحة للخدمة اللي محتاجها.", "Ask us on WhatsApp about the payment and instalment options for your treatment.") },
      { question: T("أقدر أغيّر أو ألغي الميعاد؟", "Can I change or cancel?"), answer: T("أكيد، كلّمنا أو ابعتلنا على واتساب قبل الميعاد.", "Of course: call or message us before the visit.") },
    ],
  })])])]);

export const branchesSec = (num?: number): Item =>
  sec({ anchor: "branches", menu: T("الفروع", "Branches") }, d({ pad: "normal", rule: "top" }), [
    row("7-5", [col([eyebrow("الفروع والمواعيد", "Branches and hours", num), h("h2", "قريبين منك، {accent:وبمواعيد واضحة}.", "Close to you, {accent:with clear hours}.")], d({ gap: 4 })), col([])], d({ valign: "end" })),
    row("1", [col([el("branches", { map: true })])]),
  ]);

/** The one centred section of the page (rule 3): a statement and the CTA pair. */
export const ctaBand = (surface: string, ar: string, en: string): Item =>
  sec({ anchor: "cta", surface }, d({ pad: "airy", align: "center" }), [row("1", [col([
    h("h2", ar, en, d({ maxw: 820 })),
    ctas(),
  ], d({ gap: 6, align: "center", maxw: 880 }))])]);

// ------------------------------------------------------------------------------------------------ the template
export function themeTemplate(o: {
  theme: ThemeKey; key: string; name: [string, string]; description: [string, string]; position: number;
  sections: (Design | Item)[]; header?: Record<string, unknown>; footer: [string, string]; footerOpts?: Record<string, unknown>;
}): ThemeTemplate {
  const counter = { i: 0 };
  const draft: PageDraftV2 = {
    schema: 2,
    header: withIds(header(o.header ?? {}), "h", { i: 0 }),
    // A library design keeps its library ids (the seed references the library row); the page's own sections get `s…`.
    sections: o.sections.map((x) => "key" in x ? withIds((x as Design).section, designPrefix((x as Design).theme, (x as Design).key)) : withIds(x as Item, "s", counter)) as Node[],
    footer: withIds(footer(o.footer[0], o.footer[1], o.footerOpts ?? {}), "f", { i: 0 }),
  };
  return {
    key: o.key, name: T(o.name[0], o.name[1]), description: T(o.description[0], o.description[1]), kind: "clinic", vertical: null,
    position: o.position, theme: { pack: o.theme },
    pages: [{ slug: "", kind: "home", title: T("الرئيسية", "Home"), draft }, privacyPage("p")],
  };
}
