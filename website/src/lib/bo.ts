'use client';

import { useSyncExternalStore } from 'react';

/** Open the Bo chat panel from anywhere (the hero orb, a link, a button). */
export const OPEN_CHAT_EVENT = 'bondx:open-chat';

export function openBoChat() {
  if (typeof window !== 'undefined') window.dispatchEvent(new CustomEvent(OPEN_CHAT_EVENT));
}

/** Whether the big hero orb is currently on screen. The floating launcher stays quiet while it is. */
let heroVisible = false;
const listeners = new Set<() => void>();

export function setHeroOrbVisible(v: boolean) {
  if (v === heroVisible) return;
  heroVisible = v;
  listeners.forEach((l) => l());
}

export function useHeroOrbVisible(): boolean {
  return useSyncExternalStore(
    (cb) => {
      listeners.add(cb);
      return () => listeners.delete(cb);
    },
    () => heroVisible,
    () => false,
  );
}
