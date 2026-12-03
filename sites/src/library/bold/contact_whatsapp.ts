// Bold · contact (art-direction § 4.12 + § 4.16): WhatsApp first — pick the treatment and continue on WhatsApp with
// the message prefilled; the call and directions band at the end; then the branch cards (district, address, phone,
// hours, directions, WhatsApp). The last section before the footer of a landing page.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";

export const contactWhatsapp: Design = {
  key: "bold_contact_whatsapp",
  theme: "bold",
  category: "contact",
  pattern: "cards",
  name: T("واتساب والفروع", "WhatsApp and branches"),
  tags: ["تواصل", "واتساب", "فروع", "اتصال", "contact", "whatsapp", "branches", "call"],
  vertical: null,
  section: sec({ anchor: "contact", menu: T("تواصل", "Contact"), surface: "sunken" }, d({ pad: "normal" }), [
    row("7-5", [
      col([
        eyebrow("تواصل", "Contact"),
        h("h2", "ابعت {accent:واتساب}، وإحنا نحجزلك.", "Message us on {accent:WhatsApp}, we book for you."),
        el("text", { text: T("اختار العلاج والرسالة بتتكتب لوحدها. بنرد في مواعيد العمل.", "Pick the treatment and the message writes itself. We reply during opening hours.") }, d({ maxw: 520 })),
      ], d({ gap: 5 })),
      col([el("contact", { title: T("أو كلّمنا على طول", "Or call us now") })], d({ valign: "end" })),
    ], d({ valign: "end", gap: 9 }, undefined, { gap: 5 })),
    row("1", [col([el("form", { variant: "whatsapp_handoff", title: T("اختار العلاج", "Pick the treatment") })])]),
    row("1", [col([el("branches", { map: false })])]),
  ]),
};
