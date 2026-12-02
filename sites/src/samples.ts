// Platform sample pictures (spec 025 library refresh): abstract, neutral illustrations (no people, no brands) that
// library designs use until the owner picks their own picture, so a design looks finished in its thumbnail and when
// first inserted. Platform files in R2 `platform/samples/<name>.webp` (not in any clinic's quota), served by the
// Worker at `/_lib/samples/<name>.webp` on every site host. The editor marks them «بدّل الصورة دي» on the canvas and
// «checks before publish» warns while one is still on a page. Sources: `samples/*.svg` (`samples/build.mjs`).

import type { I18n } from "./types.ts";

export const SAMPLE_PATH = /^\/_lib\/samples\/([a-z0-9_]{2,40})\.webp$/;

/** Each sample: its pixel size (the WebP file) and a neutral description (alt text when inserted). */
export const SAMPLES: Record<string, { w: number; h: number; alt: I18n }> = {
  clinic_room: { w: 1600, h: 1000, alt: { ar: "رسم توضيحي لغرفة كشف هادية", en: "Illustration of a calm examination room" } },
  reception: { w: 1200, h: 1500, alt: { ar: "رسم توضيحي لاستقبال العيادة", en: "Illustration of a clinic reception" } },
  doctor: { w: 1200, h: 1500, alt: { ar: "رسم توضيحي لطبيب بالبالطو", en: "Illustration of a doctor in a white coat" } },
  smile: { w: 1200, h: 1200, alt: { ar: "رسم توضيحي لسنة مبتسمة", en: "Illustration of a smiling tooth" } },
  before: { w: 1200, h: 900, alt: { ar: "مثال توضيحي: قبل", en: "Sample illustration: before" } },
  after: { w: 1200, h: 900, alt: { ar: "مثال توضيحي: بعد", en: "Sample illustration: after" } },
  before_after: { w: 1600, h: 900, alt: { ar: "رسم توضيحي لقبل وبعد", en: "Before and after illustration" } },
  video_poster: { w: 1600, h: 900, alt: { ar: "غلاف فيديو تعريفي", en: "Intro video cover" } },
  hero_wide: { w: 1920, h: 1000, alt: { ar: "خلفية هادية بخطوط عيادة", en: "Calm background with clinic line art" } },
  kids: { w: 1200, h: 1200, alt: { ar: "رسم توضيحي لعيادة أطفال مبهجة", en: "Illustration of a cheerful children's clinic" } },
  physio: { w: 1200, h: 900, alt: { ar: "رسم توضيحي لأدوات العلاج الطبيعي", en: "Illustration of physiotherapy equipment" } },
  skin: { w: 1200, h: 900, alt: { ar: "رسم توضيحي لعناية بالبشرة", en: "Illustration of skin care" } },
  certificate: { w: 1200, h: 900, alt: { ar: "رسم توضيحي لشهادة معتمدة", en: "Illustration of a certificate" } },
  insurer_1: { w: 480, h: 192, alt: { ar: "شركة تأمين ١", en: "Insurer 1" } },
  insurer_2: { w: 480, h: 192, alt: { ar: "شركة تأمين ٢", en: "Insurer 2" } },
  insurer_3: { w: 480, h: 192, alt: { ar: "شركة تأمين ٣", en: "Insurer 3" } },
  insurer_4: { w: 480, h: 192, alt: { ar: "شركة تأمين ٤", en: "Insurer 4" } },
  insurer_5: { w: 480, h: 192, alt: { ar: "شركة تأمين ٥", en: "Insurer 5" } },
  insurer_6: { w: 480, h: 192, alt: { ar: "شركة تأمين ٦", en: "Insurer 6" } },
};

export const samplePath = (name: keyof typeof SAMPLES | string) => `/_lib/samples/${name}.webp`;

/** The sample's name when `v` is a known sample path, else null. */
export function sampleOf(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const m = SAMPLE_PATH.exec(v);
  return m && Object.hasOwn(SAMPLES, m[1]) ? m[1] : null;
}

/** Every sample path a tree (or any JSON value) still holds, once each, in order. */
export function samplesIn(v: unknown): string[] {
  const out = new Set<string>();
  for (const m of JSON.stringify(v ?? null).matchAll(/\/_lib\/samples\/([a-z0-9_]{2,40})\.webp/g)) if (Object.hasOwn(SAMPLES, m[1])) out.add(m[0]);
  return [...out];
}
