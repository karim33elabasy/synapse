'use client';

import type { ReactNode } from 'react';
import BondXHero from '@/components/ui/bondx-hero';
import { heroCopy } from '@/content/hero';
import { siteAr } from '@/content/site-ar';
import { siteEn } from '@/content/site-en';
import type { Locale, Page } from '@/lib/site';
import { Footer } from './chrome';
import { SiteProvider } from './kit';

/** Every page: copy for the locale, the sticky nav (+ hero core on Home), the page, the footer. */
export function Shell({ locale, page, children }: { locale: Locale; page: Page; children: ReactNode }) {
  const t = locale === 'ar' ? siteAr : siteEn;
  return (
    <SiteProvider t={t}>
      <BondXHero copy={heroCopy(t, page)} hero={page === 'home'}>
        <main id="main">{children}</main>
        <Footer />
      </BondXHero>
    </SiteProvider>
  );
}
