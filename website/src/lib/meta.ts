import type { Metadata } from 'next';
import { siteAr } from '@/content/site-ar';
import { siteEn } from '@/content/site-en';
import { asset, route, type Locale, type Page } from './site';

export const SITE = 'https://bondxtech.com';

export function pageMeta(locale: Locale, page: Page): Metadata {
  const t = locale === 'ar' ? siteAr : siteEn;
  const [title, description] = t.meta[page];
  const path = route(locale, page);
  return {
    metadataBase: new URL(SITE),
    title,
    description,
    alternates: { canonical: path, languages: { en: route('en', page), ar: route('ar', page) } },
    icons: { icon: asset('/favicon.svg') },
    openGraph: { title, description, url: path, siteName: 'Bondx', locale: locale === 'en' ? 'en_US' : 'ar_EG', type: 'website' },
    twitter: { card: 'summary_large_image', title, description },
    robots: process.env.NEXT_PUBLIC_BASE_PATH ? { index: false, follow: false } : undefined,
  };
}
