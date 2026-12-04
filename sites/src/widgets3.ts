// Clinic widgets of the design language (spec 026 art-direction § 4): header with a phone sheet, services (ruled list,
// bento with one feature tile, numbered photo cards, chips, tabs), doctors (portrait grid, rows with the next step,
// spotlight, carousel), booking and request forms, offers, testimonials, before / after, stats, FAQ, insurance,
// branches, contact, WhatsApp, footer. Pure functions of the clinic data snapshot + the node's props + the theme; every
// text escaped; every widget renders well with thin data (no photos, two services, no phone) and returns null when it
// has nothing honest to show. Markup classes are the contract of css3.ts.

import type { Section } from "./types.ts";
import type { Node } from "./catalog.ts";
import type { R } from "./render2.ts";
import { buttonHtml, countdownHtml, cut, firstShow, imgTag, linkOf, mapFacade, notShown, P, richOut, stockImg } from "./render2.ts";
import { FACT_LABEL, kinServices, pageDoctors, REQ_LABEL, serviceVertical } from "./honesty.ts";
import { monogram } from "./monogram.ts";
import { bookHref, chosen, dataHtml, dataTxt, digits, html as textHtml, txt } from "./sections/common.ts";
import { escAttr, escHtml, phoneShow, safeImage, telUrl, waUrl } from "./escape.ts";
import { icon } from "./icons.ts";
import { plateHtml } from "./plates.ts";
import { formatPrice } from "./sections/services.ts";
import { formatDate } from "./sections/offer.ts";
import { hoursRows, hoursSummary, mapUrl } from "./sections/hours.ts";
import { initial } from "./sections/doctors.ts";
import { requestForm } from "./sections/form.ts";
import { booking as bookingV1 } from "./sections/booking.ts";
import { isImagePath as isPath } from "./schema.ts";
import { sampleOf } from "./samples.ts";
import { isStock } from "./stock.ts";
import { RENDERERS } from "./sections/index.ts";
import { branchPhoto, credsOf, doctorPhoto, experienceOf, focalCls, languagesOf, payersOf, proofItem, proofItems, ratingOf } from "./proof.ts";

/** A picture of the site; spec 025 cartoon samples count as no picture. */
const isImagePath = (v: unknown): v is string => isPath(v) && !sampleOf(v);

type W = (r: R, n: Node, eager: boolean) => string | null;

const S: Record<string, Record<string, string>> = {
  ar: {
    from: "يبدأ من", ask: "اسأل عن السعر", all: "كل الخدمات", book: "احجز", bookWith: "احجز مع", next: "أقرب ميعاد",
    nextVal: "احجز في دقيقة", faq: "أسئلة بتتسأل كتير", faqAsk: "لسه عندك سؤال؟", faqWa: "كلّمنا واتساب", insurers: "بنتعامل مع",
    hours: "المواعيد", branches: "الفروع", services: "الخدمات", follow: "تابعنا", rights: "كل الحقوق محفوظة",
    waAlt: "أو ابعتلنا على واتساب واحنا نحجزلك", waPick: "اختار الخدمة وكمّل معانا على واتساب", hello: "أهلاً، عايز أحجز",
    fromSite: "من موقع العيادة", monthly: "شهريًا", reviews: "تقييم", offerBook: "احجز العرض", photo: "صورة", close: "إغلاق",
    prev: "السابق", nextBtn: "التالي", drag: "اسحب للمقارنة", years: "سنة",
  },
  en: {
    from: "From", ask: "Ask for the price", all: "All services", book: "Book", bookWith: "Book with", next: "Next free slot",
    nextVal: "Book in a minute", faq: "Common questions", faqAsk: "Still have a question?", faqWa: "Message us on WhatsApp", insurers: "We work with",
    hours: "Hours", branches: "Branches", services: "Services", follow: "Follow us", rights: "All rights reserved",
    waAlt: "or message us on WhatsApp and we book for you", waPick: "Pick a service and continue on WhatsApp", hello: "Hello, I would like to book",
    fromSite: "from the clinic's website", monthly: "a month", reviews: "reviews", offerBook: "Book the offer", photo: "Photo", close: "Close",
    prev: "Previous", nextBtn: "Next", drag: "Drag to compare", years: "years",
  },
};
const s = (r: R) => S[r.c.lang] ?? S.en;
const arr = (v: unknown) => (Array.isArray(v) ? (v as Record<string, unknown>[]) : []);
const int = (v: unknown, d: number) => (typeof v === "number" && Number.isInteger(v) ? v : d);
const v1 = (n: Node, type: string): Section & { v2: true } => ({ id: n.id, type, version: 1, content: (n.props ?? {}) as Record<string, unknown>, v2: true });
const seed = (r: R, n: Node, i: number | string = "") => `${r.c.site.subdomain}/${n.id}/${i}`;
const pad2 = (i: number) => String(i + 1).padStart(2, "0");

/** A claim bound to clinic data (honesty.ts): shown when the data has it; badged in the editor / preview; else hidden. */
function claim(r: R, key: string): "show" | "badge" | "hide" {
  const h = r.sh.honesty;
  if (h.facts.has(key) || h.examples === "plain") return "show";
  return h.examples === "hide" ? "hide" : "badge";
}
/** The badge attributes of a claim the data does not back yet (editor / preview). */
const reqAttrs = (r: R, key: string) => {
  const l = r.c.lang === "ar" ? "ar" : "en";
  return ` data-req="${escAttr(`${REQ_LABEL[l]}: ${FACT_LABEL[key]?.[l] ?? key}`)}"`;
};
/** Badge of a template example item (editor / preview); `""` on a published page (examples are gone there). */
const exItem = (r: R, it: Record<string, unknown> | undefined) =>
  it && it.example === true && r.sh.honesty.examples === "badge" ? ` data-ex="${r.c.lang === "ar" ? "مثال" : "Example"}"` : "";
/** A specialty worth printing under a service: not «عام» / "General", and not the one every service shares. */
const catFilter = (names: string[]) => {
  const uniq = new Set(names.filter(Boolean));
  return (t: string) => !!t && !/^(عام|عامة|general|other|أخرى)$/i.test(t.trim()) && uniq.size > 1;
};

/** WhatsApp link with a prefilled message («أهلاً، عايز أحجز تبييض — من موقع العيادة») and the page code. */
export function waFor(r: R, what?: string): string | null {
  if (!r.c.whatsapp) return null;
  const msg = [what ? `${s(r).hello} ${what} — ${s(r).fromSite}` : "", r.c.pageCode ?? ""].filter(Boolean).join(" ");
  return waUrl(r.c.whatsapp, msg || undefined);
}

/** The optional head of a widget (title / intro only when the owner wrote them; sections carry their own headings). */
function head(r: R, p: Record<string, unknown>, split = false): string {
  const t = textHtml(r.c, p.title);
  const i = txt(r.c, p.intro);
  if (!t && !i) return "";
  return `<div class="head${split && t && i ? " split" : ""}">${t ? `<h2>${t}</h2>` : ""}${i ? `<p class="intro">${escHtml(i)}</p>` : ""}</div>`;
}

function priceOf(r: R, price: number | null | undefined, label?: string): string {
  const show = r.c.site.settings?.show_prices ?? r.c.data.show_prices ?? false;
  if (!show || typeof price !== "number" || !(price > 0)) return "";
  return `<span class="price">${label ? `<small>${escHtml(label)}</small> ` : ""}<b dir="ltr">${escHtml(formatPrice(price, r.c.data.currency, r.c))}</b></span>`;
}

const ICON_WORDS: [RegExp, string][] = [
  [/زراع|implant/i, "tooth"], [/تقويم|brace|align/i, "smile"], [/تبييض|whiten|فينير|veneer|ابتسام/i, "sparkle"], [/عصب|root|جذور/i, "first-aid"],
  [/أطفال|طفل|child|paediatric|pediatric|kid/i, "baby"], [/جلد|بشر|derma|skin|ليزر|laser/i, "drop"], [/عيون|عين|eye|lasik/i, "eye"],
  [/طبيعي|physio|عظام|bone/i, "walk"], [/حشو|filling|تنظيف|scal|clean/i, "shield"], [/كشف|check|استشار|consult/i, "stethoscope"],
];
function iconFor(r: R, name: string): string {
  for (const [re, ic] of ICON_WORDS) if (re.test(name)) return ic;
  return /أسنان|dent/i.test(dataTxt(r.c, r.c.data.clinic.name)) ? "tooth" : "seal-check";
}

// ------------------------------------------------------------------------------------------------ services
function services(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  let list = chosen(c.data.services, p.items).filter((x) => dataTxt(c, x.name));
  if (!list.length) return null;
  // Fix round 2 (critique P1-29 / #18): a page in another language lists only the services named in it; the others are
  // one link «+3 خدمات بالعربي» to the same page in the site's language (never Arabic names inside an English list).
  let untranslated = 0;
  if (c.lang !== c.def && !r.sh.opts.editor) {
    const named = list.filter((x) => typeof (x.name as Record<string, string>)[c.lang] === "string" && (x.name as Record<string, string>)[c.lang].trim());
    if (named.length) {
      untranslated = list.length - named.length;
      list = named;
    }
  }
  // A widget without a variant (old pages, upgraded v1 sections) keeps the full list as ruled rows.
  const variant = String(p.variant ?? "list_ruled");
  const lim = int(p.limit, variant === "bento" ? 5 : variant === "photo_cards" ? 3 : 40);
  const feat = typeof p.feature === "string" ? list.find((x) => x.id === p.feature) : undefined;
  if (feat) list = [feat, ...list.filter((x) => x !== feat)];
  list = list.slice(0, lim);
  const L = s(r);
  const book = bookHref(c);
  // A row leads to the booking on the page; without one, to WhatsApp with the service prefilled. Fix round 2 (critique
  // N10 / #27): the booking opens with that service chosen (`?service=` across pages, `data-svc` on the same page).
  const hrefOf = (name: string, id?: string) => book ? (id && !book.startsWith("#") ? book.replace("#", `?service=${encodeURIComponent(id)}#`) : book) : waFor(r, name) ?? null;
  const svcAttr = (id: string) => (book?.startsWith("#") ? ` data-svc="${escAttr(id)}"` : "");
  const go = `<span class="go-c" aria-hidden="true">${icon("arrow-up-left", "ic flip-l")}</span>`;
  const priceOr = (price: number | null | undefined, cls = "") => priceOf(r, price, L.from) || `<span class="price-ask${cls}"><span class="ask">${escHtml(L.ask)}</span></span>`;
  // Fix round (critique P0-4): «تقسيط» only when the clinic said it offers instalments (proof data).
  const instClaim = claim(r, "instalments");
  const inst = instClaim === "hide" ? "" : txt(c, p.installments);
  const instReq = instClaim === "badge" ? reqAttrs(r, "instalments") : "";
  const catOk = catFilter(list.map((x) => dataTxt(c, x.specialty)));
  const cat = (sv: typeof list[number]) => (catOk(dataTxt(c, sv.specialty)) ? dataHtml(c, sv.specialty) : "");
  const icons = p.icons !== false;
  let body = "";
  if (variant === "bento") {
    const tiles = list.map((sv, i) => {
      const name = dataTxt(c, sv.name);
      const h = hrefOf(name, sv.id);
      const sub = i === 0 && inst ? "" : cat(sv);
      const chips = i === 0 && inst ? `<ul class="chips2${instReq ? " is-req" : ""}"${instReq}>${inst.split(/\s*[·•|]\s*/).filter(Boolean).slice(0, 4).map((x) => `<li>${escHtml(x)}</li>`).join("")}</ul>` : "";
      const inner = `${icons ? `<span class="ti">${icon(iconFor(r, name))}</span>` : ""}<h3>${dataHtml(c, sv.name)}</h3>${sub ? `<p>${sub}</p>` : ""}${chips}` +
        `<span class="pr">${priceOr(sv.price)}${h ? go : ""}</span>${i === 0 ? '<span class="ring" aria-hidden="true"></span>' : ""}`;
      const tile = h ? `<a class="sv-tile" href="${escAttr(h)}"${h.startsWith("https:") ? ' rel="noopener" target="_blank"' : svcAttr(sv.id)}>${inner}</a>` : `<div class="sv-tile">${inner}</div>`;
      return `<li${i === 0 && list.length > 2 ? ' class="feat"' : ""}>${tile}</li>`;
    }).join("");
    body = `<ul class="sv-bento${list.length < 3 ? ` n${list.length}` : ""}${icons ? "" : " no-ic"}">${tiles}</ul>`;
  } else if (variant === "photo_cards") {
    body = `<ul class="sv-cards${list.length >= 3 ? " snap-m" : ""}">${list.map((sv, i) => {
      const name = dataTxt(c, sv.name);
      const pr = priceOf(r, sv.price);
      return `<li><article class="sv-card${i === 0 ? " feat" : ""}"><span class="no" aria-hidden="true">${digits(c, pad2(i))}</span>${icons ? `<span class="ti">${icon(iconFor(r, name))}</span>` : ""}` +
        `<h3>${dataHtml(c, sv.name)}</h3>${cat(sv) ? `<p>${cat(sv)}</p>` : ""}` +
        `<div class="pr"><span>${escHtml(pr ? L.from : "")}</span>${pr ? pr.replace('class="price"', 'class="price pc"') : `<span class="ask">${escHtml(L.ask)}</span>`}</div></article></li>`;
    }).join("")}</ul>`;
  } else if (variant === "chips") {
    body = `<ul class="sv-chips">${list.map((sv) => {
      const h = hrefOf(dataTxt(c, sv.name));
      const inner = `${dataHtml(c, sv.name)}${priceOf(r, sv.price)}`;
      return `<li>${h ? `<a href="${escAttr(h)}"${h.startsWith("https:") ? ' rel="noopener" target="_blank"' : ""}>${inner}</a>` : `<span>${inner}</span>`}</li>`;
    }).join("")}</ul>`;
  } else {
    const rows = (items: typeof list) => `<ul class="sv-list">${items.map((sv, i) => {
      const name = dataTxt(c, sv.name);
      const h = hrefOf(name, sv.id);
      const tag = i === 0 && inst ? ` <span class="tag${instReq ? " is-req" : ""}"${instReq}>${escHtml(inst.split(/\s*[·•|]\s*/)[0])}</span>` : "";
      const inner = `<span class="n">${digits(c, pad2(i))}</span><span><h3>${dataHtml(c, sv.name)}${tag}</h3>${variant !== "tabs" && cat(sv) ? `<p>${cat(sv)}</p>` : ""}</span>${priceOr(sv.price)}${h ? go : "<span></span>"}`;
      return `<li>${h ? `<a class="sv-row" href="${escAttr(h)}"${h.startsWith("https:") ? ' rel="noopener" target="_blank"' : svcAttr(sv.id)}>${inner}</a>` : `<div class="sv-row">${inner}</div>`}</li>`;
    }).join("")}</ul>`;
    if (variant === "tabs") {
      const groups = new Map<string, typeof list>();
      for (const sv of list) {
        const k = dataTxt(c, sv.specialty) || c.ui.other;
        if (!groups.has(k)) groups.set(k, []);
        groups.get(k)!.push(sv);
      }
      const keys = [...groups.keys()].slice(0, 8);
      const tid = (i: number) => `t-${n.id}-${i}`;
      // Fix round 2 (critique #16): tabs only for at least two categories of at least two services each; else one list.
      if (keys.length < 2 || keys.some((k) => groups.get(k)!.length < 2)) body = rows(list);
      else body = `<div class="e-tabs sv-tabs"><div class="tl" role="tablist">${keys.map((k, i) => `<button type="button" role="tab" id="${tid(i)}b" aria-controls="${tid(i)}" aria-selected="${i === 0}">${escHtml(k)}</button>`).join("")}</div>` +
        keys.map((k, i) => `<div class="tp" role="tabpanel" id="${tid(i)}" aria-labelledby="${tid(i)}b"><h3>${escHtml(k)}</h3>${rows(groups.get(k)!)}</div>`).join("") + `</div>`;
    } else body = rows(list);
  }
  // Fix round 3: the link reads in the page's own language («+3 services in Arabic» on an English page); it goes to the
  // same page in the site's language.
  const defName = c.def === "ar" ? (c.lang === "ar" ? "بالعربي" : "in Arabic") : c.lang === "ar" ? "بالإنجليزي" : "in English";
  const more = untranslated ? `<p class="sv-more"><a href="${escAttr(c.href(r.page.slug, c.def))}" hreflang="${escAttr(c.def)}">${escHtml(c.lang === "ar"
    ? `+${untranslated} ${untranslated > 10 || untranslated < 3 ? "خدمة" : "خدمات"} ${defName}`
    : `+${untranslated} ${untranslated === 1 ? "service" : "services"} ${defName}`)}</a></p>` : "";
  return `${head(r, p, true)}${body}${more}`;
}

// ------------------------------------------------------------------------------------------------ doctors
/** The live «next free slot» line: empty and hidden in the page; `ui.js` fills it from `/_api/booking/next` when the
 * booking API knows one (never a made-up time). */
const nextSlot = (r: R, id: string, cls = "nx") => `<span class="${cls}" data-next="${escAttr(id)}" hidden><small>${escHtml(s(r).next)}</small><b></b></span>`;

function doctors(r: R, n: Node, eager: boolean): string | null {
  const p = P(n);
  const c = r.c;
  // Fix round 2 (critique N4 / #4): each doctor at most once per published page — the first block that shows them wins.
  // Fix round 3 (critique P0-1): the rule only prevents a repeat — a spotlight claims the ONE doctor it shows, so the
  // grid / rows after it still list every other doctor.
  let list = chosen(c.data.doctors, p.items).filter((d) => dataTxt(c, d.name) && notShown(r, "dr:" + d.id));
  if (!list.length) return null;
  const variant = String(p.variant ?? r.sh.theme.pack.compose.doctors);
  // Fix round 5 (CRITIQUE5 P0-B): on a service page the spotlight («دكتورك») features a doctor of that service — the
  // physio landing never presents the paediatrician; none fits → the spotlight is left out on that page.
  // Fix round 6 (CRITIQUE6 P1-1): every doctors layout on a selling page (grid, rows, carousel, text cards) lists only
  // the doctors of the page's service — «مين هيعالجك» over a laser page never lists the implantologist; none → no section.
  const fit = pageDoctors(c.data, (r.page as unknown as { draft?: { page?: unknown } }).draft?.page, list, r.sh.honesty.vertical);
  if (fit) {
    if (!fit.length) return null;
    list = fit;
  }
  for (const d of variant === "spotlight" ? list.slice(0, 1) : list) firstShow(r, "dr:" + d.id);
  const photos = new Map(arr(p.photos).filter((x) => typeof x.doctor === "string").map((x) => [String(x.doctor), x]));
  const L = s(r);
  const role = (d: typeof list[number]) => [dataHtml(c, d.title), dataHtml(c, d.specialty)].filter(Boolean).join(" · ");
  // The portrait: a picture the design set for this doctor, else the doctor's website profile (library picture or
  // starter photo, at its focal point), else the theme's art plate (a large initial).
  const pic = (d: typeof list[number], i: number, cls = "", small = false) => {
    const ph = photos.get(d.id);
    const name = dataTxt(c, d.name);
    if (ph && isImagePath(ph.src)) return imgTag(r, ph.src as string, name, 800, 1000, eager && i === 0, cls, small ? 0.08 : 0.33);
    const pr = doctorPhoto(d);
    if (pr?.src) return imgTag(r, pr.src, name, 800, 1000, eager && i === 0, [cls, focalCls(pr.fx, pr.fy)].filter(Boolean).join(" "), small ? 0.08 : 0.33);
    if (pr?.stock) return stockImg(r, pr.stock, name, eager && i === 0, small ? 0.08 : 0.33, undefined, [cls, focalCls(pr.fx, pr.fy)].filter(Boolean).join(" "));
    return plateHtml(small ? "mono" : r.sh.theme.pack.plates.doctor, seed(r, n, d.id), initial(name), small ? "sm" : "");
  };
  /** Credentials: the design's line for this doctor, else the profile's lines. */
  const credLines = (d: typeof list[number]) => {
    const own = txt(c, photos.get(d.id)?.cred);
    return own ? own.split(/\s*[·•|]\s*/).filter(Boolean) : credsOf(c, d);
  };
  const cred = (d: typeof list[number]) => credLines(d).slice(0, 2).join(" · ");
  const bookBtn = (d: typeof list[number], cls = "btn btn-o btn-sm") => {
    const h = bookHref(c) ?? waFor(r, dataTxt(c, d.name));
    return h ? `<a class="${cls}" href="${escAttr(h)}"${h.startsWith("https:") ? ' rel="noopener" target="_blank"' : ""}><span>${escHtml(L.book)}</span></a>` : "";
  };
  const dn = `dn-${Math.min(4, list.length === 4 ? 4 : Math.min(3, list.length))}`;
  // Fix round 5 (CRITIQUE5 P1-D): the phone swipe row is for a teaser (the home page, a landing); a page made to
  // browse the doctors lists them, one compact card under another.
  const teaser = r.page.slug === "" || (r.page as unknown as { kind?: string }).kind === "landing";
  const snapM = teaser && list.length >= 3 ? " snap-m" : "";
  // Fix round (critique P1-1): no portrait for any doctor → the text doctor card (name, title, two credentials, the
  // next free slot, book), never a row of giant letter plates or letter tiles (library C2 / W4).
  const hasPic = (d: typeof list[number]) => { const ph = photos.get(d.id); return !!(ph && isImagePath(ph.src)) || !!doctorPhoto(d); };
  if (!list.some(hasPic)) {
    if (variant === "spotlight") {
      const d = list[0];
      const quote = txt(c, p.quote);
      const creds = arr(p.creds).map((x) => txt(c, x.text)).filter(Boolean);
      const lines = creds.length ? creds : credLines(d);
      const bio = dataTxt(c, d.bio ?? null);
      const facts = [experienceOf(c, d), languagesOf(c, d)].filter(Boolean);
      // Fix round 6 (CRITIQUE6 P1-3): on a wide screen the face-less spotlight is anchored by the theme's flat monogram
      // plate (≈176 px, the doctor's initial) beside the text; the phone keeps the small avatar next to the name.
      const letter = initial(dataTxt(c, d.name));
      return `<div class="dr-spot no-ph" data-dr="${escAttr(d.id)}"><span class="sp-mono" aria-hidden="true"><span class="ltr-big">${escHtml([...letter][0] ?? "")}</span></span><div>` + (quote ? `<figure class="e-quote"><blockquote>${escHtml(quote)}</blockquote></figure>` : "") +
        `<div class="who-m"><span class="av av-l">${plateHtml("mono", seed(r, n, d.id), letter, "sm")}</span><div class="who"><h3>${dataHtml(c, d.name)}</h3><span>${role(d)}</span></div></div>` +
        (bio ? `<p class="bio">${escHtml(bio)}</p>` : "") + (facts.length ? `<p class="facts">${facts.map((x) => `<span>${escHtml(x)}</span>`).join("")}</p>` : "") +
        (lines.length ? `<ul class="e-list hairline-list cols-2 creds">${lines.slice(0, 8).map((x) => `<li>${icon("seal-check")}<span>${escHtml(x)}</span></li>`).join("")}</ul>` : "") +
        (p.button !== false ? `<div class="actions">${bookBtn(d, "btn btn-p")}${nextSlot(r, d.id)}</div>` : "") + `</div></div>`;
    }
    // Fix round 4 (CRITIQUE4 P1-9): every text card carries the theme's monogram plate (the doctor's initial) at its
    // head; a doctor with no credentials gets the card's quiet form — languages / a short bio line when known, the
    // card closing up under the name instead of an empty middle; three or more become a snap row on phones.
    const tcards = list.map((d) => {
      const lines = credLines(d).slice(0, 2);
      const exp = experienceOf(c, d);
      const mono = `<span class="av">${plateHtml("mono", seed(r, n, d.id), initial(dataTxt(c, d.name)), "sm")}</span>`;
      const lang = languagesOf(c, d);
      const bio = cut(dataTxt(c, d.bio ?? null), 110);
      const body = lines.length || exp
        ? `<ul class="creds">${exp ? `<li>${icon("seal-check")}<span>${escHtml(exp)}</span></li>` : ""}${lines.map((x) => `<li>${icon("award")}<span>${escHtml(x)}</span></li>`).join("")}</ul>`
        : bio || lang ? `<p class="tc-note">${escHtml(bio || lang)}</p>` : "";
      return `<li><article class="dr-tc${lines.length || exp ? "" : " no-cred"}" data-dr="${escAttr(d.id)}"><div class="tc-top">${mono}<div><h3>${dataHtml(c, d.name)}</h3>${role(d) ? `<p class="role">${role(d)}</p>` : ""}</div></div>` +
        body + `<div class="bk">${nextSlot(r, d.id, "nx")}${p.button === false ? "" : bookBtn(d, "btn btn-o btn-sm")}</div></article></li>`;
    }).join("");
    return `${head(r, p, true)}<ul class="dr-text ${dn}${snapM}" tabindex="0">${tcards}</ul>`;
  }
  if (variant === "spotlight") {
    const d = list[0];
    const quote = txt(c, p.quote);
    const sig = txt(c, p.signature);
    const creds = arr(p.creds).map((x) => txt(c, x.text)).filter(Boolean);
    const lines = creds.length ? creds : credLines(d);
    const bio = dataTxt(c, d.bio ?? null);
    const facts = [experienceOf(c, d), languagesOf(c, d)].filter(Boolean);
    return `<div class="dr-spot" data-dr="${escAttr(d.id)}"><div class="ph">${pic(d, 0)}${sig ? `<span class="sig" lang="en" dir="ltr">${escHtml(sig)}</span>` : ""}</div><div>` +
      (quote ? `<figure class="e-quote"><blockquote>${escHtml(quote)}</blockquote></figure>` : "") +
      `<div class="who"><h3>${dataHtml(c, d.name)}</h3><span>${role(d)}</span></div>` +
      (bio ? `<p class="bio">${escHtml(bio)}</p>` : "") +
      (facts.length ? `<p class="facts">${facts.map((x) => `<span>${escHtml(x)}</span>`).join("")}</p>` : "") +
      (lines.length ? `<ul class="e-list hairline-list cols-2 creds">${lines.slice(0, 8).map((x) => `<li>${icon("seal-check")}<span>${escHtml(x)}</span></li>`).join("")}</ul>` : "") +
      (p.button !== false ? `<div class="actions">${bookBtn(d, "btn btn-p")}${nextSlot(r, d.id)}</div>` : "") + `</div></div>`;
  }
  if (variant === "row") {
    return `${head(r, p, true)}<ul class="dr-rows ${dn}${snapM}">${list.map((d, i) => {
      const exp = experienceOf(c, d);
      const meta = [d.specialty ? `<span>${icon("stethoscope")}${dataHtml(c, d.specialty)}</span>` : "", exp ? `<span>${icon("seal-check")}${escHtml(exp)}</span>` : "",
        cred(d) ? `<span>${icon("award")}${escHtml(cred(d))}</span>` : ""].filter(Boolean).join("");
      return `<li><article class="dr-row" data-dr="${escAttr(d.id)}"><div class="top2">${hasPic(d) ? `<span class="av">${pic(d, i, "", true)}</span>` : ""}<div><h3>${dataHtml(c, d.name)}</h3>${d.title ? `<p class="role">${dataHtml(c, d.title)}</p>` : ""}</div></div>` +
        (meta ? `<div class="meta">${meta}</div>` : "") +
        `<div class="bk">${nextSlot(r, d.id, "nx")}${p.button === false ? "" : bookBtn(d, "btn btn-p btn-sm")}</div></article></li>`;
    }).join("")}</ul>`;
  }
  // A doctor without a portrait among doctors with one: the same card without the picture, never a letter plate.
  const cards = list.map((d, i) => `<li><article class="dr-card${hasPic(d) ? "" : " no-ph"}" data-dr="${escAttr(d.id)}">${hasPic(d) ? `<div class="ph">${pic(d, i)}</div>` : ""}<h3>${dataHtml(c, d.name)}</h3>${role(d) ? `<p class="role">${role(d)}</p>` : ""}` +
    `${cred(d) ? `<p class="cred">${escHtml(cred(d))}</p>` : ""}${nextSlot(r, d.id, "nx nx-line")}${p.button === true ? `<div class="act">${bookBtn(d)}</div>` : ""}</article></li>`).join("");
  if (variant === "carousel") {
    const id = `dc-${n.id}`;
    return `${head(r, p, true)}<div class="snap-nav" data-snap="${id}"><button type="button" data-dir="-1" aria-label="${escAttr(L.prev)}">${icon("arrow", "ic flip")}</button><button type="button" data-dir="1" aria-label="${escAttr(L.nextBtn)}">${icon("arrow-left", "ic flip")}</button></div>` +
      `<ul class="snap dr-grid ${dn}" id="${id}" tabindex="0">${cards}</ul>`;
  }
  return `${head(r, p, true)}<ul class="dr-grid ${dn}${snapM}">${cards}</ul>`;
}

function doctor(r: R, n: Node, eager: boolean): string | null {
  // Fix round 5 (P0-B): with no doctor set, a service page features the first doctor of that service (none → nothing).
  const pool = pageDoctors(r.c.data, (r.page as unknown as { draft?: { page?: unknown } }).draft?.page, r.c.data.doctors, r.sh.honesty.vertical) ?? r.c.data.doctors;
  const d = r.c.data.doctors.find((x) => x.id === P(n).doctor) ?? (P(n).doctor ? null : pool[0] ?? null);
  if (!d) return null;
  const fake: Node = { id: n.id, type: "doctors", props: { items: [d.id], variant: "grid", button: P(n).button !== false } };
  return doctors(r, fake, eager);
}

// ------------------------------------------------------------------------------------------------ booking / forms
function waAlt(r: R): string {
  const h = waFor(r);
  return h ? `<p class="f-alt">${escHtml(s(r).waAlt.split(" ").slice(0, 2).join(" "))} <a href="${escAttr(h)}" rel="noopener" target="_blank">${escHtml(s(r).waAlt.split(" ").slice(2).join(" "))}</a></p>` : "";
}

function booking(r: R, n: Node): string | null {
  const p = P(n);
  // Spec 026 gaps: the card (the clinical hero's booking-first card) is the compact booking: selects for doctor,
  // branch and service, a strip of day chips, then time or period chips — the real slots, not a picture of them.
  const compact = p.variant === "card";
  const v1html = bookingV1(v1(n, "booking"), r.c, anchorFor(r, n), { compact }) ?? "";
  // The v1 markup holds the booking app container and the request-form fallback; re-framed as the theme's card.
  const inner = v1html.replace(/^<div class="wrap"><div class="form-card bk">/, "").replace(/<\/div><\/div>$/, "");
  const fee = txt(r.c, p.fee);
  const withFee = fee ? inner.replace(/<\/h2>/, `</h2><p class="intro">${escHtml(fee)}</p>`) : inner;
  // Fix round P0-7 (the mock): the card says what it is — «احجز زيارتك» — and the consultation price from the clinic's
  // own data when prices are shown (a «كشف» / consultation service), never a typed number.
  let cardHead = "";
  if (compact && !/<h2/.test(withFee.slice(0, withFee.indexOf("bk-app")))) {
    const c = r.c;
    const show = c.site.settings?.show_prices ?? c.data.show_prices ?? false;
    const visit = c.data.services.find((x) => typeof x.price === "number" && x.price > 0 && /كشف|استشار|consult|check-?up|visit/i.test(dataTxt(c, x.name)));
    const price = show && visit ? `${dataTxt(c, visit.name)} ${formatPrice(visit.price!, c.data.currency, c)}` : "";
    cardHead = `<div class="head bk-hd"><h2>${escHtml(c.lang === "ar" ? "احجز زيارتك" : "Book your visit")}</h2>${price || fee ? `<p class="intro">${escHtml([price, fee].filter(Boolean).join(" · "))}</p>` : ""}</div>`;
  }
  const rt = compact && firstShow(r, "rating") ? proofItem(r.c, "rating") : null;
  const rate = rt ? `<p class="bk-rate"><span class="stars" aria-hidden="true">★</span><b dir="ltr">${escHtml(rt.value)}</b><span>${escHtml(rt.label)}</span></p>` : "";
  return `<div class="fm bk${p.variant === "wide" ? " wide" : ""}${compact ? " bk-compact" : ""}">${rate}${cardHead}${cardHead ? inner : withFee}${waAlt(r)}</div>`;
}

function form(r: R, n: Node): string | null {
  const p = P(n);
  const variant = String(p.variant ?? "card");
  const c = r.c;
  const L = s(r);
  if (variant === "whatsapp_handoff") {
    // Fix round 2 (P2-26) / round 3 (CRITIQUE3 P2-25): the first four services, then one «كل الخدمات» chip — five chips
    // that sit as an even 2+2+1 on phones, not a wall of chips.
    const all = chosen(c.data.services, p.items).filter((x) => dataTxt(c, x.name));
    const list: (typeof all[number] | null)[] = all.length > 5 ? [...all.slice(0, 4), null] : all;
    if (!c.whatsapp) return null;
    const links = (list.length ? list : [null]).map((sv) => {
      const name = sv ? dataTxt(c, sv.name) : "";
      const h = waFor(r, name || undefined)!;
      return `<li><a href="${escAttr(h)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${sv ? dataHtml(c, sv.name) : escHtml(all.length > 5 ? L.all : c.ui.whatsapp)}</span></a></li>`;
    }).join("");
    return `<div class="fm fm-wa">${head(r, p) || `<div class="head"><h3>${escHtml(L.waPick)}</h3></div>`}<ul class="sv-chips">${links}</ul></div>`;
  }
  const short = variant === "short_lead";
  const sec: Section = { id: n.id, type: "form", version: 1, content: short ? { ...p, ask_service: true, ask_doctor: false, ask_day: false } : (p as Record<string, unknown>) };
  const t = textHtml(c, p.title, short ? "" : c.ui.book);
  const i = txt(c, p.intro);
  const hd = t || i ? `<div class="head">${t ? `<h3>${t}</h3>` : ""}${i ? `<p class="intro">${escHtml(i)}</p>` : ""}</div>` : "";
  return `<div class="fm${short ? "" : " wide"}">${hd}${requestForm(sec, c, anchorFor(r, n), { note: !short })}${waAlt(r)}</div>`;
}

/** The anchor ids of a form's fields (unique on the page: the node id). */
const anchorFor = (_r: R, n: Node) => `f-${n.id}`;

// ------------------------------------------------------------------------------------------------ offer
/**
 * Fix round 2 (critique P0-1): the selling block of a landing's first screen. The price is the clinic's own: the
 * owner's offer when they filled one («ده عرضي»: price, old price, until, instalment line), else the real price of the
 * service the page sells (`page.sells`), «يبدأ من 350 ج.م»; without a price, the check-up line «اعرف السعر في الكشف ·
 * الكشف 400 ج.م» when the clinic has a priced check-up. Then WhatsApp (filled) and call / book. In the editor the
 * template's example numbers show badged «مثال» with «ده عرضي — عدّل الأرقام».
 */
function offerHero(r: R, n: Node): string | null {
  const p = P(n) as Record<string, unknown> & { __exo?: true };
  const c = r.c;
  const show = c.site.settings?.show_prices ?? c.data.show_prices ?? false;
  const pg = r.page as unknown as { sold?: (typeof c.data.services)[number] | null; bundle?: boolean; draft?: { page?: unknown } };
  const sold = pg.sold ?? null;
  const bundle = pg.bundle === true;
  const svc = p.sells === true ? sold : typeof p.service === "string" ? c.data.services.find((x) => x.id === p.service) ?? null : null;
  const svcPrice = !bundle && show && svc && typeof svc.price === "number" && svc.price > 0 ? svc.price : null;
  // Fix round 3 (CRITIQUE3 P0-3): the template's example numbers never sit beside a different real price — when the
  // sold service has a real shown price, that price is the card (the example offer goes); a bundle has only the owner's.
  const exNums = p.__exo === true;
  const own = typeof p.price === "number" && p.price > 0 && !(exNums && svcPrice) ? p.price : null;
  const price = own ?? svcPrice;
  const old = own && typeof p.old_price === "number" && p.old_price > own ? p.old_price : null;
  const until = own && typeof p.until === "string" ? formatDate(p.until, c) : null;
  const instClaim = claim(r, "instalments");
  const inst = own && instClaim !== "hide" ? txt(c, p.installments) : "";
  const L = s(r);
  const cur = c.data.currency ? (c.ui.currency[c.data.currency] ?? c.data.currency) : "";
  const title = own || bundle ? txt(c, p.title) : "";
  const name = svc && !bundle ? dataTxt(c, svc.name) : "";
  const ar = c.lang === "ar";
  // One designed price block (T4): «يبدأ من» label, then the amount and the currency as ONE unbreakable, isolated run
  // (Western digits from the site setting, the currency after the number in both directions), then what it is.
  const amount = (v: number) => `<bdi class="amt" dir="ltr"><b>${escHtml(digits(c, v.toLocaleString("en-US")))}</b>${cur ? `&nbsp;<span class="cur">${escHtml(cur)}</span>` : ""}</bdi>`;
  let money = "";
  if (price) {
    money = `<p class="of-big"><span class="from">${escHtml(L.from)}</span>${amount(price)}` +
      `${old ? `<s dir="ltr">${escHtml(formatPrice(old, c.data.currency, c))}</s>` : ""}</p>` +
      (title || name ? `<p class="of-svc">${escHtml(title || name)}</p>` : "");
  } else {
    // No price: a calm two-line block — «السعر بيتحدد في الكشف», then the check-up of the page's OWN kind and its price
    // (never a check-up of another vertical; nothing when the clinic has none). A bundle never borrows a single service's
    // price: without the owner's offer price it lists what it includes.
    const kin = new Set(kinServices(c.data, pg.draft?.page, r.sh.honesty.vertical).map((x) => x.id));
    const visits = show ? c.data.services.filter((x) => kin.has(x.id) && typeof x.price === "number" && x.price > 0 && /كشف|استشار|consult|check-?up|visit/i.test(dataTxt(c, x.name))) : [];
    const words = (t: string) => t.toLowerCase().split(/[\s·،,/()-]+/).filter((w) => w.length > 2 && !/^(كشف|استشارة|جلسة|consult|consultation|check-?up|visit|session)$/.test(w));
    const soldW = new Set(svc ? words(dataTxt(c, svc.name)) : []);
    const cs = visits.find((x) => words(dataTxt(c, x.name)).some((w) => soldW.has(w))) ?? visits.find((x) => !serviceVertical(x)) ?? visits[0];
    const inc = bundle && title ? `<p class="of-inc">${icon("check-circle")}<span>${escHtml(title)}</span></p>` : "";
    // A bundle without the owner's price says so in the first screen (the ask line), then what it includes.
    // Fix round 5 (CRITIQUE5 P1-5): …with the clinic's own check-up price of the page's kind when it has one.
    // A bundle that is itself a check-up (exam + X-ray + cleaning) never shows a single check-up's price: it would read
    // as the bundle's.
    let inBundle = false;
    try { inBundle = !!cs && bundle && new RegExp(String((pg.draft?.page as { sells_match?: unknown } | undefined)?.sells_match ?? "^$"), "i").test(dataTxt(c, cs.name)); } catch { /* bad pattern */ }
    const csLine = cs && !inBundle ? `<span class="v"><span class="nm">${escHtml(dataTxt(c, cs.name))}</span>${amount(cs.price!)}</span>` : "";
    if (bundle) money = `<p class="of-ask"><span class="k">${escHtml(ar ? "اسأل عن سعر الباقة" : "Ask about the package price")}</span>${csLine}</p>${inc}`;
    else if (cs) money = `<p class="of-ask"><span class="k">${escHtml(ar ? "السعر بيتحدد في الكشف" : "Your price is set at the check-up")}</span>` +
      `${csLine}</p>${inc}`;
    else if (inc) money = inc;
  }
  const extra = (inst ? `<p class="of-inst">${escHtml(inst)}</p>` : "") + (until ? `<p class="of-until">${icon("clock-countdown")}<span>${escHtml(c.ui.until)} ${escHtml(until)}</span></p>` : "");
  const exo = exNums && !!own && r.sh.honesty.examples === "badge";
  const ownBtn = exo && r.sh.opts.editor ? `<button type="button" class="ed-own" data-ed-own="${escAttr(n.id)}">${escHtml(ar ? "ده عرضي — عدّل الأرقام" : "This is my offer — edit the numbers")}</button>` : "";
  const what = name || title;
  const wa = waFor(r, what || undefined);
  const book = bookHref(c);
  const acts = [wa ? `<a class="btn btn-wa btn-waf btn-lg" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(ar ? "احجز على واتساب" : "Book on WhatsApp")}</span></a>` : "",
    c.tel ? `<a class="btn ${wa ? "btn-o" : "btn-p"} btn-lg" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(c.ui.call)}</span></a>` : "",
    !wa && book ? `<a class="btn btn-o btn-lg" href="${escAttr(book)}">${icon("calendar")}<span>${escHtml(c.ui.book)}</span></a>` : ""].filter(Boolean).slice(0, 2).join("");
  if (!money && !acts) return null;
  const body = money || extra ? `<div class="of-money${exo ? " is-ex" : ""}${price ? "" : " ask"}"${exo ? ` data-ex="${escAttr(ar ? "مثال — أرقام القالب" : "Example — template numbers")}"` : ""}>${money}${extra}${ownBtn}</div>` : "";
  return `<div class="of-hero${price ? "" : " no-price"}">${body}${acts ? `<div class="actions">${acts}</div>` : ""}</div>`;
}

function offer(r: R, n: Node, eager: boolean): string | null {
  const p = P(n);
  const c = r.c;
  if (p.variant === "hero") return offerHero(r, n);
  // The price is the owner's, else the clinic's own price of the chosen service, else (no service chosen) of the first
  // service with a price; never invented.
  const shown = c.site.settings?.show_prices ?? c.data.show_prices ?? false;
  const svc = typeof p.service === "string" ? c.data.services.find((x) => x.id === p.service)
    : typeof p.price === "number" ? undefined : c.data.services.find((x) => typeof x.price === "number" && x.price > 0);
  const t = textHtml(c, p.title) || (svc ? dataHtml(c, svc.name) : "");
  const body = richOut(r, p.body === undefined ? undefined : p.body);
  if (!t && !body) return null;
  const L = s(r);
  const price = typeof p.price === "number" && p.price > 0 ? p.price : shown && svc && typeof svc.price === "number" && svc.price > 0 ? svc.price : null;
  const old = typeof p.old_price === "number" && p.old_price > (price ?? 0) ? p.old_price : null;
  const until = typeof p.until === "string" ? formatDate(p.until, c) : null;
  // Fix round (critique P0-4): «تقسيط» only when the clinic offers it; a sticker («-25%», «لفترة محدودة») and a
  // countdown only on an offer with the owner's end date.
  const instClaim = claim(r, "instalments");
  const inst = instClaim === "hide" ? "" : txt(c, p.installments);
  const sticker = until ? txt(c, p.sticker) : "";
  const note = textHtml(c, p.note);
  const img = isImagePath(p.image) ? imgTag(r, p.image, txt(c, p.alt), 1200, 900, eager, "", 0.45) : isStock(p.stock) ? stockImg(r, p.stock, txt(c, p.alt), eager, 0.45, [4, 3]) : "";
  // No picture: an art plate only when the design asks for one (`plate`), else a text-only card.
  const plateKind = typeof p.plate === "string" ? (p.plate === "auto" ? r.sh.theme.pack.plates.default : p.plate) : null;
  const media = img || (plateKind ? plateHtml(plateKind as never, seed(r, n), price ? digits(c, String(price)) : "") : "");
  const cd = p.countdown === true && typeof p.until === "string" && /^\d{4}-\d{2}-\d{2}$/.test(p.until) ? countdownHtml(r, "e-countdown", `${p.until}T23:59`, "", "") : "";
  const wa = waFor(r, txt(c, p.title));
  const instAttr = instClaim === "badge" ? ` is-req"${reqAttrs(r, "instalments")}` : `"`;
  const book = bookHref(c);
  const acts = [wa ? `<a class="btn btn-p btn-lg" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(until || old ? L.offerBook : c.lang === "ar" ? "احجز على واتساب" : "Book on WhatsApp")}</span></a>` : "",
    book ? `<a class="btn btn-o btn-lg" href="${escAttr(book)}">${icon("calendar")}<span>${escHtml(c.ui.book)}</span></a>` : "",
    !wa && !book && c.tel ? `<a class="btn btn-p btn-lg" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(c.ui.call)}</span></a>` : ""].join("");
  const cur = c.data.currency ? (c.ui.currency[c.data.currency] ?? c.data.currency) : "";
  const priceRow = price ? `<div class="of-price"><span class="from">${escHtml(L.from)}</span><b dir="ltr">${escHtml(digits(c, price.toLocaleString("en-US")))}</b><span>${escHtml(cur)}</span>${old ? `<s dir="ltr">${escHtml(formatPrice(old, c.data.currency, c))}</s>` : ""}</div>` : "";
  return `<article class="of-card${media ? "" : " no-media"}${p.variant === "band" ? " sf-dark" : ""}">${sticker ? `<span class="sticker" dir="ltr">${escHtml(sticker)}</span>` : ""}<div>` +
    `${t ? `<h2>${t}</h2>` : ""}${body ? `<div class="body">${body}</div>` : ""}${priceRow}${inst ? `<p class="of-inst${instAttr}>${escHtml(inst)}</p>` : ""}` +
    `${until ? `<p class="of-until">${icon("clock-countdown")}<span>${escHtml(c.ui.until)} ${escHtml(until)}</span></p>` : ""}${cd}${note ? `<p class="note">${note}</p>` : ""}` +
    `${acts ? `<div class="actions">${acts}</div>` : ""}</div>${media ? `<div class="media">${media}</div>` : ""}</article>`;
}

// ------------------------------------------------------------------------------------------------ trust
function testimonials(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  const items = arr(p.items).filter((it) => it.consented === true && txt(c, it.text)).map((it) => ({
    text: txt(c, it.text), name: typeof it.name === "string" ? it.name.trim().slice(0, 20) : "", treatment: txt(c, it.treatment).slice(0, 40), ex: exItem(r, it),
  }));
  const who = (x: (typeof items)[number]) => (x.name ? `<b>${escHtml(x.name)}</b>` : "") + (x.treatment ? `<span class="tr">${escHtml(x.treatment)}</span>` : "");
  const own = ratingOf(c);
  const rating = typeof p.rating === "string" && /^[0-5](\.[0-9])?$/.test(p.rating) ? digits(c, p.rating) : own?.value ?? "";
  const variant = String(p.variant ?? "google_strip");
  // No confirmed quote (fix round, critique P0-9 / P1-12): one quiet line with the owner's rating and a link to the
  // reviews, at most once per page; nothing at all without a rating (the section then collapses).
  if (!items.length) {
    if (!own || !firstShow(r, "rating")) return null;
    const link = own.url ? ` <a class="ts-go" href="${escAttr(own.url)}" rel="noopener" target="_blank">${escHtml(c.lang === "ar" ? `اقرا التقييمات على ${own.source}` : `Read the reviews on ${own.source}`)}${icon("arrow", "ic flip")}</a>` : "";
    return `<p class="ts-line"><span class="stars" aria-hidden="true">★</span><b dir="ltr">${escHtml(own.value)}</b><span>${escHtml(proofItem(c, "rating")!.label)}</span>${link}</p>`;
  }
  const fig = (x: (typeof items)[number]) => `<figure class="tst"${x.ex}><blockquote>${escHtml(x.text)}</blockquote>${who(x) ? `<figcaption>${who(x)}</figcaption>` : ""}</figure>`;
  // One long quote, start-aligned, with the first name and the treatment; no rating needed (library NEEDS).
  if (variant === "single") {
    const x = items[0];
    return `${head(r, p)}<figure class="ts-1"${x.ex}><blockquote>${escHtml(x.text)}</blockquote>${who(x) ? `<figcaption>${who(x)}</figcaption>` : ""}</figure>`;
  }
  if (variant === "quote_large") {
    const x = items[0];
    return `${head(r, p)}<figure class="ts-q"${x.ex}><blockquote>${escHtml(x.text)}</blockquote>${x.name ? `<figcaption>${escHtml(x.name)}</figcaption>` : ""}</figure>`;
  }
  if (variant === "google_strip" && rating && firstShow(r, "rating")) {
    const count = txt(c, p.count) || (!p.rating && own ? proofItem(c, "rating")!.label : "");
    return `${head(r, p)}<div class="ts-g"><div class="score"><b dir="ltr">${escHtml(rating)}</b><span class="stars" aria-hidden="true">★★★★★</span>${count ? `<small>${escHtml(count)}</small>` : ""}</div>${items.slice(0, 3).map(fig).join("")}</div>`;
  }
  return `${head(r, p)}<ul class="ts-list">${items.slice(0, 6).map((x) => `<li>${fig(x)}</li>`).join("")}</ul>`;
}

function beforeAfter(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  const ok = (v: unknown) => {
    const src = safeImage(v);
    return src && src.startsWith("/media/") ? src : null;
  };
  const pairs = arr(p.pairs).filter((it) => typeof it.consent === "string" && it.consent && ok(it.before) && ok(it.after));
  if (!pairs.length) {
    // Empty: nothing on the published page (a stock before / after would deceive); in the editor a calm labelled
    // pair of frame plates says what goes here and on what condition.
    if (!r.sh.opts.editor) return null;
    const slot = (lab: string, k: string) => `<figure>${plateHtml("frame", `${c.site.subdomain}/${n.id}/${k}`)}<figcaption>${escHtml(lab)}</figcaption></figure>`;
    const hint = c.lang === "ar" ? "حط هنا صور حالات حقيقية بموافقة مكتوبة من المريض — نفس الزاوية والإضاءة. مش هتظهر في الموقع لحد ما تضيفها."
      : "Add real cases here with the patient's written consent — same angle and light. Nothing shows on the site until you do.";
    return `${head(r, p)}<ul class="bas ban-1 ba-empty"><li class="ba">${slot(c.ui.before, "b")}${slot(c.ui.after, "a")}<p class="ba-cap">${escHtml(hint)}</p></li></ul>`;
  }
  const im = (src: string, alt: string, cls = "") => `<img${cls ? ` class="${cls}"` : ""} src="${escAttr(src)}" alt="${escAttr(alt)}" width="800" height="800" loading="lazy" decoding="async">`;
  if (p.variant === "slider") {
    return `${head(r, p)}<ul class="bas ban-${Math.min(2, pairs.length)}">${pairs.map((it) => {
      const cap = txt(c, it.caption);
      return `<li><div class="ba-sl"><img src="${escAttr(ok(it.before)!)}" alt="${escAttr(c.ui.before + (cap ? " — " + cap : ""))}" width="800" height="600" loading="lazy" decoding="async">${im(ok(it.after)!, c.ui.after + (cap ? " — " + cap : ""), "af")}` +
        `<span class="bar" aria-hidden="true"></span><span class="lb">${escHtml(c.ui.before)}</span><span class="lb r">${escHtml(c.ui.after)}</span>` +
        `<input type="range" min="0" max="100" value="50" aria-label="${escAttr(s(r).drag)}" data-ba></div>${cap ? `<p class="ba-cap">${escHtml(cap)}</p>` : ""}</li>`;
    }).join("")}</ul>`;
  }
  return `${head(r, p)}<ul class="bas ban-${Math.min(2, pairs.length)}">${pairs.map((it) => {
    const cap = txt(c, it.caption);
    return `<li class="ba"><figure>${im(ok(it.before)!, c.ui.before)}<figcaption>${escHtml(c.ui.before)}</figcaption></figure><figure>${im(ok(it.after)!, c.ui.after)}<figcaption>${escHtml(c.ui.after)}</figcaption></figure>${cap ? `<p class="ba-cap">${escHtml(cap)}</p>` : ""}</li>`;
  }).join("")}</ul>`;
}

function stats(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  const d = c.data;
  const specs = new Set([...d.services, ...d.doctors].map((x) => dataTxt(c, x.specialty)).filter(Boolean)).size;
  const variant = String(p.variant ?? "band");
  const li = (num: string, label: string, opts: { count?: number; suffix?: string; stars?: boolean; kind?: string; ex?: string } = {}) =>
    `<li${opts.kind ? ` data-k="${opts.kind}"` : ""}${opts.ex ?? ""}><b dir="ltr"><span${opts.count !== undefined ? ` data-count="${opts.count}"` : ""}>${escHtml(num)}</span>${opts.suffix ? `<small>${escHtml(opts.suffix)}</small>` : ""}${opts.stars ? ` <span class="st" aria-hidden="true">★★★★★</span>` : ""}</b><span>${escHtml(label)}</span></li>`;
  const asked = arr(p.items).map((it) => String(it?.kind ?? ""));
  // Each item keeps its proof key (rating, years, treated, doctors…): a value shows once per page (fix round P0-9).
  const keyOf = (kind: string) => (kind === "cases" ? "treated" : kind);
  const items: { key: string; html: string }[] = arr(p.items).flatMap((it) => {
    const kind = String(it?.kind ?? "");
    // Spec 026 gaps: the owner's proof (rating with its source, years since founding, treated cases); empty → hidden.
    if (kind === "rating" || kind === "years" || kind === "cases") {
      const pi = proofItem(c, kind);
      return pi ? [{ key: keyOf(kind), html: li(pi.value, txt(c, it?.label) || pi.label, { stars: pi.stars, kind }) }] : [];
    }
    const tv = txt(c, it?.text);
    // A count of one reads as thin («1 الأطباء»): counted stats show from two up (bold NEEDS § 4).
    // Fix round: a count is proof only when it is big enough to say something (3 services or 2 specialties do not).
    const many = (x: number, min: number) => (x >= min ? x : 0);
    const v = kind === "doctors" ? many(d.doctors.length, 3) : kind === "services" ? many(d.services.length, 8) : kind === "branches" ? many(d.branches.length, 2)
      : kind === "specialties" ? many(specs, 4) : int(it?.value, 0);
    if (!v && !tv) return [];
    const label = txt(c, it?.label) ||
      (kind === "doctors" ? c.ui.doctorsLabel : kind === "services" ? c.ui.servicesLabel : kind === "branches" ? c.ui.branchesLabel : kind === "specialties" ? (c.lang === "ar" ? "تخصصات" : "Specialties") : "");
    const num = tv || String(v);
    const counted = ["doctors", "services", "branches", "specialties"].includes(kind);
    return [{ key: counted ? kind : `custom:${num}`, html: li(digits(c, num), label, { count: p.animate === true && !tv ? v : undefined, suffix: txt(c, it?.suffix), stars: it?.stars === true, kind, ex: exItem(r, it) }) }];
  });
  // The hero's proof row and the stat band lead with the owner's proof when there is some (art-direction § 4.9: the
  // rating, the years, the cases — real numbers only), then the clinic's own counts; `trust: false` keeps the list as set.
  if ((variant === "proof" || variant === "band") && p.trust !== false) {
    const lead = proofItems(c).filter((x) => !asked.includes(x.kind)).map((x) => ({ key: keyOf(x.kind), html: li(x.value, x.label, { stars: x.stars, kind: x.kind }) }));
    if (lead.length) {
      const cap = variant === "proof" ? Math.max(3, Math.min(4, items.length)) : 4;
      items.unshift(...lead);
      items.splice(cap);
    }
  }
  const shown = items.filter((x) => firstShow(r, x.key)).map((x) => x.html);
  const logo = p.logo === true ? safeImage(d.clinic.logo_url) : null;
  if (!shown.length && !logo) return null;
  const lg = logo ? `<img class="st-logo" src="${escAttr(logo)}" alt="" width="72" height="72">` : "";
  if (!shown.length) return lg;
  if (variant === "proof") return `${lg}<ul class="pf pfn-${Math.min(4, shown.length)}">${shown.slice(0, 4).join("")}</ul>`;
  return `${lg}<ul class="stt stn-${Math.min(6, Math.max(2, shown.length))}">${shown.join("")}</ul>`;
}

function faq(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  const items = arr(p.items).map((it) => ({ q: textHtml(c, it.question), qt: txt(c, it.question), a: txt(c, it.answer), ah: richOut(r, it.answer), ex: exItem(r, it) })).filter((x) => x.q && x.a);
  if (!items.length) return null;
  const L = s(r);
  const list = `<div class="fq-list">${items.slice(0, 12).map((x) => `<details class="qa"${x.ex}><summary>${x.q}</summary><div class="ans">${x.ah}</div></details>`).join("")}</div>`;
  const ld = JSON.stringify({ "@context": "https://schema.org", "@type": "FAQPage", mainEntity: items.slice(0, 12).map((x) => ({ "@type": "Question", name: x.qt, acceptedAnswer: { "@type": "Answer", text: x.a } })) })
    .replace(/</g, "\\u003c").replace(/>/g, "\\u003e").replace(/&/g, "\\u0026");
  const script = r.sh.opts.editor ? "" : `<script type="application/ld+json">${ld}</script>`;
  if (p.variant === "plain") return `${head(r, p)}${list}${script}`;
  const wa = waFor(r);
  const title = textHtml(c, p.title) || escHtml(L.faq);
  const aside = txt(c, p.aside) || txt(c, p.intro);
  return `<div class="fq"><div class="aside"><h2>${title}</h2>${aside ? `<p>${escHtml(aside)}</p>` : ""}${wa ? `<p>${escHtml(L.faqAsk)}</p><div class="actions"><a class="btn btn-wa" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(L.faqWa)}</span></a></div>` : ""}</div>${list}</div>${script}`;
}

function insurance(r: R, n: Node): string | null {
  const p = P(n);
  const own = arr(p.items).flatMap((it) => {
    const name = txt(r.c, it?.name);
    const logo = isImagePath(it?.logo) ? it.logo as string : null;
    return name || logo ? [{ name, logo, ex: exItem(r, it) }] : [];
  });
  // Ways to pay (valU, InstaPay, cards, cash…): text chips only, never third-party logos, and never the insurers.
  if (p.variant === "payments") {
    // Fix round (critique P0-4): the owner's own list, else the ways to pay ticked in «بيانات الثقة»; never the template's.
    const fromProof = (Array.isArray(r.c.data.proof?.payments) ? r.c.data.proof!.payments! : []).filter((x): x is string => typeof x === "string" && !!x.trim()).map((x) => x.trim().slice(0, 30));
    const names = (own.length ? own.map((x) => x.name) : fromProof).filter(Boolean).slice(0, 8);
    if (!names.length) return null;
    const lbl = txt(r.c, p.label).replace(/[:：]\s*$/, "") || (r.c.lang === "ar" ? "طرق الدفع" : "Ways to pay");
    const exs = own.length ? arr(p.items).filter((it) => txt(r.c, it?.name) || isImagePath(it?.logo)).map((it) => exItem(r, it)) : [];
    return `<div class="pay"><span class="lbl">${icon("wallet")}${escHtml(lbl)}</span><ul>${names.map((x, i) => `<li${exs[i] ?? ""}>${escHtml(x)}</li>`).join("")}</ul></div>`;
  }
  // Spec 026 gaps: a design with no names of its own lists the clinic's insurers (or accreditations) from «بيانات الثقة».
  const items = own.length ? own : payersOf(r.c, p.source === "accreditations" ? "accreditations" : "insurers");
  if (!items.length) return null;
  const li = (x: (typeof items)[number], hidden = false) => `<li${hidden ? ' aria-hidden="true"' : ("ex" in x ? x.ex : "")}>${x.logo ? imgTag(r, x.logo, hidden ? "" : x.name, 240, 96, false, "", 0.15) : ""}${!x.logo && x.name ? `<span>${escHtml(x.name)}</span>` : ""}</li>`;
  if (p.variant === "inline") return `<p class="chips2 ins-inline"><span class="lbl">${escHtml(txt(r.c, p.label).replace(/[:：]\s*$/, "") || s(r).insurers)}:</span>${items.slice(0, 5).map((x) => `<span class="chip"${"ex" in x ? x.ex : ""}>${escHtml(x.name)}</span>`).join("")}${items.length > 5 ? `<span>+${digits(r.c, String(items.length - 5))}</span>` : ""}</p>`;
  if (p.variant === "marquee") return `${head(r, p)}<div class="mq"><ul>${items.map((x) => li(x)).join("")}${items.map((x) => li(x, true)).join("")}</ul></div>`;
  // The grid's own small caption (library C3), e.g. «التأمين اللي بنتعامل معاه», above the names.
  const cap = txt(r.c, p.label).replace(/[:：]\s*$/, "");
  // Fix round 4 (CRITIQUE4 P1-13): the grid's columns follow the count — six names are 3 × 2, eight 4 × 2 — never a
  // full row and an orphan.
  const cnt = items.length;
  const cols = cnt <= 4 ? cnt : ({ 5: 5, 6: 3, 7: 4, 8: 4, 9: 3, 10: 5, 11: 4, 12: 4 } as Record<number, number>)[cnt] ?? 4;
  return `${head(r, p)}${cap ? `<p class="ins-cap">${escHtml(cap)}</p>` : ""}<ul class="ins ins-c${cols}">${items.map((x) => li(x)).join("")}</ul>`;
}

// ------------------------------------------------------------------------------------------------ places
function branchCards(r: R, n: Node, withMap: boolean, openHours: boolean): string | null {
  const c = r.c;
  const L = s(r);
  const cards = c.data.branches.map((b) => {
    const name = dataHtml(c, b.name);
    const addr = dataHtml(c, b.address);
    const ph = phoneShow(b.phone), tel = telUrl(b.phone);
    const rows = hoursRows(b.hours, c);
    const dir = mapUrl(b, c);
    if (!addr && !ph && !rows && !dir) return "";
    const wa = waFor(r);
    const bp = branchPhoto(c, b.id);
    const photo = bp ? `<div class="br-ph">${bp.src ? imgTag(r, bp.src, dataTxt(c, b.name), 1200, 675, false, focalCls(bp.fx, bp.fy), 0.33) : stockImg(r, bp.stock!, dataTxt(c, b.name), false, 0.33, [16, 9])}</div>` : "";
    const hrs = rows ? (openHours ? rows : `<details class="br-hrs"><summary>${icon("clock")}<span><b>${escHtml(L.hours)}</b>${hoursSummary(b.hours, c) ? ` <span class="hs">${escHtml(hoursSummary(b.hours, c))}</span>` : ""}</span>${icon("caret", "ic chev")}</summary>${rows}</details>`) : "";
    const acts = `<div class="acts">${dir ? `<a class="btn btn-o btn-sm" href="${escAttr(dir)}" rel="noopener" target="_blank">${icon("map-pin-line")}<span>${escHtml(c.ui.directions)}</span></a>` : ""}${wa ? `<a class="btn btn-wa btn-sm" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(c.ui.whatsapp)}</span></a>` : ""}</div>`;
    // Fix round 4 (CRITIQUE4): a branch with only its hours (no address, no phone, no photo) is a compact row under
    // the full cards, not a tall card that is mostly empty.
    if (!addr && !ph && !photo) return { thin: true, html: `<li class="br-row">${name ? `<h3>${name}</h3>` : ""}${hrs}${acts}</li>` };
    return { thin: false, html: `<li><article class="br-card${photo ? " has-ph" : ""}">${photo}${name ? `<h3>${name}</h3>` : ""}${addr ? `<p class="line">${icon("pin")}<span>${addr}</span></p>` : ""}` +
      `${ph && tel ? `<p class="line">${icon("phone")}<a href="${escAttr(tel)}" dir="ltr">${escHtml(ph)}</a></p>` : ""}${hrs}${acts}</article></li>` };
  }).filter((x): x is { thin: boolean; html: string } => !!x);
  if (!cards.length) return null;
  const full = cards.filter((x) => !x.thin).map((x) => x.html), thin = cards.filter((x) => x.thin).map((x) => x.html);
  const first = c.data.branches.find((b) => dataTxt(c, b.address));
  // The map is one slim strip under the branches (pin, address, «open the map»), never a large empty box; it loads
  // the real map on tap.
  const map = withMap && first
    ? `<div class="br-map br-map-row">${mapFacade(r, [dataTxt(c, c.data.clinic.name), dataTxt(c, first.address)].filter(Boolean).join(" "), 15, true)}</div>` : "";
  const cardsUl = full.length ? `<ul class="br brn-${Math.min(3, full.length)}">${full.join("")}</ul>` : "";
  const rowsUl = thin.length ? `<ul class="br-rows">${thin.join("")}</ul>` : "";
  return `${head(r, P(n))}<div class="br-all${full.length === 1 ? " br-one" : ""}">${cardsUl}${rowsUl}${map}</div>`;
}

function contact(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  const btns: string[] = [];
  if (p.call !== false && c.tel) btns.push(`<a class="btn btn-p btn-lg" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(c.ui.call)}</span>${c.phone ? ` <span class="ltr">${escHtml(c.phone)}</span>` : ""}</a>`);
  if (p.directions !== false) {
    const br = c.data.branches.find((b) => mapUrl(b, c));
    const url = br ? mapUrl(br, c) : null;
    if (url) btns.push(`<a class="btn btn-o btn-lg" href="${escAttr(url)}" rel="noopener" target="_blank">${icon("pin")}<span>${escHtml(c.ui.directions)}</span></a>`);
  }
  if (!btns.length) return null;
  const t = textHtml(c, p.title);
  return `<div class="band">${t ? `<h2>${t}</h2>` : ""}<div class="actions">${btns.join("")}</div></div>`;
}

function whatsapp(r: R, n: Node): string | null {
  const p = P(n);
  const c = r.c;
  if (!c.whatsapp) return null;
  const pre = txt(c, p.text);
  const url = waUrl(c.whatsapp, [pre, c.pageCode ?? ""].filter(Boolean).join(" ") || undefined);
  if (!url) return null;
  const t = textHtml(c, p.title);
  return `<div class="band wa">${t ? `<h2>${t}</h2>` : ""}<div class="actions"><a class="btn btn-wa btn-lg" href="${escAttr(url)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(txt(c, p.label) || c.ui.whatsapp)}</span></a></div></div>`;
}

function specialties(r: R, n: Node): string | null {
  const seen = new Map<string, string>();
  for (const row of [...r.c.data.services, ...r.c.data.doctors]) {
    const k = dataTxt(r.c, row.specialty);
    if (k && !seen.has(k)) seen.set(k, dataHtml(r.c, row.specialty));
  }
  if (!seen.size) return null;
  return `${head(r, P(n))}<ul class="chips2">${[...seen.values()].slice(0, 40).map((h) => `<li><span>${h}</span></li>`).join("")}</ul>`;
}

// ------------------------------------------------------------------------------------------------ site chrome
/** The site header: utility bar, brand, menu, phone, WhatsApp, the one filled button, and the phone menu sheet. */
export function headerHtml(r: R, p: Record<string, unknown>, navIn: { href: string; label: string }[]): string {
  const c = r.c;
  const L = s(r);
  const clinic = dataTxt(c, c.data.clinic.name);
  const logo = safeImage(c.data.clinic.logo_url);
  const ini = monogram(clinic);
  const sub = txt(c, p.sub);
  // Fix round P0-1: the name is never cut; it wraps to two lines. Under 640 px the owner's short name (Settings) is
  // shown instead when set, and the monogram square is dropped (CSS) so the name has the room.
  const short = txt(c, p.short_name).trim().slice(0, 24) || ((r.sh.site.settings as { short_name?: string } | undefined)?.short_name ?? "");
  const nameHtml = short && short !== clinic && c.lang === r.sh.site.default_lang
    ? `<span class="brand-name has-short"><span class="bn-full">${escHtml(clinic)}</span><span class="bn-short" aria-hidden="true">${escHtml(short)}</span></span>`
    : `<span class="brand-name">${escHtml(clinic)}</span>`;
  const brand = p.logo === false ? "" : `<a class="brand${logo ? " has-logo" : ""}" href="${escAttr(c.href(""))}">${logo ? `<img src="${escAttr(logo)}" alt="" width="40" height="40">` : ini ? `<span class="mk" aria-hidden="true">${escHtml(ini)}</span>` : ""}` +
    `${nameHtml}${sub ? `<span class="brand-sub" lang="en" dir="ltr">${escHtml(sub)}</span>` : ""}</a>`;
  const nav = navIn.slice(0, 6);
  // Fix round 2 (P2-12): the link of the page being shown carries aria-current (CSS draws a 1 px underline).
  const here = r.notFound ? null : c.href(r.page.slug);
  const navLinks = nav.map((x) => `<a href="${escAttr(x.href)}"${here && x.href === here && r.page.slug ? ' aria-current="page"' : ""}>${escHtml(x.label)}</a>`).join("");
  const others = p.langs === false ? [] : c.langs.filter((l) => l.code !== c.lang);
  const switcher = others.length ? `<nav class="langs" aria-label="${escAttr(c.ui.language)}">${others.map((l) => `<a href="${escAttr(c.href(r.notFound ? "" : r.page.slug, l.code))}" hreflang="${escAttr(l.code)}" lang="${escAttr(l.code)}" dir="${l.dir}">${escHtml(l.name)}</a>`).join("")}</nav>` : "";
  const tel = p.call !== false && c.tel && c.phone ? `<a class="top-tel" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(c.phone)}</span></a>` : "";
  const wa = p.whatsapp !== false ? waFor(r) : null;
  const waBtn = wa ? `<a class="btn btn-wa btn-sm" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(c.ui.whatsapp)}</span></a>` : "";
  const ctaLabel = txt(c, p.cta);
  // Under 640 px the header CTA is its icon alone (the label stays for screen readers: .hd-cta span is visually hidden).
  const cta = ctaLabel ? buttonHtml(r, { label: p.cta, link: p.cta_link ?? "@book", size: "sm" }).replace('class="btn ', 'class="hd-cta btn ') : "";
  const sheetBtns = [cta.replace("hd-cta ", "").replace("btn-sm", "btn-lg btn-block"), wa ? `<a class="btn btn-wa btn-lg btn-block" href="${escAttr(wa)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(c.ui.whatsapp)}</span></a>` : "",
    c.tel && c.phone ? `<a class="btn btn-o btn-lg btn-block" href="${escAttr(c.tel)}">${icon("phone")}<span class="ltr">${escHtml(c.phone)}</span></a>` : ""].join("");
  const branches = c.data.branches.map((b) => dataTxt(c, b.name)).filter(Boolean).slice(0, 4).join(" · ");
  // No links (a minimal-chrome landing): no menu button at all; the language switch stays in the bar on every width and
  // the phone dock carries call / WhatsApp / book.
  const menu = nav.length ? `<details class="menu"><summary aria-label="${escAttr(c.ui.menu)}">${icon("menu")}</summary><div class="sheet"><div class="sheet-top">${brand}` +
    `<span class="close" aria-hidden="true">${icon("close")}</span></div>${nav.length ? `<nav aria-label="${escAttr(c.ui.menu)}">${navLinks}</nav>` : ""}<div class="sheet-end">${branches ? `<p class="sheet-info">${escHtml(branches)}</p>` : ""}${sheetBtns}${switcher}</div></div></details>` : "";
  const util = p.util === true ? (() => {
    const parts = [branches ? `<span>${icon("pin")}${escHtml(branches)}</span>` : ""].filter(Boolean).join("");
    const end = [c.tel && c.phone ? `<a href="${escAttr(c.tel)}">${icon("phone")}<span class="ltr">${escHtml(c.phone)}</span></a>` : "", others.length ? switcher : ""].join("");
    return parts || end ? `<div class="util"><div class="wrap">${parts}<div class="end">${end}</div></div></div>` : "";
  })() : "";
  const variant = p.variant === "overlay" ? " hd-overlay" : p.variant === "centered" ? " hd-centered" : "";
  return `<div class="hd${variant}">${util}<header class="top${nav.length ? " has-nav" : " no-menu"}"><div class="wrap top-in">${brand}${nav.length ? `<nav class="nav" aria-label="${escAttr(c.ui.menu)}">${navLinks}</nav>` : ""}` +
    `<div class="top-end">${tel}${p.util === true ? "" : switcher}${waBtn}${cta}${menu}</div></div></header></div>`;
}

/**
 * Footer hours: one branch (or every branch on the same hours) → the week; two → each branch's main line; more than
 * two → the first branch's main line and a link to the page that lists the branches (each branch's line without one).
 */
function footerHours(c: R["c"]): string {
  const bs = c.data.branches.filter((b) => hoursSummary(b.hours, c));
  if (!bs.length) return "";
  const same = bs.every((b) => JSON.stringify(b.hours) === JSON.stringify(bs[0].hours));
  if (bs.length === 1 || same) return hoursRows(bs[0].hours, c);
  const line = (b: (typeof bs)[number]) => `<li class="ft-h"><b>${dataHtml(c, b.name)}</b><span>${escHtml(hoursSummary(b.hours, c))}</span></li>`;
  if (bs.length <= 2) return `<ul class="ft-hrs">${bs.map(line).join("")}</ul>`;
  const pg = (c.pages as unknown as { slug: string }[]).find((x) => x.slug !== c.page.slug && JSON.stringify(x).includes('"type":"branches"'));
  if (!pg) return `<ul class="ft-hrs">${bs.slice(0, 4).map(line).join("")}</ul>`;
  const all = c.lang === "ar" ? "مواعيد كل الفروع ←" : "Every branch's hours →";
  return `<ul class="ft-hrs">${line(bs[0])}<li><a href="${escAttr(c.href(pg.slug))}">${escHtml(all)}</a></li></ul>`;
}

/** The site footer: wordmark, positioning, hotline; services, branches, hours, social; legal line. Phone: accordions. */
function footer(r: R, n: Node): string {
  const p = P(n);
  const c = r.c;
  const L = s(r);
  const name = dataHtml(c, c.data.clinic.name);
  const pos = txt(c, p.text);
  const links: string[] = [];
  if (c.pages.some((x) => x.slug === "privacy") && c.page.slug !== "privacy") links.push(`<a href="${escAttr(c.href("privacy"))}">${escHtml(c.ui.privacy)}</a>`);
  for (const it of arr(p.links)) {
    const to = linkOf(r, it?.link);
    const l = txt(c, it?.label);
    if (to && l) links.push(`<a href="${escAttr(to.href)}"${to.ext ? ' rel="noopener" target="_blank"' : ""}>${escHtml(l)}</a>`);
  }
  links.push(`<a href="${escAttr(c.report)}" rel="nofollow noopener" target="_blank">${escHtml(c.ui.report)}</a>`);
  const soc = arr(p.social).flatMap((it) => {
    const l = linkOf(r, it?.url);
    const net = typeof it?.network === "string" ? it.network : "";
    return l?.ext && icon(net) ? [`<a href="${escAttr(l.href)}" rel="noopener" target="_blank" aria-label="${escAttr(net)}">${icon(net)}</a>`] : [];
  });
  const col = (title: string, body: string) => body ? `<details class="ft-col" open><summary>${escHtml(title)}</summary>${body}</details>` : "";
  const svc = c.data.services.slice(0, 6).map((x) => dataHtml(c, x.name)).filter(Boolean);
  const br = c.data.branches.map((b) => {
    const nm = dataHtml(c, b.name);
    const ph = phoneShow(b.phone), tel = telUrl(b.phone);
    return nm ? `<li>${nm}${ph && tel ? `<br><a href="${escAttr(tel)}" dir="ltr">${escHtml(ph)}</a>` : ""}</li>` : "";
  }).filter(Boolean);
  const hrs = p.hours !== false ? footerHours(c) : "";
  const hot = c.tel && c.phone ? `<a class="hot" href="${escAttr(c.tel)}">${escHtml(c.phone)}</a>` : "";
  return `<footer class="ft${p.variant === "sunken" ? " ft-sunken" : ""}"><div class="wrap"><div class="ft-top"><div>${name ? `<p class="wm">${name}</p>` : ""}${pos ? `<p class="pos">${escHtml(pos)}</p>` : ""}${hot}${soc.length ? `<div class="soc">${soc.join("")}</div>` : ""}</div>` +
    col(L.services, svc.length ? `<ul>${svc.map((x) => `<li>${x}</li>`).join("")}</ul>` : "") + col(L.branches, br.length ? `<ul>${br.join("")}</ul>` : "") + col(L.hours, hrs) +
    `</div><div class="ft-bot"><span>© ${name}</span><nav class="foot-links">${links.join("")}</nav></div></div></footer>`;
}

export const WIDGETS3: Record<string, W> = {
  services, doctors, doctor, booking, form, offer, testimonials, before_after: beforeAfter, stats, faq, insurance, specialties, contact, whatsapp,
  branches: (r, n) => branchCards(r, n, P(n).map !== false, false),
  hours: (r, n) => branchCards(r, n, false, true),
  footer: (r, n) => footer(r, n),
  gallery: (r, n) => RENDERERS.gallery(v1(n, "gallery"), r.c, n.id),
};
