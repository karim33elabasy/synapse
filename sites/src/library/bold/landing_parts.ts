// Bold · the page-own sections of the ad landing pages (recipes A, B, C of art-direction § 5): an offer hero with the
// short form beside it, a search-intent hero, a doctor-led offer hero, the process steps, a cost FAQ and the repeat
// form. Built from the dsl primitives and the Bold kit; every price, date and package is an EXAMPLE the clinic replaces
// (the note says so on the page until it does).
import type { Item } from "../dsl.ts";
import { btn, col, d, el, eyebrow, h, lead, p, proof, row, sec, T } from "../dsl.ts";
import { EXAMPLE_NOTE, fine, label, offerPhoto, photo } from "./_kit.ts";

type S = [string, string];
export interface OfferCopy {
  eyebrow: S; h1: S; title: S; price: number; old?: number; inst: S; until: string; photo?: string | null; formTitle?: S; sticker?: S;
}

const offerProps = (o: OfferCopy, extra: Record<string, unknown> = {}) => ({
  title: T(o.title[0], o.title[1]), price: o.price, ...(o.old ? { old_price: o.old } : {}), installments: T(o.inst[0], o.inst[1]),
  until: o.until, note: EXAMPLE_NOTE, ...(o.sticker ? { sticker: T(o.sticker[0], o.sticker[1]) } : {}), ...extra,
});

/** The short lead form (name, phone, treatment): where every «احجز» of the page leads. */
export const shortForm = (title: S = ["سيب رقمك ونكلمك", "Leave your number, we call you"]) =>
  el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("أو كلّمنا واتساب من الزرار اللي تحت.", "Or message us on WhatsApp below.") });

/** Recipe A hero: eyebrow → H1 → the offer card (photo inside when there is one) at the start; the short form at the end. */
export function offerHero(o: OfferCopy): Item {
  return sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 4, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow(o.eyebrow[0], o.eyebrow[1]),
        h("h1", o.h1[0], o.h1[1]),
        el("offer", offerProps(o, o.photo ? offerPhoto(o.photo) : {})),
      ], d({ gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([shortForm(o.formTitle)], d({ valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** Recipe B hero (search intent «… سعر»): a statement with the «from» price line and the payment words, the form beside. */
export function priceHero(o: { eyebrow: S; h1: S; lead: S; from: S; pay: S }): Item {
  return sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 4, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow(o.eyebrow[0], o.eyebrow[1]),
        h("h1", o.h1[0], o.h1[1]),
        lead(o.lead[0], o.lead[1]),
        h("h3", o.from[0], o.from[1], d({ fs: "2xl" })),
        p(o.pay[0], o.pay[1], d({ fw: 600 })),
        el("buttons", { items: [btn("اسأل على واتساب", "Ask on WhatsApp", "@whatsapp", "primary"), btn("اتصل بينا", "Call us", "@call", "outline")], fallback: true }),
        p("* السعر مثال — اكتب سعر عيادتك قبل النشر.", "* Example price — type your clinic's price before publishing.", d({ fs: "sm", color: "muted" })),
      ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([shortForm(["اعرف السعر لحالتك", "Get the price for your case"]), proof(["doctors", "branches"])], d({ gap: 6, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** Recipe C hero on the dark band: the doctor-led promise, the consultation price as the offer, the photo at the end. */
export function doctorHero(o: OfferCopy & { lead: S }): Item {
  return sec({ anchor: "top", surface: "dark" }, d({ pad: "normal" }, undefined, { pt: 4, pb: 8 }), [
    row("7-5", [
      col([
        label(o.eyebrow[0], o.eyebrow[1]),
        h("h1", o.h1[0], o.h1[1]),
        lead(o.lead[0], o.lead[1]),
        el("offer", offerProps(o)),
      ], d({ gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([photo(o.photo ?? null, { ar: "4:5", phoneAr: "16:9", tabletAr: "16:9" }), shortForm(o.formTitle)], d({ gap: 6, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** The process steps (recipe B / C): numbered hairline rows with what happens and how long. */
export function steps(title: S, items: S[]): Item {
  return sec({ anchor: "steps" }, d({ pad: "normal" }), [
    row("5-7", [
      col([eyebrow("الخطوات", "The steps"), h("h2", title[0], title[1])], d({ gap: 4 }, undefined, undefined, { cls: ["sticky-intro"] })),
      col([el("list", { ordered: true, items: items.map(([a, e]) => ({ text: T(a, e) })) }, { cls: ["hairline-list"], desktop: { fs: "lg" } })]),
    ], d({ gap: 11 }, undefined, { gap: 5 })),
  ]);
}

/** The faq widget title is plain text (no {accent:} markup). */
const plain = (x: string) => x.replace(/\{accent:([^}]*)\}/g, "$1");

/** A FAQ focused on one treatment (split, WhatsApp at the start). */
export function faq(title: S, items: [S, S][]): Item {
  return sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", {
    variant: "split", title: T(plain(title[0]), plain(title[1])), aside: T("لو سؤالك مش هنا، ابعته واتساب وهنرد في مواعيد العمل.", "Not here? Send it on WhatsApp; we reply during opening hours."),
    items: items.map(([q, a]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) })),
  })])])]);
}

/** The repeat form at the end of a search landing (recipe B step 8). */
export function repeatForm(title: S): Item {
  return sec({ anchor: "book", surface: "sunken" }, d({ pad: "normal" }), [
    row("5-7", [
      col([eyebrow("احجز", "Book"), h("h2", title[0], title[1]), fine("هنكلمك نأكد الميعاد والسعر. بياناتك للحجز بس.", "We call to confirm the time and price. Your details are used for booking only.")], d({ gap: 5 })),
      col([shortForm(["سيب رقمك", "Leave your number"])]),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]);
}

/** The thank-you page: what happens next, WhatsApp, the way back. */
export const thanks = (): Item => sec({ anchor: "thanks" }, d({ pad: "airy" }), [
  row("7-5", [
    col([
      eyebrow("تم", "Done"),
      h("h1", "وصلنا طلبك. {accent:شكرًا}.", "We have your request. {accent:Thank you}."),
      lead("هنكلمك في مواعيد العمل نأكد الميعاد والسعر. لو مستعجل، ابعتلنا واتساب.", "We call you during opening hours to confirm the time and price. In a hurry? Message us on WhatsApp."),
      el("buttons", { items: [btn("كلّمنا واتساب", "WhatsApp us", "@whatsapp", "primary"), btn("الرئيسية", "Home", "/", "outline")], fallback: true }),
    ], d({ gap: 6 })),
    col([
      el("list", { ordered: true, items: [
        { text: T("هنتصل بيك أو نبعتلك واتساب", "We call or message you on WhatsApp") },
        { text: T("نأكد الميعاد والفرع", "We confirm the time and the branch") },
        { text: T("تيجي الكشف وتعرف السعر قبل أي خطوة", "You come for the check-up and know the price before any step") },
      ] }, { cls: ["hairline-list"] }),
    ], d({ valign: "end" })),
  ], d({ gap: 11, valign: "end" }, undefined, { gap: 7 })),
  row("1", [col([el("branches", { map: false })])]),
]);
