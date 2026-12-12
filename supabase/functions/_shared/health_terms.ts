// Health terms (specs/024 FR-044, SC-011; Meta's health-and-wellness data-source restrictions). One list for the
// renderer (pages whose slug holds a term never load the pixel), the sender (an outgoing Meta event holding a term is
// dropped, never sent) and SQL (`_site_health_word`, same words). Latin words match as whole words (letters around
// them break the match), Arabic ones anywhere in the text. Plain data, no imports: the Worker and Deno both use it.

export const HEALTH_TERMS_LATIN: readonly string[] = [
  "dental", "dentist", "dentistry", "teeth", "tooth", "whitening", "implant", "implants", "braces", "orthodontic",
  "orthodontics", "veneers", "botox", "filler", "fillers", "laser", "derma", "dermatology", "skin", "acne", "hair",
  "transplant", "weight", "obesity", "slimming", "diet", "liposuction", "lipo", "surgery", "surgical", "cosmetic",
  "plastic", "ivf", "fertility", "pregnancy", "pregnant", "ultrasound", "diabetes", "cancer", "tumor", "heart",
  "cardio", "cardiology", "kidney", "liver", "eye", "eyes", "lasik", "cataract", "hearing", "therapy", "physio",
  "physiotherapy", "psychiatry", "psychology", "depression", "anxiety", "mental", "addiction", "rehab", "hiv",
  "hepatitis", "vaccine", "pediatric", "pediatrics", "gynecology", "gyn", "urology", "erectile", "orthopedic", "spine",
  "pain", "migraine", "allergy", "asthma", "nutrition", "treatment", "diagnosis", "disease", "doctor", "dr", "asnan",
  "tabyeed", "takweem",
];

export const HEALTH_TERMS_ARABIC: readonly string[] = [
  "\u0623\u0633\u0646\u0627\u0646", "\u0627\u0633\u0646\u0627\u0646", "\u062a\u0628\u064a\u064a\u0636", "\u062a\u0642\u0648\u064a\u0645", "\u0632\u0631\u0627\u0639\u0629", "\u062c\u0644\u062f\u064a\u0629", "\u0644\u064a\u0632\u0631", "\u062a\u062e\u0633\u064a\u0633", "\u0633\u0645\u0646\u0629", "\u0631\u062c\u064a\u0645", "\u0628\u0648\u062a\u0648\u0643\u0633", "\u0641\u064a\u0644\u0631", "\u062c\u0631\u0627\u062d\u0629",
  "\u0639\u0645\u0644\u064a\u0629", "\u062a\u062c\u0645\u064a\u0644", "\u062d\u0645\u0644", "\u0648\u0644\u0627\u062f\u0629", "\u0646\u0633\u0627\u0621", "\u0623\u0637\u0641\u0627\u0644", "\u0627\u0637\u0641\u0627\u0644", "\u0639\u064a\u0648\u0646", "\u0642\u0644\u0628", "\u0633\u0643\u0631", "\u0643\u0644\u0649", "\u0643\u0628\u062f", "\u0639\u0644\u0627\u062c", "\u062a\u0634\u062e\u064a\u0635",
  "\u0645\u0631\u0636", "\u062f\u0643\u062a\u0648\u0631", "\u0637\u0628\u064a\u0628", "\u0646\u0641\u0633\u064a", "\u0625\u062f\u0645\u0627\u0646", "\u0627\u062f\u0645\u0627\u0646",
];

const LATIN = new RegExp(`(^|[^a-z])(${HEALTH_TERMS_LATIN.join("|")})($|[^a-z])`);

/** The first health term in a text, or null. */
export function healthWord(text: unknown): string | null {
  if (typeof text !== "string" || text === "") return null;
  const v = text.toLowerCase();
  const m = LATIN.exec(v);
  if (m) return m[2];
  for (const w of HEALTH_TERMS_ARABIC) if (v.includes(w)) return w;
  return null;
}

/** The first health term anywhere in a JSON value (keys and string values), or null. Hashes never match. */
export function healthWordIn(value: unknown): string | null {
  if (typeof value === "string") return healthWord(value);
  if (Array.isArray(value)) {
    for (const x of value) {
      const w = healthWordIn(x);
      if (w) return w;
    }
    return null;
  }
  if (value && typeof value === "object") {
    for (const [k, x] of Object.entries(value as Record<string, unknown>)) {
      const w = healthWord(k) ?? healthWordIn(x);
      if (w) return w;
    }
  }
  return null;
}
