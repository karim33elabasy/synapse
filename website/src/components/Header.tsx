'use client';

import Link from 'next/link';
import { Menu, X } from 'lucide-react';
import { useEffect, useState } from 'react';
import { Logo } from './Logo';
import { APP_URL, DEMO_HREF, NAV, STORE_URL } from '@/lib/site';

export function Header() {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);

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

  const solid = scrolled || open;
  return (
    <header
      className={`fixed inset-x-0 top-0 z-50 border-b transition-[background-color,border-color,backdrop-filter] duration-300 ${
        solid ? 'border-line bg-white/85 backdrop-blur-md' : 'border-transparent bg-transparent'
      } ${open ? '!bg-white' : ''}`}
    >
      <div className="container-x flex h-[72px] items-center justify-between gap-6">
        <Logo />
        <nav aria-label="Primary" className="hidden items-center gap-1 lg:flex">
          {NAV.map((n) => (
            <Link key={n.href} href={n.href} className="rounded-full px-4 py-2 text-[15px] text-muted transition-colors hover:text-ink">
              {n.label}
            </Link>
          ))}
        </nav>
        <div className="hidden items-center gap-2 lg:flex">
          <a href={STORE_URL} target="_blank" rel="noopener" className="inline-flex items-center gap-1.5 rounded-full px-3 py-2 text-[15px] font-medium text-muted transition-colors hover:text-ink">
            <svg aria-hidden="true" viewBox="0 0 24 24" className="size-4" fill="currentColor"><path d="M3 5.5 10.5 4.4v7H3zm8.5-1.2L21 3v8.4h-9.5zM3 12.6h7.5v7L3 18.5zm8.5 0H21V21l-9.5-1.3z"/></svg>
            Download
          </a>
          <a href={APP_URL} rel="noopener" className="rounded-full px-4 py-2 text-[15px] font-medium text-ink transition-colors hover:text-blue">
            Log in
          </a>
          <Link href={DEMO_HREF} className="inline-flex h-10 items-center rounded-full bg-ink px-5 text-[14.5px] font-medium text-white transition-colors hover:bg-navy">
            Book a demo
          </Link>
        </div>
        <button
          type="button"
          className="-me-2 inline-flex size-11 items-center justify-center rounded-full text-ink lg:hidden"
          aria-label={open ? 'Close menu' : 'Open menu'}
          aria-expanded={open}
          aria-controls="mobile-menu"
          onClick={() => setOpen((o) => !o)}
        >
          {open ? <X className="size-6" strokeWidth={1.75} /> : <Menu className="size-6" strokeWidth={1.75} />}
        </button>
      </div>
      {open && (
        <div id="mobile-menu" className="container-x h-[calc(100dvh-72px)] overflow-y-auto bg-white pb-10 pt-4 lg:hidden">
          <nav aria-label="Mobile" className="flex flex-col">
            {NAV.map((n) => (
              <Link key={n.href} href={n.href} onClick={() => setOpen(false)} className="border-b border-line py-4 font-display text-[26px] font-semibold tracking-[-0.01em] text-ink">
                {n.label}
              </Link>
            ))}
          </nav>
          <div className="mt-8 flex flex-col gap-3">
            <Link href={DEMO_HREF} onClick={() => setOpen(false)} className="inline-flex h-12 items-center justify-center rounded-full bg-blue text-[15px] font-medium text-white">
              Book a demo
            </Link>
            <a href={APP_URL} rel="noopener" className="inline-flex h-12 items-center justify-center rounded-full border border-line text-[15px] font-medium text-ink">
              Log in
            </a>
            <a href={STORE_URL} target="_blank" rel="noopener" className="inline-flex h-12 items-center justify-center gap-2 rounded-full border border-line text-[15px] font-medium text-ink">
              <svg aria-hidden="true" viewBox="0 0 24 24" className="size-4" fill="currentColor"><path d="M3 5.5 10.5 4.4v7H3zm8.5-1.2L21 3v8.4h-9.5zM3 12.6h7.5v7L3 18.5zm8.5 0H21V21l-9.5-1.3z"/></svg>
              Download for Windows
            </a>
          </div>
        </div>
      )}
    </header>
  );
}
