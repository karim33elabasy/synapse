// Bold · the page-own sections of the ad landing pages (recipes A, B, C of art-direction § 5): an offer hero with the
// short form beside it, a search-intent hero, a doctor-led offer hero, the process steps, a cost FAQ and the repeat
// form. Built from the dsl primitives and the Bold kit; every price, date and package is an EXAMPLE (core hides it on
// publish until the clinic confirms it); no price in an H1, no instalment line without the clinic's instalments data.
import type { Item } from "../dsl.ts";
import { T, bindItem, btn, col, d, el, eyebrow, h, lead, needs, p, proof, row, sec, stepsOf } from "../dsl.ts";
import type { Bind } from "../dsl.ts";
import { EXAMPLE_NOTE, fine, label, photo } from "./_kit.ts";
import { sellH1, sellOffer, sellPhoto } from "../sell.ts";

type S = [string, string];
export interface OfferCopy {
  /** `h1`: the H1 without data (no number, no unbacked claim); `h1p`: the H1 once the page sells a service — built
   * from its name (`{service}`), never a price; `h1more`: other fact-bound H1s (`{"sold+promise:female_staff": …}`). */
  eyebrow: S; h1: S; h1p?: S; h1more?: Record<string, S>; title: S; price: number; old?: number; inst?: S; until?: string; photo?: string | null; formTitle?: S; sticker?: S;
}
void EXAMPLE_NOTE;

/** The short lead form (name, phone, treatment): where every «احجز» of the page leads. */
export const shortForm = (title: S = ["سيب رقمك ونكلمك", "Leave your number, we call you"]) =>
  el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("الاسم والرقم بس، ونكلمك نأكد الميعاد.", "Just a name and number; we call to confirm.") });

/** Recipe A hero (fix round 2: sells from data): eyebrow → H1 → the treatment photo → «يبدأ من» the clinic's price
 * with WhatsApp / call at the start; the short form at the end (under the fold on a phone). */
export function offerHero(o: OfferCopy): Item {
  return sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 3, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow(o.eyebrow[0], o.eyebrow[1]),
        sellH1(o.h1, o.h1p, o.h1more),
        ...(o.photo ? [sellPhoto(photo(o.photo, { ar: "16:9" }))] : []),
        sellOffer({ title: o.title, price: o.price, old: o.old, until: o.until }),
      ], d({ gap: 5 }, undefined, { gap: 3 }, { anim: "fade-up" })),
      col([shortForm(o.formTitle)], d({ valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** Recipe B hero (search intent «… سعر»): the statement, «يبدأ من» the clinic's price (never a template number on the
 * published page), WhatsApp / call; the form beside. */
export function priceHero(o: { eyebrow: S; h1: S; h1p?: S; h1more?: Record<string, S>; lead: S; after?: Item[]; price: number; title: S; photo?: string | null }): Item {
  return sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 3, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow(o.eyebrow[0], o.eyebrow[1]),
        sellH1(o.h1, o.h1p, o.h1more),
        lead(o.lead[0], o.lead[1]),
        ...(o.after ?? []),
        ...(o.photo ? [sellPhoto(photo(o.photo, { ar: "16:9" }))] : []),
        sellOffer({ title: o.title, price: o.price }),
        needs(p("ممكن تقسّط العلاجات الطويلة، اسألنا عن التفاصيل.", "Longer treatments can be paid in instalments; ask us for details.", d({ fw: 600 })), "instalments"),
      ], d({ gap: 5 }, undefined, { gap: 3 }, { anim: "fade-up" })),
      col([shortForm(["اعرف السعر لحالتك", "Get the price for your case"]), proof(["doctors", "branches"])], d({ gap: 6, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** Recipe C hero on the dark band: the doctor-led promise, the consultation price from the clinic's data, the photo. */
export function doctorHero(o: OfferCopy & { lead: S }): Item {
  return sec({ anchor: "top", surface: "dark" }, d({ pad: "normal" }, undefined, { pt: 3, pb: 8 }), [
    row("7-5", [
      col([
        label(o.eyebrow[0], o.eyebrow[1]),
        sellH1(o.h1, o.h1p, o.h1more),
        ...(o.photo ? [sellPhoto(photo(o.photo, { ar: "16:9" }))] : []),
        lead(o.lead[0], o.lead[1]),
        sellOffer({ title: o.title, price: o.price, old: o.old, until: o.until }),
      ], d({ gap: 5 }, undefined, { gap: 3 }, { anim: "fade-up" })),
      col([shortForm(o.formTitle)], d({ gap: 6, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 6 })),
  ]);
}

/** The process steps (recipe B / C): numbered hairline rows with what happens and how long. */
export function steps(title: S, items: (S | [string, string, Bind])[]): Item {
  return sec({ anchor: "steps" }, d({ pad: "normal" }), [
    row("5-7", [
      col([eyebrow("الخطوات", "The steps"), h("h2", title[0], title[1])], d({ gap: 4 }, undefined, undefined, { cls: ["sticky-intro"] })),
      col([stepsOf(items)]),
    ], d({ gap: 11 }, undefined, { gap: 5 })),
  ]);
}

/** The faq widget title is plain text (no {accent:} markup). */
const plain = (x: string) => x.replace(/\{accent:([^}]*)\}/g, "$1");

/** A FAQ focused on one treatment (split, WhatsApp at the start). */
export function faq(title: S, items: ([S, S] | [S, S, Bind])[]): Item {
  return sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", {
    variant: "split", title: T(plain(title[0]), plain(title[1])), aside: T("لو سؤالك مش هنا، ابعته واتساب وهنرد في مواعيد العمل.", "Not here? Send it on WhatsApp; we reply during opening hours."),
    items: items.map(([q, a, b]) => bindItem({ question: T(q[0], q[1]), answer: T(a[0], a[1]) }, b)),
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
      lead("هنكلمك في مواعيد العمل نأكد الميعاد والسعر.", "We call you during opening hours to confirm the time and price."),
      el("buttons", { items: [btn("كلّمنا واتساب", "WhatsApp us", "@whatsapp", "whatsapp_fill"), btn("الرئيسية", "Home", "/", "outline")], fallback: true }),
    ], d({ gap: 6 })),
    col([
      stepsOf([
        ["هنتصل بيك أو نبعتلك واتساب", "We call or message you on WhatsApp"],
        ["نأكد الميعاد والفرع", "We confirm the time and the branch"],
        ["تيجي الكشف وتعرف السعر قبل أي خطوة", "You come for the check-up and know the price before any step"],
      ]),
    ], d({ valign: "end" })),
  ], d({ gap: 11, valign: "end" }, undefined, { gap: 7 })),
  row("1", [col([el("branches", { map: false })])]),
]);
