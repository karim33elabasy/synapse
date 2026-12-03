// Atelier · list_ruled (art-direction § 4.3): a sticky intro column (section number, title, intro, a 3:2 side photo)
// beside the services as ruled rows — serif number, name in the display face, one line, «يبدأ من» price, arrow circle.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, photo, row, sec, T } from "../dsl.ts";
import { vh, vphoto } from "../clinical/_vert.ts";

export const services: Design = {
  key: "atelier_services_list_ruled",
  theme: "atelier",
  category: "services",
  pattern: "list_ruled",
  name: T("الخدمات في قائمة بخطوط رفيعة", "Services as a ruled list"),
  tags: ["خدمات", "أسعار", "قائمة", "services", "prices", "ruled", "list"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("الخدمات", "Services", 1),
        vh("h2", ["كل اللي محتاجه، تحت سقف واحد.", "Everything you need, under one roof."], { dental: ["كل اللي ابتسامتك محتاجاه، تحت سقف واحد.", "Everything your smile needs, under one roof."], derma: ["كل اللي بشرتك محتاجاه، تحت سقف واحد.", "Everything your skin needs, under one roof."] }),
        p("الخدمات وأسعار البداية اللي العيادة نشرتها، والسعر النهائي بعد الكشف.", "The services and the starting prices the clinic publishes; the final price after the check-up."),
        vphoto(photo("uaD-0u_DwQw", { ar: "3:2", mask: "round" }), { dental: "EyOml1yugrM", derma: "hCNMZ0F9XtE" }),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([el("services", { variant: "list_ruled", limit: 6, installments: T("تقسيط", "Instalments") })]),
      // Fix round 4 (CRITIQUE4 P1-17): below 1024 the intro sits above the ledger (one column), so the service names
      // keep their line at 768.
    ], d({ gap: 11 }, { stack: true, gap: 7 }, { gap: 7 })),
  ]),
};
