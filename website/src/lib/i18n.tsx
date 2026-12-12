'use client';

import { createContext, useContext, type ReactNode } from 'react';
import type { Site } from '@/content/site-en';
import type { Locale } from './site';

const Ctx = createContext<Site | null>(null);

/** One copy dictionary per locale layout. */
export function SiteProvider({ t, children }: { t: Site; children: ReactNode }) {
  return <Ctx.Provider value={t}>{children}</Ctx.Provider>;
}
/** The site copy for the current locale. */
export function useT(): Site {
  const t = useContext(Ctx);
  if (!t) throw new Error('useT needs SiteProvider');
  return t;
}
export const useLocale = (): Locale => useT().locale;
export const useRtl = (): boolean => useT().locale === 'ar';
