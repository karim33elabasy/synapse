import type { Metadata } from 'next';
import { dicts, type Locale } from '@/content';

export const SITE = 'https://bondxtech.com';

export function homeMetadata(locale: Locale): Metadata {
  const t = dicts[locale].meta;
  const path = locale === 'en' ? '/' : '/ar/';
  return {
    metadataBase: new URL(SITE),
    title: t.title,
    description: t.description,
    alternates: { canonical: path, languages: { en: '/', ar: '/ar/' } },
    icons: { icon: '/favicon.svg' },
    openGraph: { title: t.title, description: t.description, url: path, siteName: 'BondX', locale: locale === 'en' ? 'en_US' : 'ar_EG', type: 'website' },
    twitter: { card: 'summary_large_image', title: t.title, description: t.description },
  };
}
