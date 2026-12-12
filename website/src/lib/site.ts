export type Locale = 'en' | 'ar';
export type Page = 'home' | 'features' | 'partnership' | 'about' | 'contact' | 'demo' | 'privacy' | 'deletion';

/** Set at build time for a GitHub Pages project URL (e.g. /synapse); empty on a custom domain. */
export const BASE = process.env.NEXT_PUBLIC_BASE_PATH || '';

const SLUG: Record<Page, string> = {
  home: '',
  features: 'features/',
  partnership: 'partnership/',
  about: 'about/',
  contact: 'contact/',
  demo: 'book-demo/',
  privacy: 'privacy/',
  deletion: 'data-deletion/',
};

/** Route of a page in a locale, without the base path (for metadata). */
export const route = (locale: Locale, page: Page, hash = '') => `${locale === 'ar' ? '/ar/' : '/'}${SLUG[page]}${hash}`;

/** Link to a page in a locale, with the base path (for <a href>). */
export const href = (locale: Locale, page: Page, hash = '') => BASE + route(locale, page, hash);

export const asset = (p: string) => BASE + p;
