import type { ReactNode } from 'react';
import { siteAr } from '@/content/site-ar';
import { siteEn } from '@/content/site-en';
import { SiteProvider } from '@/lib/i18n';
import type { Locale } from '@/lib/site';
import { Header } from './Header';
import { Footer } from './Footer';
import { ChatLauncher } from './orb/ChatLauncher';

/** Everything around a page: copy for the locale, header, footer and Bo. */
export function SiteShell({ locale, children }: { locale: Locale; children: ReactNode }) {
  return (
    <SiteProvider t={locale === 'ar' ? siteAr : siteEn}>
      <Header />
      {children}
      <Footer />
      <ChatLauncher />
    </SiteProvider>
  );
}
