// Image uploads of the editor (spec 024 US5, SEC-019; T038). Pure functions, no Worker APIs.
//
// The type comes from the bytes, never from the name or the Content-Type header: only JPEG, PNG and WebP are
// accepted (no SVG, GIF, HEIC, no animation), at most MEDIA_MAX_BYTES and MEDIA_MAX_SIDE pixels a side. The file is
// then rebuilt from the chunks an image needs and nothing else: EXIF, XMP, ICC profiles, comments, text chunks and any
// bytes after the end of the image are dropped (metadata and polyglot payloads). The browser already resized and
// re-encoded the picture to WebP (editor/src/media.ts); this is the server's guard.

export const MEDIA_MAX_BYTES = 5 * 1024 * 1024;
export const MEDIA_MAX_SIDE = 8000;
export const MEDIA_TYPES = ["image/webp", "image/jpeg", "image/png"] as const;
export type MediaType = (typeof MEDIA_TYPES)[number];
export const MEDIA_EXT: Record<MediaType, string> = { "image/webp": "webp", "image/jpeg": "jpg", "image/png": "png" };

export interface CleanImage {
  type: MediaType;
  width: number;
  height: number;
  bytes: Uint8Array;
}

export type MediaRefusal = "too_large" | "not_image" | "bad_image" | "too_big_side" | "animated";

const u16be = (b: Uint8Array, i: number) => (b[i] << 8) | b[i + 1];
const u32be = (b: Uint8Array, i: number) => ((b[i] << 24) >>> 0) + (b[i + 1] << 16) + (b[i + 2] << 8) + b[i + 3];
const u32le = (b: Uint8Array, i: number) => b[i] + (b[i + 1] << 8) + (b[i + 2] << 16) + ((b[i + 3] << 24) >>> 0);
const ascii = (b: Uint8Array, i: number, n: number) => String.fromCharCode(...b.subarray(i, i + n));

function concat(parts: Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

export function sniff(b: Uint8Array): MediaType | null {
  if (b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "image/jpeg";
  if (b.length >= 8 && b[0] === 0x89 && ascii(b, 1, 3) === "PNG" && b[4] === 0x0d && b[5] === 0x0a && b[6] === 0x1a && b[7] === 0x0a) {
    return "image/png";
  }
  if (b.length >= 12 && ascii(b, 0, 4) === "RIFF" && ascii(b, 8, 4) === "WEBP") return "image/webp";
  return null;
}

// JPEG: keep APP0 (JFIF), APP14 (Adobe colour transform), tables, frame and scan; drop APP1–13/15 and comments.
function cleanJpeg(b: Uint8Array): CleanImage | MediaRefusal {
  const keep: Uint8Array[] = [b.subarray(0, 2)];
  let i = 2;
  let width = 0, height = 0;
  while (i + 4 <= b.length) {
    if (b[i] !== 0xff) return "bad_image";
    const m = b[i + 1];
    if (m === 0xff) {
      i++;
      continue;
    }
    if (m === 0xd9) break; // EOI before any scan
    if (m === 0x01 || (m >= 0xd0 && m <= 0xd7)) {
      i += 2;
      continue;
    }
    const len = u16be(b, i + 2);
    if (len < 2 || i + 2 + len > b.length) return "bad_image";
    const seg = b.subarray(i, i + 2 + len);
    if (m >= 0xc0 && m <= 0xcf && m !== 0xc4 && m !== 0xc8 && m !== 0xcc) {
      if (len < 8) return "bad_image";
      height = u16be(b, i + 5);
      width = u16be(b, i + 7);
      keep.push(seg);
    } else if (m === 0xda) {
      // Scan: header, then entropy-coded data up to the last EOI; anything after it is cut.
      let end = -1;
      for (let j = b.length - 2; j > i; j--) {
        if (b[j] === 0xff && b[j + 1] === 0xd9) {
          end = j + 2;
          break;
        }
      }
      if (end < 0 || !width || !height) return "bad_image";
      keep.push(b.subarray(i, end));
      return { type: "image/jpeg", width, height, bytes: concat(keep) };
    } else if (m === 0xe0 || m === 0xee || m === 0xdb || m === 0xc4 || m === 0xdd || m === 0xcc) {
      keep.push(seg);
    } // else: APPn metadata, COM, unknown: dropped
    i += 2 + len;
  }
  return "bad_image";
}

// PNG: critical chunks plus transparency and colour basics; stop at IEND. Animated PNG frames are refused.
const PNG_KEEP = new Set(["IHDR", "PLTE", "IDAT", "IEND", "tRNS", "gAMA", "cHRM", "sRGB", "pHYs"]);
function cleanPng(b: Uint8Array): CleanImage | MediaRefusal {
  const keep: Uint8Array[] = [b.subarray(0, 8)];
  let i = 8;
  let width = 0, height = 0, idat = false;
  while (i + 12 <= b.length) {
    const len = u32be(b, i);
    const type = ascii(b, i + 4, 4);
    if (len > b.length || i + 12 + len > b.length || !/^[A-Za-z]{4}$/.test(type)) return "bad_image";
    if (i === 8 && type !== "IHDR") return "bad_image";
    if (type === "IHDR") {
      if (len !== 13) return "bad_image";
      width = u32be(b, i + 8);
      height = u32be(b, i + 12);
    }
    if (type === "acTL" || type === "fcTL" || type === "fdAT") return "animated";
    if (type === "IDAT") idat = true;
    if (PNG_KEEP.has(type)) keep.push(b.subarray(i, i + 12 + len));
    i += 12 + len;
    if (type === "IEND") {
      if (!idat || !width || !height) return "bad_image";
      return { type: "image/png", width, height, bytes: concat(keep) };
    }
  }
  return "bad_image";
}

// WebP: VP8 / VP8L / VP8X (+ ALPH); ICC, EXIF and XMP chunks dropped and their VP8X flags cleared; animation refused.
function cleanWebp(b: Uint8Array): CleanImage | MediaRefusal {
  const riff = u32le(b, 4);
  if (riff + 8 > b.length || riff < 12) return "bad_image";
  const end = 8 + riff; // bytes after the RIFF size are cut
  const keep: Uint8Array[] = [];
  let i = 12;
  let width = 0, height = 0, image = false;
  while (i + 8 <= end) {
    const fourcc = ascii(b, i, 4);
    const len = u32le(b, i + 4);
    const padded = len + (len & 1);
    if (i + 8 + len > end) return "bad_image";
    const data = b.subarray(i + 8, i + 8 + len);
    if (fourcc === "ANIM" || fourcc === "ANMF") return "animated";
    if (fourcc === "VP8X") {
      if (len < 10) return "bad_image";
      if (data[0] & 0x02) return "animated";
      const x = b.slice(i, i + 8 + padded);
      x[8] &= ~(0x20 | 0x08 | 0x04); // ICC, EXIF, XMP flags
      width = 1 + (data[4] | (data[5] << 8) | (data[6] << 16));
      height = 1 + (data[7] | (data[8] << 8) | (data[9] << 16));
      keep.push(x);
    } else if (fourcc === "VP8 ") {
      if (len < 10 || data[3] !== 0x9d || data[4] !== 0x01 || data[5] !== 0x2a) return "bad_image";
      if (!width) {
        width = (data[6] | (data[7] << 8)) & 0x3fff;
        height = (data[8] | (data[9] << 8)) & 0x3fff;
      }
      image = true;
      keep.push(b.subarray(i, i + 8 + padded));
    } else if (fourcc === "VP8L") {
      if (len < 5 || data[0] !== 0x2f) return "bad_image";
      if (!width) {
        const bits = data[1] | (data[2] << 8) | (data[3] << 16) | (data[4] << 24);
        width = (bits & 0x3fff) + 1;
        height = ((bits >>> 14) & 0x3fff) + 1;
      }
      image = true;
      keep.push(b.subarray(i, i + 8 + padded));
    } else if (fourcc === "ALPH") {
      keep.push(b.subarray(i, i + 8 + padded));
    } // ICCP, EXIF, XMP and unknown chunks: dropped
    i += 8 + padded;
  }
  if (!image || !width || !height) return "bad_image";
  const body = concat(keep);
  const head = new Uint8Array(12);
  head.set([0x52, 0x49, 0x46, 0x46]);
  const size = body.length + 4;
  head.set([size & 0xff, (size >> 8) & 0xff, (size >> 16) & 0xff, (size >>> 24) & 0xff], 4);
  head.set([0x57, 0x45, 0x42, 0x50], 8);
  return { type: "image/webp", width, height, bytes: concat([head, body]) };
}

/** Checks and cleans an uploaded image. A string is the refusal code. */
export function cleanImage(b: Uint8Array): CleanImage | MediaRefusal {
  if (b.length > MEDIA_MAX_BYTES) return "too_large";
  const t = sniff(b);
  if (!t) return "not_image";
  const r = t === "image/jpeg" ? cleanJpeg(b) : t === "image/png" ? cleanPng(b) : cleanWebp(b);
  if (typeof r === "string") return r;
  if (r.width < 1 || r.height < 1 || r.width > MEDIA_MAX_SIDE || r.height > MEDIA_MAX_SIDE) return "too_big_side";
  return r;
}

/** A media file name: 32 hex characters and the extension of the cleaned type. */
export const MEDIA_FILE = /^[0-9a-f]{32}\.(webp|jpg|png)$/;

/** A size variant made by the editor at upload (spec 025 T303): `<picture>-<480|960|1600>.webp`. */
export const MEDIA_VARIANT = /^([0-9a-f]{32})-(480|960|1600)\.webp$/;
/** A file served at `/media/<file>`: a picture or one of its size variants. */
export const MEDIA_PUBLIC = /^[0-9a-f]{32}(?:-(?:480|960|1600))?\.(?:webp|jpg|png)$/;
