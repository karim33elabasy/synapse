'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { Globe, Menu, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Logo } from './Logo';
import { useT } from '@/lib/i18n';
import { APP_URL, STORE_URL, path, type PageKey } from '@/lib/site';

const PAGES: PageKey[] = ['features', 'partnership', 'about', 'contact'];

/** The same page in the other language (legal pages are English only, so Arabic falls back to the Arabic home). */
function otherLocalePath(pathname: string, toAr: boolean): string {
  const p = pathname.endsWith('/') ? pathname : `${pathname}/`;
  if (toAr) return /^\/(privacy|terms|data-deletion)\//.test(p) ? '/ar/' : `/ar${p}`;
  return p.replace(/^\/ar\//, '/') || '/';
}

export function Header() {
  const t = useT();
  const pathname = usePathname() || '/';
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  const ar = t.locale === 'ar';
  const labels = ar
    ? { login: 'تسجيل الدخول', download: 'تحميل لويندوز', primary: 'القائمة الرئيسية', mobile: 'قائمة الموبايل' }
    : { login: 'Log in', download: 'Download for Windows', primary: 'Primary', mobile: 'Mobile' };

  useEffect(() => {
    const on = () => setScrolled(window.scrollY > 8);
    on();
    window.addEventListener('scroll', on, { passive: true });
    return () => window.removeEventListener('scroll', on);
  }, []);

  useEffect(() => {
    document.body.style.overflow = open ? 'hidden' : '';
    if (open) document.body.dataset.menu = 'open';
    else delete document.body.dataset.menu;
    const esc = (e: KeyboardEvent) => e.key === 'Escape' && setOpen(false);
    window.addEventListener('keydown', esc);
    return () => {
      window.removeEventListener('keydown', esc);
      document.body.style.overflow = '';
      delete document.body.dataset.menu;
    };
  }, [open]);

  const links = PAGES.map((p) => ({ href: path(t.locale, p), label: t.nav[p as 'features' | 'partnership' | 'about' | 'contact'] }));
  const isCurrent = (href: string) => (pathname.endsWith('/') ? pathname : `${pathname}/`) === href;
  const demo = path(t.locale, 'demo');
  const switchHref = otherLocalePath(pathname, !ar);
  const solid = scrolled || open;

  const langSwitch = (cls: string) => (
    <Link href={switchHref} lang={t.nav.switchLang} hrefLang={t.nav.switchLang} onClick={() => setOpen(false)} className={cls}>
      <Globe className="size-4" strokeWidth={1.75} aria-hidden />
      {t.nav.switchLabel}
    </Link>
  );

  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 border-b transition-[background-color,border-color,backdrop-filter] duration-300 ${
        solid ? 'border-line bg-white/85 backdrop-blur-md' : 'border-transparent bg-transparent'
      } ${open ? '!bg-white' : ''}`}
    >
      <div className="container-x flex h-[72px] items-center justify-between gap-4">
        <Logo />
        <nav aria-label={labels.primary} className="hidden items-center xl:flex">
          {links.map((n) => (
            <Link
              key={n.href}
              href={n.href}
              aria-current={isCurrent(n.href) ? 'page' : undefined}
              className="whitespace-nowrap rounded-full px-3.5 py-2 text-[15px] text-muted transition-colors hover:text-ink aria-[current=page]:font-medium aria-[current=page]:text-ink"
            >
              {n.label}
            </Link>
          ))}
        </nav>
        <div className="hidden items-center gap-1 xl:flex">
          {langSwitch('inline-flex items-center gap-1.5 rounded-full px-3 py-2 text-[15px] font-medium text-muted transition-colors hover:text-ink')}
          <a href={APP_URL} rel="noopener" className="whitespace-nowrap rounded-full px-3 py-2 text-[15px] font-medium text-ink transition-colors hover:text-blue">
            {labels.login}
          </a>
          <Link href={demo} className="ms-1 inline-flex h-10 items-center whitespace-nowrap rounded-full bg-ink px-5 text-[14.5px] font-medium text-white transition-colors hover:bg-navy">
            {t.cta}
          </Link>
        </div>
        <button
          type="button"
          className="-me-2 inline-flex size-11 items-center justify-center rounded-full text-ink xl:hidden"
          aria-label={open ? t.nav.close : t.nav.open}
          aria-expanded={open}
          aria-controls="mobile-menu"
          onClick={() => setOpen((o) => !o)}
        >
          {open ? <X className="size-6" strokeWidth={1.75} /> : <Menu className="size-6" strokeWidth={1.75} />}
        </button>
      </div>
      {open && (
        <div id="mobile-menu" className="container-x h-[calc(100dvh-72px)] overflow-y-auto bg-white pb-10 pt-4 xl:hidden">
          <nav aria-label={labels.mobile} className="flex flex-col">
            {[{ href: path(t.locale, 'home'), label: t.nav.home }, ...links].map((n) => (
              <Link
                key={n.href}
                href={n.href}
                onClick={() => setOpen(false)}
                aria-current={isCurrent(n.href) ? 'page' : undefined}
                className="border-b border-line py-4 font-display text-[24px] font-semibold tracking-[-0.01em] text-ink aria-[current=page]:text-blue"
              >
                {n.label}
              </Link>
            ))}
          </nav>
          <div className="mt-8 flex flex-col gap-3">
            <Link href={demo} onClick={() => setOpen(false)} className="inline-flex h-12 items-center justify-center rounded-full bg-blue text-[15px] font-medium text-white">
              {t.cta}
            </Link>
            {langSwitch('inline-flex h-12 items-center justify-center gap-2 rounded-full border border-line text-[15px] font-medium text-ink')}
            <a href={APP_URL} rel="noopener" className="inline-flex h-12 items-center justify-center rounded-full border border-line text-[15px] font-medium text-ink">
              {labels.login}
            </a>
            <a href={STORE_URL} target="_blank" rel="noopener" className="inline-flex h-12 items-center justify-center gap-2 rounded-full border border-line text-[15px] font-medium text-ink">
              <svg aria-hidden="true" viewBox="0 0 24 24" className="size-4" fill="currentColor"><path d="M3 5.5 10.5 4.4v7H3zm8.5-1.2L21 3v8.4h-9.5zM3 12.6h7.5v7L3 18.5zm8.5 0H21V21l-9.5-1.3z"/></svg>
              {labels.download}
            </a>
          </div>
        </div>
      )}
    </header>
  );
}
