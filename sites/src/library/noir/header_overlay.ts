// Noir · site header over the cinematic hero (art-direction § 4.1 `overlay`): transparent over the photo, the light
// wordmark at the start, quiet links, the phone, WhatsApp and the one champagne «احجز استشارة»; solid once scrolled.
import type { Design } from "../types.ts";
import { header, T } from "../dsl.ts";

export const headerOverlay: Design = {
  key: "noir_header_overlay",
  theme: "noir",
  category: "header",
  pattern: "overlay",
  name: T("هيدر شفاف فوق الصورة", "Transparent header over the hero"),
  tags: ["هيدر", "قائمة", "شفاف", "header", "menu", "overlay"],
  vertical: null,
  section: header({ variant: "overlay", cta: T("احجز استشارة", "Book a consultation") }),
};
