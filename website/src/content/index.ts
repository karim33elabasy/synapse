import { ar } from './ar';
import { en } from './en';
import type { Dict, Locale } from './types';

export const dicts: Record<Locale, Dict> = { ar, en };
export const demoHref: Record<Locale, string> = {
  en: 'mailto:support@bondxtech.com?subject=BondX%20demo%20request',
  ar: 'mailto:support@bondxtech.com?subject=%D8%B9%D8%A7%D9%8A%D8%B2%20%D8%AF%D9%8A%D9%85%D9%88%20BondX',
};
export type { Dict, Locale };
