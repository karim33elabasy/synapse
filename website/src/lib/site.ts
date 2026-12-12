import type { Metadata } from 'next';

export const SITE_URL = 'https://bondxtech.com';
export const APP_URL = 'https://app.bondxtech.com';
/** The Windows app on the Microsoft Store. */
export const STORE_URL = 'https://apps.microsoft.com/detail/9pjr50p7j2p4?cid=DevShareMTwPCBIL&hl=en-US&gl=EG';
export const TAGLINE = 'Your Growth Is Our Commitment';

export const COMPANY = {
  brand: 'BondX',
  legal: 'Bondx LLC',
  entity: 'a Wyoming limited liability company',
  address: ['30 N Gould St, Ste R', 'Sheridan, WY 82801, USA'],
  addressLine: '30 N Gould St, Ste R, Sheridan, WY 82801, USA',
} as const;

export const EMAILS = {
  general: 'contact@bondxtech.com',
  support: 'support@bondxtech.com',
} as const;

/** TODO: set to a form backend URL (POST, JSON). While empty, the contact form opens a mailto draft to support. */
export const CONTACT_ENDPOINT = '';

export const NAV = [
  { href: '/#platform', label: 'Platform' },
  { href: '/#how', label: 'How it works' },
  { href: '/#offer', label: 'Offer' },
  { href: '/#faq', label: 'FAQ' },
  { href: '/about/', label: 'Company' },
] as const;

export const DEMO_HREF = '/contact/#demo';

export const LEGAL_LINKS = [
  { href: '/privacy/', label: 'Privacy' },
  { href: '/terms/', label: 'Terms' },
  { href: '/data-deletion/', label: 'Data deletion' },
  { href: '/contact/', label: 'Contact' },
  { href: '/about/', label: 'About' },
] as const;

export function pageMetadata(o: { title: string; description: string; path: string }): Metadata {
  const url = `${SITE_URL}${o.path}`;
  return {
    title: o.title,
    description: o.description,
    alternates: { canonical: url },
    openGraph: { title: o.title, description: o.description, url, siteName: 'BondX', locale: 'en_US', type: 'website', images: [{ url: '/og.png', width: 1200, height: 630, alt: 'BondX' }] },
    twitter: { card: 'summary_large_image', title: o.title, description: o.description, images: ['/og.png'] },
  };
}

/* ---------- Locales and routes ---------- */
export type Locale = 'en' | 'ar';
export type PageKey = 'home' | 'features' | 'partnership' | 'about' | 'contact' | 'demo' | 'privacy' | 'terms' | 'deletion';

/** Set at build time for a test deploy under a sub-path (e.g. /synapse); empty on the real domain. */
export const BASE = process.env.NEXT_PUBLIC_BASE_PATH || '';

const SLUG: Record<PageKey, string> = {
  home: '',
  features: 'features/',
  partnership: 'partnership/',
  about: 'about/',
  contact: 'contact/',
  demo: 'book-demo/',
  privacy: 'privacy/',
  terms: 'terms/',
  deletion: 'data-deletion/',
};
/** Legal pages exist in English only. */
const EN_ONLY: PageKey[] = ['privacy', 'terms', 'deletion'];

/** Path of a page in a locale, WITHOUT the base path. Use with next/link (it adds the base path itself). */
export function path(locale: Locale, page: PageKey, hash = ''): string {
  const prefix = locale === 'ar' && !EN_ONLY.includes(page) ? '/ar/' : '/';
  return `${prefix}${SLUG[page]}${hash}`;
}
/** Same, WITH the base path. Use for plain <a href> and for files in /public. */
export const url = (locale: Locale, page: PageKey, hash = '') => BASE + path(locale, page, hash);
export const asset = (p: string) => BASE + p;
