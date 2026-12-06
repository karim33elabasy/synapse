'use client';

import clsx from 'clsx';
import { AnimatePresence, motion } from 'framer-motion';
import { Menu, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import type { Dict } from '@/content';
import { Button } from '../ui/Button';
import { Logo } from '../ui/Logo';

export function Nav({ t, demo, home }: { t: Dict['nav']; demo: string; home: string }) {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  useEffect(() => {
    const on = () => setScrolled(window.scrollY > 12);
    on();
    window.addEventListener('scroll', on, { passive: true });
    return () => window.removeEventListener('scroll', on);
  }, []);

  return (
    <header className="fixed inset-x-0 top-0 z-50 px-3 pt-3">
      <nav
        className={clsx(
          'mx-auto flex h-14 max-w-[1200px] items-center justify-between rounded-full ps-5 pe-2 transition-all duration-300 ease-out',
          scrolled ? 'border border-line-strong bg-ink-900/70 backdrop-blur-xl shadow-[0_8px_40px_-12px_rgba(0,0,0,.8)]' : 'border border-transparent',
        )}
      >
        <a href={home} aria-label="BondX" className="shrink-0">
          <Logo />
        </a>
        <ul className="hidden items-center gap-1 md:flex">
          {t.links.map((l) => (
            <li key={l.href}>
              <a href={l.href} className="rounded-full px-3.5 py-2 text-sm text-fg-2 transition-colors hover:text-fg">
                {l.label}
              </a>
            </li>
          ))}
        </ul>
        <div className="flex items-center gap-1.5">
          <a href={t.switchHref} className="rounded-full px-3 py-2 text-sm text-fg-2 transition-colors hover:text-fg" hrefLang={t.switchHref === '/' ? 'en' : 'ar'}>
            {t.switchLabel}
          </a>
          <Button href={demo} className="hidden sm:inline-flex">{t.cta}</Button>
          <button onClick={() => setOpen(true)} className="grid h-10 w-10 place-items-center rounded-full text-fg md:hidden" aria-label={t.menu}>
            <Menu className="h-5 w-5" />
          </button>
        </div>
      </nav>
      <AnimatePresence>
        {open && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-50 bg-ink-950/95 backdrop-blur-xl md:hidden"
          >
            <div className="flex h-[68px] items-center justify-between px-8">
              <Logo />
              <button onClick={() => setOpen(false)} className="grid h-10 w-10 place-items-center rounded-full" aria-label={t.close}>
                <X className="h-5 w-5" />
              </button>
            </div>
            <motion.ul
              className="mt-8 space-y-1 px-8"
              initial="h"
              animate="s"
              variants={{ h: {}, s: { transition: { staggerChildren: 0.05 } } }}
            >
              {t.links.map((l) => (
                <motion.li key={l.href} variants={{ h: { opacity: 0, y: 10 }, s: { opacity: 1, y: 0 } }}>
                  <a href={l.href} onClick={() => setOpen(false)} className="block py-3 font-display text-3xl font-semibold text-fg">
                    {l.label}
                  </a>
                </motion.li>
              ))}
            </motion.ul>
            <div className="mt-10 px-8">
              <Button href={demo} size="lg" arrow className="w-full">{t.cta}</Button>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </header>
  );
}
