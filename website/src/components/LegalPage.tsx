import type { ReactNode } from 'react';

function Mark() {
  return (
    <svg viewBox="-28 -18 56 36" className="h-6 w-auto" aria-hidden>
      <path d="M -1.94 -15.96 A 17.6 17.6 0 1 0 -1.94 15.96 A 19.55 19.55 0 0 1 -1.94 -15.96 Z" fill="#06215F" />
      <circle cx="9.35" cy="0" r="17.6" fill="#E3192C" />
    </svg>
  );
}

export function LegalPage({ title, updated, children, arTitle, ar }: { title: string; updated: string; children: ReactNode; arTitle: string; ar: ReactNode }) {
  return (
    <div className="min-h-screen bg-page">
      <header className="border-b border-ink/7">
        <div className="mx-auto flex h-18 max-w-5xl items-center justify-between px-5 sm:px-8">
          <a href="/" aria-label="BondX home" className="flex items-center gap-2.5 text-ink">
            <Mark />
            <span className="text-[22px] font-semibold tracking-[-0.03em]">
              Bond<span className="text-brand">X</span>
            </span>
          </a>
          <nav aria-label="Legal" className="flex gap-1 text-[15px]">
            <a href="/privacy/" className="rounded-full px-3 py-2 text-grey transition-colors hover:text-ink">Privacy</a>
            <a href="/data-deletion/" className="rounded-full px-3 py-2 text-grey transition-colors hover:text-ink">Data deletion</a>
          </nav>
        </div>
      </header>

      <main className="mx-auto max-w-3xl px-5 pb-28 pt-14 sm:px-8 md:pt-20">
        <p className="text-[14px] text-grey">{updated}</p>
        <h1 className="mt-3 text-[40px] font-medium leading-[1.08] tracking-[-0.03em] text-ink md:text-[52px]">{title}</h1>
        <div className="legal mt-10">{children}</div>

        <hr className="my-16 border-line" />

        <section dir="rtl" lang="ar" className="legal">
          <h1 className="text-[32px] font-semibold leading-[1.3] text-ink md:text-[40px]">{arTitle}</h1>
          <div className="mt-8">{ar}</div>
        </section>
      </main>

      <footer className="border-t border-ink/7">
        <div className="mx-auto flex max-w-5xl flex-col justify-between gap-2 px-5 py-6 text-[14px] text-grey sm:flex-row sm:px-8">
          <p>© 2026 Bondx LLC. All rights reserved.</p>
          <a href="/" className="transition-colors hover:text-ink">bondxtech.com</a>
        </div>
      </footer>
    </div>
  );
}
