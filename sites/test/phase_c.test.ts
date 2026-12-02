// Spec 025 Phases C–D: picture library logic (uses, view, crop geometry), image sizes in the renderer, library and
// page templates, history helpers, AI page tools. Run with the other tests: `deno test -A test/`.

import nodeAssert from "node:assert/strict";
import type { MediaRow } from "../editor/src/api.ts";
import { draftUses, NO_FOLDER, usesOf, viewOf } from "../editor/src/medialib.ts";
import { aspectCrop, clampCrop, rotatedSize } from "../editor/src/media.ts";
import type { PageDraftV2 } from "../src/index.ts";

const assert = (v: unknown, msg?: string) => nodeAssert.ok(v, msg);
const assertEquals = (a: unknown, b: unknown, msg?: string) => nodeAssert.deepStrictEqual(a, b, msg);

const m = (file: string, o: Partial<MediaRow> = {}): MediaRow =>
  ({ file, url: `/media/${file}`, type: "image/webp", bytes: 1000, width: 2000, height: 1000, at: "2026-12-01T00:00:00Z", ...o });
const A = "a".repeat(32) + ".webp", B = "b".repeat(32) + ".webp", C = "c".repeat(32) + ".jpg";

Deno.test("media library: uses come from the working drafts, rollback versions, blocks and the theme", () => {
  const working: Record<string, PageDraftV2> = {
    p1: { schema: 2, sections: [{ id: "s1", type: "section", style: { desktop: { bg: { img: `/media/${A}` } } }, children: [] }] },
    p2: { schema: 2, sections: [] },
  };
  assertEquals(draftUses(`/media/${A}`, working), ["p1"]);
  // The server's draft use is ignored (the editor's draft is newer); versions and blocks are kept.
  const row = m(A, { refs: [{ src: "draft", ref: "p2", label: "x" }, { src: "version", ref: "7", label: "7" }, { src: "block", ref: "b", label: "Hero" }] });
  assertEquals(usesOf(row, working, {}).map((r) => r.src), ["draft", "version", "block"]);
  assertEquals(usesOf(m(B), working, { logo: `/media/${B}` }).map((r) => r.src), ["theme"]);
  assertEquals(usesOf(m(C), working, {}), []);
});

Deno.test("media library: search, folder, filter and sort", () => {
  const list = [
    m(A, { bytes: 5000, at: "2026-12-01T00:00:00Z", folder: "Team", alt: { ar: "الدكتور" } }),
    m(B, { bytes: 1000, variant_bytes: 9000, at: "2026-12-03T00:00:00Z" }),
    m(C, { bytes: 3000, at: "2026-12-02T00:00:00Z", folder: "team" }),
  ];
  const used = (x: MediaRow) => x.file === A;
  const v = (o: Partial<Parameters<typeof viewOf>[1]>) => viewOf([...list], { q: "", folder: null, filter: "all", sort: "new", used, ...o }).map((x) => x.file[0]);
  assertEquals(v({}), ["b", "c", "a"]);
  assertEquals(v({ sort: "old" }), ["a", "c", "b"]);
  assertEquals(v({ sort: "big" }), ["b", "a", "c"], "variants count in the size");
  assertEquals(v({ folder: "TEAM" }), ["c", "a"], "folders compare without case");
  assertEquals(v({ folder: NO_FOLDER }), ["b"]);
  assertEquals(v({ filter: "used" }), ["a"]);
  assertEquals(v({ filter: "unused" }), ["b", "c"]);
  assertEquals(v({ filter: "noalt" }), ["b", "c"]);
  assertEquals(v({ q: "دكتور" }), ["a"]);
});

Deno.test("media crop: rotation swaps sides; crops stay inside the picture; aspect crops are centred", () => {
  assertEquals(rotatedSize(2000, 1000, 1), { w: 1000, h: 2000 });
  assertEquals(rotatedSize(2000, 1000, 2), { w: 2000, h: 1000 });
  assertEquals(clampCrop({ x: -50, y: 900, w: 3000, h: 400, rot: 0 }, 2000, 1000), { x: 0, y: 600, w: 2000, h: 400, rot: 0 });
  assertEquals(clampCrop({ x: 10, y: 10, w: 2, h: 2, rot: 5 }, 2000, 1000), { x: 10, y: 10, w: 16, h: 16, rot: 1 });
  assertEquals(aspectCrop(1, 2000, 1000, 0), { x: 500, y: 0, w: 1000, h: 1000, rot: 0 });
  assertEquals(aspectCrop(16 / 9, 2000, 1000, 1), { x: 0, y: 719, w: 1000, h: 563, rot: 1 });
  assert(aspectCrop(4 / 3, 1200, 800, 0).w <= 1200);
});
