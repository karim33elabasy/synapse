// The editor's file picking (editor/src/pick.ts, editor/src/bridge.ts): inside the app every pick goes through the
// app's own picker (caps.pick) and never an <input type=file>; the pieces the app sends are put together into File
// objects; cancel is quiet; an older app on a Mac is told to update instead of crashing. Run: `deno test -A test/`.

import nodeAssert from "node:assert/strict";
import { hostCaps, PickAssembly, PickError, requestPick, resetHost } from "../editor/src/bridge.ts";
import type { PickedPiece } from "../editor/src/bridge.ts";
import { dropHasNoFiles, pickFiles, setPickNotifier } from "../editor/src/pick.ts";
import type { PickEnv, PickProblem } from "../editor/src/pick.ts";

const assertEquals = (a: unknown, b: unknown, msg?: string) => nodeAssert.deepStrictEqual(a, b, msg);

const G = globalThis as unknown as {
  flutter_inappwebview?: { callHandler: (name: string, ...a: unknown[]) => Promise<unknown> };
  synapseEditorHost: (m: unknown) => void;
};

const b64 = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes));

/** The pieces the app sends for `files`, `size` bytes of base64 input per piece (as the Dart side cuts them). */
function pieces(id: string, files: { name: string; mime: string; bytes: Uint8Array }[], per = 4, skipped = 0): PickedPiece[] {
  const out: PickedPiece[] = [];
  files.forEach((f, index) => {
    const chunks = Math.max(1, Math.ceil(f.bytes.length / per));
    for (let seq = 0; seq < chunks; seq++) {
      out.push({
        type: "picked", id, index, total: files.length, name: f.name, mime: f.mime, size: f.bytes.length, seq, chunks,
        last: seq === chunks - 1, skipped, chunk: b64(f.bytes.subarray(seq * per, (seq + 1) * per)),
      });
    }
  });
  return out;
}

const A = { name: "a.png", mime: "image/png", bytes: new Uint8Array([137, 80, 78, 71, 1, 2, 3, 4, 5, 6, 7]) };
const B = { name: "b.jpg", mime: "image/jpeg", bytes: new Uint8Array([255, 216, 255, 0]) };
const EMPTY = { name: "e.webp", mime: "image/webp", bytes: new Uint8Array([]) };

async function bytesOf(f: File): Promise<number[]> {
  return [...new Uint8Array(await f.arrayBuffer())];
}

Deno.test("pieces of several files are put back together in order, with names and types", async () => {
  const asm = new PickAssembly();
  const ps = pieces("x", [A, B, EMPTY]);
  let files: File[] | null = null;
  for (const p of ps) files = asm.add(p) ?? files;
  nodeAssert.ok(files, "finished on the last piece");
  assertEquals(files!.map((f) => [f.name, f.type, f.size]), [["a.png", "image/png", 11], ["b.jpg", "image/jpeg", 4], ["e.webp", "image/webp", 0]]);
  assertEquals(await bytesOf(files![0]), [...A.bytes]);
  assertEquals(await bytesOf(files![1]), [...B.bytes]);
});

Deno.test("a piece out of order, a wrong count or a file index out of range is refused", () => {
  const ps = pieces("x", [A]);
  const asm = new PickAssembly();
  nodeAssert.throws(() => asm.add(ps[1]), PickError, "seq 1 before seq 0");
  const asm2 = new PickAssembly();
  nodeAssert.throws(() => asm2.add({ ...ps[0], index: 3 }), PickError);
  const asm3 = new PickAssembly();
  nodeAssert.throws(() => asm3.add({ ...ps[0], last: true }), PickError, "last before all chunks");
});

/** A fake app: takes the pick and answers with `reply` (pieces or a final message) after the call returns. */
function fakeApp(reply: (id: string) => unknown[], calls: unknown[][] = []) {
  G.flutter_inappwebview = {
    callHandler: (name: string, ...a: unknown[]) => {
      calls.push([name, ...a]);
      const m = a[0] as { type: string; id: string };
      if (m.type === "caps") return Promise.resolve({ type: "host", v: 1, caps: { pick: true, maxBytes: 26214400, maxFiles: 12 }, platform: "macos" });
      if (m.type !== "pick") return Promise.resolve(null);
      setTimeout(() => { for (const r of reply(m.id)) G.synapseEditorHost(r); }, 0);
      return Promise.resolve({ accepted: true });
    },
  };
  return calls;
}

Deno.test("requestPick: the app's pieces arrive as Files; the request carries id, accept and multiple", async () => {
  resetHost();
  const calls = fakeApp((id) => pieces(id, [A, B], 3, 1));
  const r = await requestPick({ accept: ["image/png", "image/jpeg"], multiple: true });
  assertEquals(r.files.map((f) => f.name), ["a.png", "b.jpg"]);
  assertEquals(r.skipped, 1);
  const [name, msg] = calls[0] as [string, { v: number; type: string; id: string; accept: string[]; multiple: boolean }];
  assertEquals([name, msg.v, msg.type, msg.accept, msg.multiple], ["synapseEditor", 1, "pick", ["image/png", "image/jpeg"], true]);
  nodeAssert.match(msg.id, /^p[a-z0-9]+$/);
  delete G.flutter_inappwebview;
});

Deno.test("requestPick: cancel and failure reject with their code; another id is ignored", async () => {
  resetHost();
  fakeApp((id) => [{ type: "pick_cancelled", id: "other" }, { type: "pick_cancelled", id }]);
  await nodeAssert.rejects(requestPick({ accept: [], multiple: false }), (e: unknown) => e instanceof PickError && e.code === "cancelled");
  fakeApp((id) => [{ type: "pick_failed", id, code: "too_large" }]);
  await nodeAssert.rejects(requestPick({ accept: [], multiple: false }), (e: unknown) => e instanceof PickError && e.code === "too_large");
  // An older app answers the call with nothing: "unsupported".
  G.flutter_inappwebview = { callHandler: () => Promise.resolve(null) };
  await nodeAssert.rejects(requestPick({ accept: [], multiple: false }), (e: unknown) => e instanceof PickError && e.code === "unsupported");
  delete G.flutter_inappwebview;
});

Deno.test("hostCaps: from the app's host message, else asked once; none in a browser", async () => {
  resetHost();
  assertEquals(await hostCaps(), null, "no app");
  fakeApp(() => []);
  assertEquals((await hostCaps())?.pick, true, "asked with caps");
  resetHost();
  G.flutter_inappwebview = { callHandler: () => new Promise(() => {}) };
  G.synapseEditorHost({ type: "host", v: 1, caps: { pick: true }, platform: "windows" });
  assertEquals((await hostCaps(10))?.pick, true, "the host message after ready");
  resetHost();
  assertEquals(await hostCaps(10), null, "an older app never answers caps");
  delete G.flutter_inappwebview;
});

function env(over: Partial<PickEnv>, log: string[]): PickEnv {
  return {
    inHost: () => true,
    caps: () => Promise.resolve({ pick: true }),
    viaHost: () => { log.push("host"); return Promise.resolve({ files: [new File([new Uint8Array([1])], "a.png", { type: "image/png" })], skipped: 0 }); },
    viaInput: () => { log.push("input"); return Promise.resolve([]); },
    isMac: () => false,
    ...over,
  };
}

Deno.test("pickFiles: in the app with caps.pick it uses the app's picker, never a file input", async () => {
  const log: string[] = [];
  const problems: PickProblem[] = [];
  setPickNotifier((p) => problems.push(p));
  const files = await pickFiles({ accept: ["image/png"], multiple: true }, env({}, log));
  assertEquals(files.map((f) => f.name), ["a.png"]);
  assertEquals(log, ["host"]);
  assertEquals(problems, []);
});

Deno.test("pickFiles: cancel is quiet, a failure and left-out files are told", async () => {
  const log: string[] = [];
  const problems: PickProblem[] = [];
  setPickNotifier((p) => problems.push(p));
  assertEquals(await pickFiles({ accept: [], multiple: true }, env({ viaHost: () => Promise.reject(new PickError("cancelled")) }, log)), []);
  assertEquals(problems, []);
  await pickFiles({ accept: [], multiple: true }, env({ viaHost: () => Promise.reject(new PickError("unavailable")) }, log));
  await pickFiles({ accept: [], multiple: true }, env({ viaHost: () => Promise.resolve({ files: [], skipped: 2 }) }, log));
  assertEquals(problems, [{ kind: "failed", code: "unavailable" }, { kind: "skipped", n: 2 }]);
  assertEquals(log, [], "never a file input");
});

Deno.test("pickFiles: an older app on a Mac says to update (no file input); elsewhere and in a browser the input", async () => {
  const log: string[] = [];
  const problems: PickProblem[] = [];
  setPickNotifier((p) => problems.push(p));
  await pickFiles({ accept: [], multiple: false }, env({ caps: () => Promise.resolve(null), isMac: () => true }, log));
  assertEquals(log, []);
  assertEquals(problems, [{ kind: "update_app" }]);
  await pickFiles({ accept: [], multiple: false }, env({ caps: () => Promise.resolve(null) }, log));
  await pickFiles({ accept: [], multiple: false }, env({ inHost: () => false, caps: () => Promise.resolve(null) }, log));
  assertEquals(log, ["input", "input"]);
});

Deno.test("a drop that announces files without their contents is told apart", () => {
  const dt = (types: string[], n: number) => ({ types, files: { length: n } }) as unknown as DataTransfer;
  assertEquals(dropHasNoFiles(dt(["Files"], 0)), true);
  assertEquals(dropHasNoFiles(dt(["Files"], 2)), false);
  assertEquals(dropHasNoFiles(dt(["text/plain"], 0)), false);
  assertEquals(dropHasNoFiles(null), false);
});
