// Editor guards (spec 024 US5, T038). Run: `node --test sites/worker/editor.test.ts` (Node 22, type stripping).
import { test } from "node:test";
import assert from "node:assert/strict";
import { cleanImage, MEDIA_FILE, MEDIA_MAX_BYTES, MEDIA_PUBLIC, MEDIA_VARIANT, sniff } from "./media.ts";
import { checkUpload, csrfFor, csrfOk, readCookie, sameSite, sessionCookie, signUpload } from "./session.ts";

const enc = (s: string) => new TextEncoder().encode(s);
const cat = (...p: (Uint8Array | number[])[]) => {
  const parts = p.map((x) => (x instanceof Uint8Array ? x : Uint8Array.from(x)));
  const out = new Uint8Array(parts.reduce((n, x) => n + x.length, 0));
  let o = 0;
  for (const x of parts) (out.set(x, o), (o += x.length));
  return out;
};
const has = (hay: Uint8Array, needle: string) => Buffer.from(hay).includes(Buffer.from(needle));
const be32 = (n: number) => [(n >>> 24) & 255, (n >>> 16) & 255, (n >>> 8) & 255, n & 255];
const le32 = (n: number) => [n & 255, (n >>> 8) & 255, (n >>> 16) & 255, (n >>> 24) & 255];

function jpeg(w: number, h: number, extra: Uint8Array[] = []): Uint8Array {
  const seg = (m: number, body: Uint8Array | number[]) => {
    const b = body instanceof Uint8Array ? body : Uint8Array.from(body);
    return cat([0xff, m, ((b.length + 2) >> 8) & 255, (b.length + 2) & 255], b);
  };
  return cat(
    [0xff, 0xd8],
    seg(0xe0, cat(enc("JFIF\0"), [1, 1, 0, 0, 1, 0, 1, 0, 0])),
    ...extra,
    seg(0xdb, new Uint8Array(65)),
    seg(0xc0, [8, (h >> 8) & 255, h & 255, (w >> 8) & 255, w & 255, 1, 1, 0x11, 0]),
    seg(0xc4, new Uint8Array(20)),
    seg(0xda, [1, 1, 0, 0, 0x3f, 0]),
    [0x12, 0x34, 0x56, 0xff, 0x00, 0x78],
    [0xff, 0xd9],
  );
}
const exif = (() => {
  const b = cat(enc("Exif\0\0"), enc("GPS 30.0444N 31.2357E secret"));
  return cat([0xff, 0xe1, ((b.length + 2) >> 8) & 255, (b.length + 2) & 255], b);
})();

function png(w: number, h: number, extra: Uint8Array[] = []): Uint8Array {
  const chunk = (type: string, data: Uint8Array | number[]) => {
    const d = data instanceof Uint8Array ? data : Uint8Array.from(data);
    return cat(be32(d.length), enc(type), d, [0, 0, 0, 0]);
  };
  return cat([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a], chunk("IHDR", [...be32(w), ...be32(h), 8, 6, 0, 0, 0]),
    ...extra, chunk("IDAT", [1, 2, 3]), chunk("IEND", []));
}
const pngChunk = (type: string, s: string) => cat(be32(enc(s).length), enc(type), enc(s), [0, 0, 0, 0]);

function webp(w: number, h: number, extra: Uint8Array[] = [], flags = 0): Uint8Array {
  const chunk = (fourcc: string, d: Uint8Array | number[]) => {
    const b = d instanceof Uint8Array ? d : Uint8Array.from(d);
    return cat(enc(fourcc), le32(b.length), b, b.length & 1 ? [0] : []);
  };
  const vp8x = chunk("VP8X", [flags, 0, 0, 0, (w - 1) & 255, ((w - 1) >> 8) & 255, 0, (h - 1) & 255, ((h - 1) >> 8) & 255, 0]);
  const bits = ((w - 1) & 0x3fff) | (((h - 1) & 0x3fff) << 14);
  const vp8l = chunk("VP8L", [0x2f, bits & 255, (bits >> 8) & 255, (bits >> 16) & 255, (bits >>> 24) & 255, 0, 0]);
  const body = cat(enc("WEBP"), vp8x, ...extra, vp8l);
  return cat(enc("RIFF"), le32(body.length), body);
}

test("media: only JPEG, PNG and WebP by their bytes", () => {
  assert.equal(sniff(enc("<svg xmlns='http://www.w3.org/2000/svg'><script>alert(1)</script></svg>")), null);
  assert.equal(cleanImage(enc("GIF89a....")), "not_image");
  assert.equal(cleanImage(enc("<html><body>hi</body></html>")), "not_image");
  assert.equal(cleanImage(new Uint8Array(MEDIA_MAX_BYTES + 1)), "too_large");
  assert.equal(cleanImage(Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 0, 4, 0, 0])), "bad_image");
});

test("media: JPEG keeps the picture, drops EXIF and anything after the end", () => {
  const src = cat(jpeg(640, 480, [exif]), enc("<script>alert(1)</script>"));
  const r = cleanImage(src);
  assert.ok(typeof r === "object");
  assert.equal(r.type, "image/jpeg");
  assert.deepEqual([r.width, r.height], [640, 480]);
  assert.ok(!has(r.bytes, "Exif") && !has(r.bytes, "GPS") && !has(r.bytes, "<script>"));
  assert.ok(has(r.bytes, "JFIF"));
  assert.deepEqual([...r.bytes.slice(-2)], [0xff, 0xd9]);
  assert.equal(cleanImage(jpeg(9000, 10)), "too_big_side");
});

test("media: PNG drops text chunks and trailing bytes, refuses animation", () => {
  const r = cleanImage(cat(png(20, 10, [pngChunk("tEXt", "Comment\0secret"), pngChunk("eXIf", "x")]), enc("PK\x03\x04zip")));
  assert.ok(typeof r === "object");
  assert.deepEqual([r.type, r.width, r.height], ["image/png", 20, 10]);
  assert.ok(!has(r.bytes, "secret") && !has(r.bytes, "eXIf") && !has(r.bytes, "PK"));
  assert.equal(cleanImage(png(20, 10, [pngChunk("acTL", "12345678")])), "animated");
});

test("media: WebP drops EXIF / XMP / ICC and their flags, refuses animation", () => {
  const exifChunk = cat(enc("EXIF"), le32(6), enc("secret"));
  const r = cleanImage(webp(300, 200, [exifChunk], 0x08 | 0x04));
  assert.ok(typeof r === "object");
  assert.deepEqual([r.type, r.width, r.height], ["image/webp", 300, 200]);
  assert.ok(!has(r.bytes, "secret") && !has(r.bytes, "EXIF"));
  assert.equal(r.bytes[20] & (0x08 | 0x04 | 0x20), 0); // VP8X flags byte
  assert.equal(new DataView(r.bytes.buffer, r.bytes.byteOffset).getUint32(4, true), r.bytes.length - 8);
  assert.equal(cleanImage(webp(10, 10, [], 0x02)), "animated");
});

test("session: host-only, HttpOnly, SameSite=Strict cookie; CSRF bound to the session", async () => {
  const s = "a".repeat(64), other = "b".repeat(64), secret = "x".repeat(40);
  const c = sessionCookie(s, 14400);
  assert.match(c, /^__Host-synapse_editor=a{64}; Path=\/; Max-Age=14400; Secure; HttpOnly; SameSite=Strict$/);
  assert.ok(!/Domain=/i.test(c));
  assert.equal(readCookie(`x=1; __Host-synapse_editor=${s}`), s);
  assert.equal(readCookie(`__Host-synapse_editor=${s}x`), null);
  const t = await csrfFor(secret, s);
  assert.ok(await csrfOk(secret, s, t));
  assert.ok(!(await csrfOk(secret, other, t)));
  assert.ok(!(await csrfOk("y".repeat(40), s, t)));
  assert.ok(!(await csrfOk(secret, s, null)));
  const req = (h: Record<string, string>) => ({ headers: { get: (n: string) => h[n] ?? null } });
  assert.ok(sameSite(req({ origin: "https://elmagd.bondxtech.com", "sec-fetch-site": "same-origin" }), "elmagd.bondxtech.com"));
  assert.ok(!sameSite(req({ origin: "https://other.bondxtech.com" }), "elmagd.bondxtech.com"));
  assert.ok(!sameSite(req({ "sec-fetch-site": "same-site" }), "elmagd.bondxtech.com"));
});

test("session: signed upload URL is bound to session, site, file, type, size and time", async () => {
  const s = "c".repeat(64), secret = "z".repeat(40);
  const g = { file: "0123456789abcdef0123456789abcdef.webp", type: "image/webp", max: 12345, exp: Date.now() + 60_000 };
  const t = await signUpload(secret, s, "elmagd", g);
  assert.deepEqual(await checkUpload(secret, s, "elmagd", t), g);
  assert.equal(await checkUpload(secret, "d".repeat(64), "elmagd", t), null);
  assert.equal(await checkUpload(secret, s, "other", t), null);
  assert.equal(await checkUpload(secret, s, "elmagd", t.replace(".12345.", ".99999.")), null);
  assert.equal(await checkUpload(secret, s, "elmagd", t, g.exp + 1), null);
});

test("size variants (spec 025 T303): signed like a picture, named after it, served at /media/", async () => {
  const secret = "s".repeat(64), s = "a".repeat(64);
  const base = "0123456789abcdef0123456789abcdef";
  const g = { file: `${base}-960.webp`, type: "image/webp", max: 200000, exp: Date.now() + 60_000 };
  const t = await signUpload(secret, s, "elmagd", g);
  assert.deepEqual(await checkUpload(secret, s, "elmagd", t), g);
  assert.equal(await checkUpload(secret, s, "other", t), null);
  assert.equal(MEDIA_VARIANT.exec(`${base}-960.webp`)?.[2], "960");
  assert.equal(MEDIA_VARIANT.test(`${base}-961.webp`), false);
  assert.equal(MEDIA_VARIANT.test(`${base}-960.jpg`), false);
  assert.ok(MEDIA_PUBLIC.test(`${base}-1600.webp`) && MEDIA_PUBLIC.test(`${base}.jpg`));
  assert.equal(MEDIA_PUBLIC.test(`${base}-960.webp/x`), false);
  assert.equal(MEDIA_FILE.test(`${base}-960.webp`), false, "a variant is never a library item of its own");
});
