import type { Metadata } from 'next';
import { siteAr } from '@/content/site-ar';
import { siteEn } from '@/content/site-en';
import { BASE, SITE_URL, asset, path, type Locale, type PageKey } from './site';

type MetaKey = keyof typeof siteEn.meta;

export function pageMeta(locale: Locale, page: MetaKey & PageKey): Metadata {
  const t = locale === 'ar' ? siteAr : siteEn;
  const [title, description] = t.meta[page];
  const canonical = `${SITE_URL}${path(locale, page)}`;
  return {
    title: { absolute: title },
    description,
    alternates: { canonical, languages: { en: `${SITE_URL}${path('en', page)}`, ar: `${SITE_URL}${path('ar', page)}` } },
    openGraph: { title, description, url: canonical, siteName: 'BondX', locale: locale === 'en' ? 'en_US' : 'ar_EG', type: 'website', images: [{ url: asset('/og.png'), width: 1200, height: 630, alt: 'BondX' }] },
    twitter: { card: 'summary_large_image', title, description, images: [asset('/og.png')] },
    robots: BASE ? { index: false, follow: false } : undefined,
  };
}
