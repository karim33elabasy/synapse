// The ONE way the editor opens a file dialog (every upload: the picture library, which every "choose / replace picture",
// section background, logo, "colours from the logo" and AI reference picture goes through).
//
// Inside the SYNAPSE app the app's own picker is used through the bridge (`caps.pick`): an <input type=file> inside
// the app's web view is never activated (on macOS it killed the app: the web view's open panel never answered).
// An app too old to pick: on a Mac it says to update the app instead of crashing; elsewhere (WebView2 on Windows,
// Android) the web view's own chooser works. In a normal browser: a transient <input type=file>.

import { hostCaps, hostPlatform, inHost, PickError, requestPick } from "./bridge.ts";

export interface PickOptions { accept: string[]; multiple: boolean }

/** Why a pick gave fewer files than asked; shown to the member by the notifier main.tsx installs. */
export type PickProblem =
  | { kind: "skipped"; n: number }
  | { kind: "failed"; code: string }
  | { kind: "update_app" };

/** What pickFiles uses; tests pass fakes. */
export interface PickEnv {
  inHost: () => boolean;
  caps: () => Promise<{ pick?: boolean } | null>;
  viaHost: (o: PickOptions) => Promise<{ files: File[]; skipped: number }>;
  viaInput: (o: PickOptions) => Promise<File[]>;
  isMac: () => boolean;
}

let notify: (p: PickProblem) => void = () => {};
/** main.tsx: how problems reach the member (toasts). */
export function setPickNotifier(fn: (p: PickProblem) => void): void {
  notify = fn;
}

/** The pictures the editor's upload accepts. */
export const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp"];

export const defaultEnv: PickEnv = {
  inHost,
  caps: () => hostCaps(),
  viaHost: requestPick,
  viaInput: inputPick,
  isMac: () => hostPlatform() === "macos" || (typeof navigator !== "undefined" && /Macintosh|Mac OS X/.test(navigator.userAgent)),
};

/** Opens a file dialog and resolves with the files chosen (empty when cancelled or refused; problems are notified). */
export async function pickFiles(o: PickOptions, env: PickEnv = defaultEnv): Promise<File[]> {
  if (env.inHost()) {
    const c = await env.caps();
    if (c?.pick) {
      try {
        const r = await env.viaHost(o);
        if (r.skipped > 0) notify({ kind: "skipped", n: r.skipped });
        return r.files;
      } catch (e) {
        const code = e instanceof PickError ? e.code : "unavailable";
        if (code !== "cancelled" && code !== "busy") notify({ kind: "failed", code });
        return [];
      }
    }
    // An app from before the picker bridge: its macOS web view crashes on a file input.
    if (env.isMac()) {
      notify({ kind: "update_app" });
      return [];
    }
  }
  return env.viaInput(o);
}

let stray: HTMLInputElement | null = null;

/** A normal browser (or an older app on Windows / Android): a transient, hidden file input. */
export function inputPick(o: PickOptions): Promise<File[]> {
  return new Promise((resolve) => {
    stray?.remove();
    const i = document.createElement("input");
    i.type = "file";
    i.accept = o.accept.join(",");
    i.multiple = o.multiple;
    i.hidden = true;
    i.className = "ed-pick";
    stray = i;
    const done = (files: File[]) => {
      i.remove();
      if (stray === i) stray = null;
      resolve(files);
    };
    i.addEventListener("change", () => done([...(i.files ?? [])]), { once: true });
    i.addEventListener("cancel", () => done([]), { once: true });
    document.body.appendChild(i);
    i.click();
  });
}

/**
 * Files dragged from the desktop that reach the page without their contents (some web views cannot hand dropped files
 * over): true when the drop must be refused with a hint to use the Upload button.
 */
export function dropHasNoFiles(dt: DataTransfer | null | undefined): boolean {
  if (!dt) return false;
  return [...(dt.types ?? [])].includes("Files") && !(dt.files && dt.files.length);
}

/**
 * Keeps a file dropped anywhere else on the editor from making the web view open it (navigate away from the editor):
 * a drop that no zone took is refused.
 */
export function installDropGuard(target: Window): void {
  target.addEventListener("dragover", (e) => {
    if (e.defaultPrevented || !e.dataTransfer || ![...e.dataTransfer.types].includes("Files")) return;
    e.preventDefault();
    e.dataTransfer.dropEffect = "none";
  });
  target.addEventListener("drop", (e) => {
    if (!e.defaultPrevented && e.dataTransfer && [...e.dataTransfer.types].includes("Files")) e.preventDefault();
  });
}
