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
