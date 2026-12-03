// Extracts the Phosphor icons the renderer uses (MIT) into sites/src/icons_ph.ts: inner SVG markup per weight.
import fs from "node:fs";
const [assets, out] = process.argv.slice(2);
const MAP = {
  phone: "phone", whatsapp: "whatsapp-logo", pin: "map-pin", clock: "clock", check: "check", menu: "list", globe: "globe-simple",
  calendar: "calendar-blank", tooth: "tooth", plus: "plus", star: "star", user: "user", heart: "heart", shield: "shield-check",
  smile: "smiley", sparkle: "sparkle", award: "medal", stethoscope: "stethoscope", baby: "baby", eye: "eye", bone: "bone",
  pill: "pill", syringe: "syringe", chat: "chat-circle", mail: "envelope-simple", play: "play", quote: "quotes", users: "users",
  map: "map-trifold", car: "car", wallet: "wallet", card: "credit-card", info: "info", leaf: "leaf", home: "house", bolt: "lightning",
  thumb: "thumbs-up", facebook: "facebook-logo", instagram: "instagram-logo", tiktok: "tiktok-logo", youtube: "youtube-logo",
  x: "x-logo", linkedin: "linkedin-logo", snapchat: "snapchat-logo", arrow: "arrow-right",
  // design language additions (spec 026)
  "seal-check": "seal-check", "calendar-check": "calendar-check", translate: "translate", "first-aid": "first-aid", drop: "drop",
  walk: "person-simple-walk", "arrow-up-left": "arrow-up-left", close: "x", caret: "caret-down", "arrow-left": "arrow-left",
  "magic-wand": "magic-wand", "star-fill": "star", "check-circle": "check-circle", "map-pin-line": "map-pin-line", "hand-heart": "hand-heart",
  "clock-countdown": "clock-countdown", "currency": "money", "phone-call": "phone-call", "chat-dots": "chats-circle",
};
const W = ["light", "regular", "duotone", "bold", "fill"];
const lines = [];
for (const [k, ph] of Object.entries(MAP)) {
  const per = {};
  for (const w of W) {
    const f = `${assets}/${w}/${ph}${w === "regular" ? "" : "-" + w}.svg`;
    let s = fs.readFileSync(f, "utf8").trim();
    s = s.replace(/^<svg[^>]*>/, "").replace(/<\/svg>$/, "").replace(/\s+/g, " ").replace(/(\d)\.(\d{2})\d+/g, "$1.$2");
    per[w] = s;
  }
  // `star-fill` is the filled star at every weight (rating stars).
  if (k === "star-fill") for (const w of W) per[w] = per.fill;
  delete per.fill;
  lines.push(`  ${JSON.stringify(k)}: ${JSON.stringify(per)},`);
}
fs.writeFileSync(out, `// @generated from @phosphor-icons/core 2.1.1 (MIT, https://phosphoricons.com) by the icon build step
// (specs/026: icons inlined as SVG per use, one weight per theme). Inner SVG markup (viewBox 0 0 256 256) per weight.
// Do not edit by hand.
export const PH_WEIGHTS = ["light", "regular", "duotone", "bold"] as const;
export type PhWeight = (typeof PH_WEIGHTS)[number];
export const PH: Record<string, Record<PhWeight, string>> = {
${lines.join("\n")}
};
`);
console.log(Object.keys(MAP).length, "icons", fs.statSync(out).size, "bytes");
