// Noir · a cinematic photo band (art-direction § 2.9 «one photo or statement band per page»): a wide 21:9 monochrome
// photograph with grain (fix round: people, not an abstract still — a treatment in progress; a dental room for dental) that breaks the card rhythm, with one quiet caps
// caption under it at the start. Phone: 4:5.
import type { Design } from "../types.ts";
import { col, d, eyebrow, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";
import { byV, vh, vp, vphoto, vt } from "../clinical/_vert.ts";

export const contentLight: Design = {
  key: "noir_content_light",
  theme: "noir",
  category: "content",
  pattern: "photo_band",
  name: T("شريط صورة سينمائية", "Cinematic photo band"),
  tags: ["صورة", "شريط", "فاصل", "photo", "band", "divider", "cinematic"],
  vertical: null,
  section: sec({ anchor: "studio", width: "wide" }, d({ pad: "tight" }), [
    row("1", [col([vphoto(pic("HtXyytr9304", { ar: "21:9", mask: "round", treat: "mono", plate: "grain", phoneAr: "4:5", cls: ["grain"] }), { dental: "EyOml1yugrM" })])]),
    row("1", [col([eyebrow("العيادة · {branch}", "The studio · {branch}")])], d({ mt: 5 })),
  ]),
};
