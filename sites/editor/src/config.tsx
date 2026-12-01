// Puck configuration generated from the section library (sites/src/schema.ts LIBRARY): one component per section
// type, fields from the schema (no free HTML / CSS / JS anywhere), and a render that is the published renderer's own
// HTML for that section (previewSections), so the canvas shows what visitors will get.

import { FieldLabel } from "@measured/puck";
import type { ReactNode } from "react";
import { useMemo } from "react";
import { DEFAULT_CONSENT, LIBRARY, previewSections } from "../../src/index.ts";
import type { Field, Page, Section } from "../../src/index.ts";
import { fromPuck } from "./convert.ts";
import { BoolToggle, ConsentRefPicker, ConsentSelect, ConsentToggle, DateInput, EnumSelect, I18nInput, ImagePicker, ItemsPicker, LayoutSettings, PersonInput } from "./fields.tsx";
import { FIELD_LABELS, SECTION_LABELS, STRINGS } from "./i18n.ts";
import type { UiLang } from "./i18n.ts";
import { currentPage, getState, useStore } from "./store.ts";

/** Starting content of a section dragged in from the library. */
export const DEFAULTS: Record<string, Record<string, unknown>> = {
  hero: { title: { ar: "{clinic}", en: "{clinic}" }, button: "form" },
  text: { title: { ar: "عنوان", en: "Title" }, body: { ar: "اكتب هنا…", en: "Write here…" } },
  services: { title: { ar: "خدماتنا", en: "Our services" }, items: "all", group_by_specialty: false },
  doctors: { title: { ar: "أطباؤنا", en: "Our doctors" }, items: "all" },
  hours: { title: { ar: "المواعيد والعنوان", en: "Hours and address" }, show_map_link: true },
  offer: { title: { ar: "عرض خاص", en: "Special offer" }, body: { ar: "تفاصيل العرض", en: "Offer details" } },
  faq: { title: { ar: "أسئلة شائعة", en: "Common questions" }, items: [] },
  form: { title: { ar: "اطلب موعدًا", en: "Request a visit" }, ask_doctor: true, ask_service: true, ask_day: true, consent: DEFAULT_CONSENT },
  whatsapp: { label: { ar: "راسلنا على واتساب", en: "Message us on WhatsApp" } },
  contact: { call: true, directions: true },
  footer: { text: { ar: "{clinic}", en: "{clinic}" } },
  gallery: { title: { ar: "من العيادة", en: "At the clinic" }, images: [] },
  booking: { title: { ar: "احجز موعدك", en: "Book a visit" }, items: "all", consent: DEFAULT_CONSENT },
  testimonials: { title: { ar: "قالوا عنا", en: "What patients say" }, items: [] },
  before_after: { title: { ar: "قبل وبعد", en: "Before and after" }, pairs: [] },
};

const label = (k: string, ui: UiLang) => FIELD_LABELS[k]?.[ui] ?? k;

/** Puck shows no label for custom fields: every field of ours carries its own (in the editor's language). */
const labelled = (l: string, el: (p: never) => ReactNode) => (p: never) => <FieldLabel label={l} el="div">{el(p)}</FieldLabel>;

function puckField(type: string, key: string, f: Field, ui: UiLang): Record<string, unknown> {
  const l = label(key, ui);
  switch (f.k) {
    case "text":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <I18nInput {...(p as object as Parameters<typeof I18nInput>[0])} max={f.max} multiline={f.multiline} />) };
    case "person":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <PersonInput {...(p as object as Parameters<typeof PersonInput>[0])} max={f.max} />) };
    case "consent_ref":
      return { type: "custom", label: label("consent_ref", ui), render: labelled(label("consent_ref", ui), (p: never) => <ConsentRefPicker {...(p as object as Parameters<typeof ConsentRefPicker>[0])} />) };
    case "bool":
      if (key === "consented") return { type: "custom", label: l, render: labelled(l, (p: never) => <ConsentToggle {...(p as object as Parameters<typeof ConsentToggle>[0])} />) };
      return { type: "custom", label: l, render: labelled(l, (p: never) => <BoolToggle {...(p as object as Parameters<typeof BoolToggle>[0])} />) };
    case "enum":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <EnumSelect {...(p as object as Parameters<typeof EnumSelect>[0])} values={f.values} />) };
    case "items":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <ItemsPicker {...(p as object as Parameters<typeof ItemsPicker>[0])} source={type === "services" ? "services" : "doctors"} />) };
    case "date":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <DateInput {...(p as object as Parameters<typeof DateInput>[0])} />) };
    case "consent":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <ConsentSelect {...(p as object as Parameters<typeof ConsentSelect>[0])} />) };
    case "image":
      return { type: "custom", label: l, render: labelled(l, (p: never) => <ImagePicker {...(p as object as Parameters<typeof ImagePicker>[0])} />) };
    case "list": {
      const arrayFields: Record<string, unknown> = {};
      for (const [k, sub] of Object.entries(f.of)) arrayFields[k] = puckField(type, k, sub, ui);
      const first = Object.keys(f.of)[0];
      return {
        type: "array", label: l, max: f.max, arrayFields, defaultItemProps: key === "items" && type === "testimonials" ? { consented: false } : {},
        getItemSummary: (item: Record<string, unknown>, i?: number) => {
          const v = item?.[first];
          const s = v && typeof v === "object" ? Object.values(v as Record<string, string>)[0] : typeof v === "string" ? v.split("/").pop() : "";
          return (s || `#${(i ?? 0) + 1}`).slice(0, 40);
        },
      };
    }
  }
}

// ------------------------------------------------------------------------------------------------ canvas render
const cache = new Map<string, string | null>();

function SectionView({ type, props }: { type: string; props: Record<string, unknown> }) {
  const bundle = useStore((s) => s.bundle);
  const lang = useStore((s) => s.lang);
  const pageId = useStore((s) => s.pageId);
  const ui = useStore((s) => s.ui);
  const html = useMemo(() => {
    if (!bundle) return null;
    const draft = fromPuck({ root: { props: {} }, content: [{ type, props: props as never }] });
    const sec: Section | undefined = draft.sections[0];
    if (!sec) return null;
    const page = currentPage() ?? bundle.pages[0];
    const key = JSON.stringify([sec, lang, page?.slug, bundle.site.theme, bundle.site.extra_langs]);
    if (cache.has(key)) return cache.get(key)!;
    const one: Page = { slug: page.slug, kind: page.kind, title: page.title, draft: { v: 1, sections: [sec] } };
    const pages = bundle.pages.map((p) => (p.id === page.id ? one : { slug: p.slug, kind: p.kind, title: p.title, draft: p.draft }));
    let out: string | null = null;
    try {
      out = previewSections(bundle.site, pages, bundle.data, page.slug, lang, {
        languages: bundle.languages, pageCodes: bundle.page_codes, rootDomain: bundle.site.root_domain,
      }).sections[0]?.html ?? null;
    } catch {
      out = null;
    }
    if (cache.size > 400) cache.clear();
    cache.set(key, out);
    return out;
  }, [bundle, lang, pageId, type, props]);
  if (!html) return <div className="ed-empty-sec">{SECTION_LABELS[type]?.[ui] ?? type}: {STRINGS[ui].noData}</div>;
  // The renderer escapes every text (SEC-016); this HTML is the published page's own markup.
  return <div className="ed-sec" dangerouslySetInnerHTML={{ __html: html }} />;
}

export function buildConfig(ui: UiLang) {
  const components: Record<string, unknown> = {};
  // No categories: the panel has its own heading, and Puck lists the components in this order.
  const order = ["hero", "text", "services", "doctors", "hours", "offer", "faq", "gallery", "testimonials", "before_after", "booking", "form", "whatsapp", "contact", "footer"];
  const types = [...order.filter((t) => Object.hasOwn(LIBRARY, t)), ...Object.keys(LIBRARY).filter((t) => !order.includes(t))];
  for (const type of types) {
    const spec = LIBRARY[type];
    const fields: Record<string, unknown> = {};
    for (const [k, f] of Object.entries(spec.fields)) fields[k] = puckField(type, k, f, ui);
    fields.layout = { type: "custom", label: label("layout", ui), render: labelled(label("layout", ui), (p: never) => <LayoutSettings {...(p as object as Parameters<typeof LayoutSettings>[0])} />) };
    components[type] = {
      label: SECTION_LABELS[type]?.[ui] ?? type,
      fields,
      defaultProps: { ...(DEFAULTS[type] ?? {}), layout: {} },
      render: ({ puck: _p, id: _id, ...props }: Record<string, unknown>) => <SectionView type={type} props={{ ...props, id: _id }} />,
    };
  }
  return {
    components,
    root: { fields: {}, render: ({ children }: { children: unknown }) => <>{children}</> },
  };
}

export const siteDefaultLang = () => getState().bundle?.site.default_lang ?? "ar";
