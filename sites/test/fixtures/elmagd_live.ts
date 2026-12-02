// The Elmagd site's real v1 drafts as stored in `site_pages` on 2026-12-02 (fake clinic data): the `general`
// template's sections with what the owner changed in the editor — an offer on top, a second hero, a contact band after
// it, and the request form (s7) where the template now has booking. Ids, order and contents are those of the database
// rows; the template sections were identical to the stored ones (checked with a JSON diff on 2026-12-02).
import type { Page, Section } from "../../src/types.ts";
import { TEMPLATES_V1 } from "../../src/templates/index.ts";

const t = TEMPLATES_V1.general.pages;
const home = t.find((p) => p.slug === "")!;
const by = (id: string) => structuredClone((home.draft as { sections: Section[] }).sections.find((s) => s.id === id)!);

export const LIVE_PAGES: Page[] = [
  {
    slug: "", kind: "home", title: { ar: "الرئيسية", en: "Home" },
    draft: {
      v: 1,
      sections: [
        { id: "s3wxd54wf3", type: "offer", version: 1, content: { body: { ar: "تفاصيل العرض", en: "Offer details" }, title: { ar: "عرض خاص", en: "Special offer" } } },
        by("s1"),
        { id: "s4cjd91hqh", type: "hero", version: 1, content: { title: { ar: "{clinic}", en: "{clinic}" }, button: "form" } },
        { id: "s15113e91l", type: "contact", version: 1, content: { call: true, directions: true } },
        by("s2"), by("s3"), by("s4"), by("s5"), by("s6"),
        { id: "s7", type: "form", version: 1, content: {
          intro: { ar: "اكتب اسمك ورقمك، وسنتصل بك لتأكيد الموعد.", en: "Leave your name and number and we will call you to confirm." },
          title: { ar: "اطلب موعدًا", en: "Request a visit" }, button: { ar: "إرسال الطلب", en: "Send request" },
          ask_day: true, consent: "consent.v1", ask_doctor: true, ask_service: true,
        } },
        by("s8"), by("s9"),
      ],
    },
  },
  structuredClone(t.find((p) => p.slug === "privacy")!),
];
