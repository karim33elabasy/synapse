// Client side of an image upload: type and size checked, the picture resized to at most 2000 px and re-encoded
// (WebP where the browser can, else the original type) before it is sent. The Worker checks the bytes again.

const ACCEPT = ["image/jpeg", "image/png", "image/webp"];
export const MAX_INPUT = 20 * 1024 * 1024;
export const MAX_UPLOAD = 5 * 1024 * 1024;
const SIDE = 2000;

export async function prepareImage(file: File): Promise<Blob> {
  if (!ACCEPT.includes(file.type)) throw new Error("type");
  if (file.size > MAX_INPUT) throw new Error("size");
  const bmp = await createImageBitmap(file);
  const k = Math.min(1, SIDE / Math.max(bmp.width, bmp.height));
  const w = Math.max(1, Math.round(bmp.width * k)), h = Math.max(1, Math.round(bmp.height * k));
  const c = document.createElement("canvas");
  c.width = w;
  c.height = h;
  c.getContext("2d")!.drawImage(bmp, 0, 0, w, h);
  bmp.close();
  for (const q of [0.86, 0.75, 0.6]) {
    const b = await new Promise<Blob | null>((res) => c.toBlob(res, "image/webp", q));
    if (b && ACCEPT.includes(b.type) && b.size <= MAX_UPLOAD) return b;
  }
  if (file.size <= MAX_UPLOAD) return file;
  throw new Error("size");
}

// ------------------------------------------------------------------------------------------------ size variants (T303)
/** The widths the renderer's `srcset` knows; a variant is only made when the picture is wider. */
export const VARIANT_WIDTHS = [480, 960, 1600] as const;

/** WebP copies of a picture at each width smaller than it (quality 0.8), for `srcset` / `image-set`. */
export async function makeVariants(src: Blob, width: number): Promise<{ w: number; blob: Blob }[]> {
  const out: { w: number; blob: Blob }[] = [];
  const widths = VARIANT_WIDTHS.filter((w) => w < width);
  if (!widths.length) return out;
  const bmp = await createImageBitmap(src);
  try {
    for (const w of widths) {
      const h = Math.max(1, Math.round((bmp.height * w) / bmp.width));
      const c = document.createElement("canvas");
      c.width = w;
      c.height = h;
      const g = c.getContext("2d")!;
      g.imageSmoothingQuality = "high";
      g.drawImage(bmp, 0, 0, w, h);
      const b = await new Promise<Blob | null>((res) => c.toBlob(res, "image/webp", 0.8));
      if (b && b.type === "image/webp" && b.size <= MAX_UPLOAD) out.push({ w, blob: b });
    }
  } finally {
    bmp.close();
  }
  return out;
}

// ------------------------------------------------------------------------------------------------ crop and rotate
export interface Crop {
  /** Rectangle in the rotated picture's pixels. */
  x: number;
  y: number;
  w: number;
  h: number;
  /** Quarter turns clockwise (0–3). */
  rot: number;
}

/** Size of the picture after `rot` quarter turns. */
export const rotatedSize = (w: number, h: number, rot: number) => (rot % 2 ? { w: h, h: w } : { w, h });

/** Clamps a crop rectangle to the rotated picture, at least 16 px a side. */
export function clampCrop(c: Crop, W: number, H: number): Crop {
  const s = rotatedSize(W, H, c.rot);
  const w = Math.max(16, Math.min(Math.round(c.w), s.w));
  const h = Math.max(16, Math.min(Math.round(c.h), s.h));
  const x = Math.max(0, Math.min(Math.round(c.x), s.w - w));
  const y = Math.max(0, Math.min(Math.round(c.y), s.h - h));
  return { x, y, w, h, rot: ((c.rot % 4) + 4) % 4 };
}

/** A crop of a fixed aspect ratio (w / h), centred and as large as the rotated picture allows. */
export function aspectCrop(ratio: number, W: number, H: number, rot: number): Crop {
  const s = rotatedSize(W, H, rot);
  let w = s.w, h = Math.round(s.w / ratio);
  if (h > s.h) {
    h = s.h;
    w = Math.round(s.h * ratio);
  }
  return { x: Math.round((s.w - w) / 2), y: Math.round((s.h - h) / 2), w, h, rot };
}

/** Renders the crop of a loaded picture into a new WebP blob (a new file; the original is kept). */
export async function renderCrop(img: CanvasImageSource & { naturalWidth: number; naturalHeight: number }, c: Crop): Promise<Blob> {
  const W = img.naturalWidth, H = img.naturalHeight;
  const s = rotatedSize(W, H, c.rot);
  const full = document.createElement("canvas");
  full.width = s.w;
  full.height = s.h;
  const g = full.getContext("2d")!;
  g.translate(s.w / 2, s.h / 2);
  g.rotate((c.rot * Math.PI) / 2);
  g.drawImage(img, -W / 2, -H / 2);
  const k = Math.min(1, 2000 / Math.max(c.w, c.h));
  const out = document.createElement("canvas");
  out.width = Math.max(1, Math.round(c.w * k));
  out.height = Math.max(1, Math.round(c.h * k));
  out.getContext("2d")!.drawImage(full, c.x, c.y, c.w, c.h, 0, 0, out.width, out.height);
  for (const q of [0.86, 0.75, 0.6]) {
    const b = await new Promise<Blob | null>((res) => out.toBlob(res, "image/webp", q));
    if (b && b.type === "image/webp" && b.size <= MAX_UPLOAD) return b;
  }
  throw new Error("size");
}
