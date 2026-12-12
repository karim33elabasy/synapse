import type { Locale, Page } from '@/lib/site';
import { href } from '@/lib/site';
import type { Site } from './site-en';

export type StageCopy = { title: string; items: string[] };

export type HeroCopy = {
  locale: Locale;
  nav: {
    links: { href: string; label: string; current: boolean }[];
    cta: string;
    switchLabel: string;
    switchHref: string;
    switchLang: string;
    home: string;
    homeHref: string;
    open: string;
    close: string;
  };
  eyebrow: string;
  headline: string[];
  body: string;
  primaryCta: string;
  secondaryCta: string;
  secondaryHref: string;
  demoHref: string;
  facts: { value: string; label: string; icon: 'wallet' | 'calendar' | 'wifi' }[];
  stages: StageCopy[];
  stagesLabel: string;
  hintHover: string;
  hintTap: string;
  coreLabel: string;
  openLabel: string;
};

const NAV: Page[] = ['home', 'features', 'partnership', 'about', 'contact'];

/** The hero/nav copy for one page of one locale, built from the site copy. */
export function heroCopy(t: Site, page: Page): HeroCopy {
  const l = t.locale;
  const other: Locale = l === 'en' ? 'ar' : 'en';
  return {
    locale: l,
    nav: {
      links: NAV.map(p => ({ href: href(l, p), label: t.nav[p as keyof typeof t.nav] as string, current: p === page })),
      cta: t.cta,
      switchLabel: t.nav.switchLabel,
      switchHref: href(other, page),
      switchLang: t.nav.switchLang,
      home: t.nav.homeLabel,
      homeHref: href(l, 'home'),
      open: t.nav.open,
      close: t.nav.close,
    },
    eyebrow: t.hero.eyebrow,
    headline: t.hero.headline,
    body: t.hero.body,
    primaryCta: t.cta,
    secondaryCta: t.hero.secondary,
    secondaryHref: '#journey',
    demoHref: href(l, 'demo'),
    facts: t.hero.facts,
    stages: t.hero.stages,
    stagesLabel: t.hero.stagesLabel,
    hintHover: t.hero.hintHover,
    hintTap: t.hero.hintTap,
    coreLabel: t.hero.coreLabel,
    openLabel: t.hero.openLabel,
  };
}
