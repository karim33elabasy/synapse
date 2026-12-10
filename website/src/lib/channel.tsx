'use client';

import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';

export type Channel = 'whatsapp' | 'instagram' | 'ads' | 'website' | 'followup';

export const CHANNELS: { key: Channel; word: string }[] = [
  { key: 'whatsapp', word: 'WhatsApp' },
  { key: 'instagram', word: 'Instagram' },
  { key: 'ads', word: 'your ads' },
  { key: 'website', word: 'your website' },
  { key: 'followup', word: 'follow-ups' },
];

const INTERVAL_MS = 2600;

type Ctx = { channel: Channel; index: number; setPaused: (p: boolean) => void; select: (c: Channel) => void; reduced: boolean };
const RotatingContext = createContext<Ctx | null>(null);

/**
 * Cycles through the channels every ~2.6 s. Pauses while paused (hover) or when the tab is hidden.
 * With reduced motion it never rotates and stays on the first channel.
 */
export function useRotatingChannelState(): Ctx {
  const [index, setIndex] = useState(0);
  const [paused, setPaused] = useState(false);
  const [hidden, setHidden] = useState(false);
  const [reduced, setReduced] = useState(false);

  useEffect(() => {
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)');
    const upd = () => setReduced(mq.matches);
    upd();
    mq.addEventListener('change', upd);
    const vis = () => setHidden(document.hidden);
    vis();
    document.addEventListener('visibilitychange', vis);
    return () => {
      mq.removeEventListener('change', upd);
      document.removeEventListener('visibilitychange', vis);
    };
  }, []);

  useEffect(() => {
    if (paused || hidden || reduced) return;
    const t = window.setInterval(() => setIndex((i) => (i + 1) % CHANNELS.length), INTERVAL_MS);
    return () => window.clearInterval(t);
  }, [paused, hidden, reduced]);

  const select = useCallback((c: Channel) => setIndex(Math.max(0, CHANNELS.findIndex((x) => x.key === c))), []);
  return { channel: CHANNELS[index].key, index, setPaused, select, reduced };
}

export function RotatingChannelProvider({ children }: { children: ReactNode }) {
  const state = useRotatingChannelState();
  const value = useMemo(() => state, [state]);
  return <RotatingContext.Provider value={value}>{children}</RotatingContext.Provider>;
}

/** Current channel key plus controls. Must be used under RotatingChannelProvider. */
export function useRotatingChannel(): Ctx {
  const c = useContext(RotatingContext);
  if (!c) throw new Error('useRotatingChannel needs RotatingChannelProvider');
  return c;
}
