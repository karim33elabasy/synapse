// The clinic's / doctor's monogram (fix round, critique P1-8, P1-1): the first meaningful letter of a name — never the
// alif of «ال» or the first letter of «مركز», «عيادة», «د.» — and «ه» written in its initial form «هـ», which never
// reads as the digit «٥».

const LEAD = /^(?:(?:مركز|مراكز|عيادة|عياده|عيادات|مجمع|مجمّع|مستشفى|مستوصف|بوليكلينك|د\s*\.|دكتور|دكتورة|الدكتور|الدكتورة|أ\s*\.\s*د\s*\.|Dr\.?|Prof\.?|Clinic|Clinics|Center|Centre|The)\s+)+/i;
const LATIN_LEAD = /^(?:al|el)[-\s]+/i;

/** The first meaningful letter of a name (upper case for Latin), or "". */
export function monogram(name: string): string {
  let n = name.replace(/[«»"'()]/g, " ").replace(/\s+/g, " ").trim();
  n = n.replace(LEAD, "").trim();
  // «المجد» → «مجد»; «الـندى» → «ندى» (the article is not the name).
  n = n.replace(/^ال(?=[ء-ي]{2,})/, "").replace(/^ـ+/, "");
  n = n.replace(LATIN_LEAD, "");
  const first = [...n].find((ch) => /[\p{L}\p{N}]/u.test(ch)) ?? "";
  if (first === "ه") return "هـ";
  return first.toUpperCase();
}
