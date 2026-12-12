'use client';

import type { ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { cn } from '@/lib/utils';
import { href, type Page } from '@/lib/site';
import { CtaButton, EASE, Eyebrow, Mark, frame, useT } from './kit';

export function Footer() {
  const t = useT();
  const l = t.locale;
  const pages: [Page, string][] = [
    ['home', t.nav.home],
    ['features', t.nav.features],
    ['partnership', t.nav.partnership],
    ['about', t.nav.about],
    ['contact', t.nav.contact],
    ['demo', t.cta],
  ];
  return (
    <footer className="border-t border-line bg-white">
      <div className={cn(frame, 'grid gap-12 py-16 md:grid-cols-[1.4fr_1fr_1fr]')}>
        <div>
          <a href={href(l, 'home')} dir="ltr" aria-label={t.nav.homeLabel} className="inline-flex items-center gap-2.5 text-ink">
            <Mark className="h-6 w-auto text-navy" />
            <span className="text-[24px] font-semibold tracking-[-0.03em]">
              Bond<span className="text-brand">X</span>
            </span>
          </a>
          <p className="mt-4 max-w-[34ch] text-[15px] leading-[1.7] text-grey">{t.footer.tagline}</p>
          <p dir="ltr" className="mt-1 text-[13px] text-grey/80 rtl:text-end">
            {t.brandLine}
          </p>
          <CtaButton href={href(l, 'demo')} size="md" className="mt-7">
            {t.cta}
          </CtaButton>
        </div>
        <nav aria-label={t.footer.pages}>
          <p className="text-[13px] font-medium text-ink">{t.footer.pages}</p>
          <ul className="mt-4 grid gap-2.5">
            {pages.map(([p, label]) => (
              <li key={p}>
                <a href={href(l, p)} className="text-[15px] text-grey transition-colors hover:text-ink">
                  {label}
                </a>
              </li>
            ))}
          </ul>
        </nav>
        <nav aria-label={t.footer.legal}>
          <p className="text-[13px] font-medium text-ink">{t.footer.legal}</p>
          <ul className="mt-4 grid gap-2.5">
            <li>
              <a href={href(l, 'privacy')} className="text-[15px] text-grey transition-colors hover:text-ink">
                {t.footer.privacy}
              </a>
            </li>
            <li>
              <a href={href(l, 'deletion')} className="text-[15px] text-grey transition-colors hover:text-ink">
                {t.footer.deletion}
              </a>
            </li>
            <li>
              <a href="mailto:support@bondxtech.com" dir="ltr" className="text-[15px] text-grey transition-colors hover:text-ink">
                support@bondxtech.com
              </a>
            </li>
          </ul>
        </nav>
      </div>
      <div className="border-t border-line">
        <div className={cn(frame, 'flex flex-col justify-between gap-2 py-6 text-[13px] text-grey sm:flex-row')}>
          <p>{t.footer.rights}</p>
          <p dir="ltr">bondxtech.com</p>
        </div>
      </div>
    </footer>
  );
}

/** Hero for inner pages: text-led, with an optional object beside or below it. */
export function PageHero({
  eyebrow,
  title,
  body,
  tagline,
  cta = true,
  aside,
  children,
}: {
  eyebrow?: string;
  title: string;
  body: string;
  tagline?: string;
  cta?: boolean;
  aside?: ReactNode;
  children?: ReactNode;
}) {
  const t = useT();
  const reduce = useReducedMotion();
  const rise = (d: number) => (reduce ? {} : { initial: { opacity: 0, y: 18, filter: 'blur(6px)' }, animate: { opacity: 1, y: 0, filter: 'blur(0px)' }, transition: { duration: 0.8, delay: d, ease: EASE } });
  return (
    <section className="relative isolate overflow-hidden">
      <div aria-hidden className="pointer-events-none absolute inset-0 -z-10 bg-[radial-gradient(ellipse_60%_60%_at_80%_0%,rgb(27_82_232/0.10),transparent_70%)]" />
      <div className={cn(frame, 'grid items-center gap-12 pt-14 pb-20 sm:pt-20 lg:pb-28', aside && 'lg:grid-cols-[minmax(0,1.05fr)_minmax(0,0.95fr)]')}>
        <div>
          {eyebrow && (
            <motion.div {...rise(0.05)}>
              <Eyebrow>{eyebrow}</Eyebrow>
            </motion.div>
          )}
          <motion.h1 {...rise(0.12)} className="bx-h1 mt-7 max-w-[20ch] font-normal text-ink">
            {title}
          </motion.h1>
          <motion.p {...rise(0.22)} className="mt-7 max-w-[58ch] text-[17px] leading-[1.7] text-grey lg:text-[19px]">
            {body}
          </motion.p>
          {tagline && (
            <motion.p {...rise(0.3)} dir="ltr" className="mt-6 text-[20px] font-medium tracking-[-0.01em] text-accent rtl:text-end">
              {tagline}
            </motion.p>
          )}
          {cta && (
            <motion.div {...rise(0.36)} className="mt-9">
              <CtaButton href={href(t.locale, 'demo')}>{t.cta}</CtaButton>
            </motion.div>
          )}
          {children}
        </div>
        {aside && <motion.div {...rise(0.3)}>{aside}</motion.div>}
      </div>
    </section>
  );
}
