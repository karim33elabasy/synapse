import type { ReactNode } from 'react';
import { Logo } from './ui/Logo';

export function LegalPage({ title, updated, children, arTitle, ar }: { title: string; updated: string; children: ReactNode; arTitle: string; ar: ReactNode }) {
  return (
    <div className="relative min-h-screen overflow-hidden">
      <div className="pointer-events-none absolute left-1/2 top-[-300px] h-[520px] w-[900px] -translate-x-1/2 rounded-full bg-[radial-gradient(closest-side,rgba(79,116,255,.14),transparent)]" aria-hidden />
      <header className="container relative flex h-20 items-center justify-between">
        <a href="/" aria-label="BondX"><Logo /></a>
        <nav className="flex gap-1 text-sm">
          <a href="/privacy/" className="rounded-full px-3 py-2 text-fg-2 hover:text-fg">Privacy</a>
          <a href="/data-deletion/" className="rounded-full px-3 py-2 text-fg-2 hover:text-fg">Data deletion</a>
        </nav>
      </header>
      <main className="container relative max-w-3xl pb-24 pt-12 md:pt-20">
        <p className="text-[13px] text-fg-3">{updated}</p>
        <h1 className="mt-3 font-display text-4xl font-semibold tracking-[-0.03em] text-fg md:text-5xl">{title}</h1>
        <div className="legal mt-10">{children}</div>
        <div className="hairline my-16" />
        <section dir="rtl" lang="ar" className="legal font-[family-name:var(--font-arabic)]">
          <h1 className="font-display text-3xl font-semibold text-fg md:text-4xl">{arTitle}</h1>
          <div className="mt-8">{ar}</div>
        </section>
      </main>
      <footer className="border-t border-line">
        <div className="container flex flex-col justify-between gap-2 py-6 text-[13px] text-fg-3 sm:flex-row">
          <p>© 2026 Bondx LLC. All rights reserved.</p>
          <p><a href="/" className="hover:text-fg">bondxtech.com</a></p>
        </div>
      </footer>
    </div>
  );
}
