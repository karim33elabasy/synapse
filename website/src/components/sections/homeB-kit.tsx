'use client';

import Link from 'next/link';
import type { ReactNode } from 'react';
import { ArrowRight } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';
import { cn } from '@/lib/utils';

export const EASE = [0.22, 1, 0.36, 1] as const;

/** Arrow that points "forward" in both directions of reading. */
export function Fwd({ className }: { className?: string }) {
  return <ArrowRight aria-hidden strokeWidth={1.8} className={cn('size-4 rtl:-scale-x-100', className)} />;
}

/** The primary call to action: "Book a Free Demo". */
export function DemoButton({ className, large = false }: { className?: string; large?: boolean }) {
  const t = useT();
  return (
    <Link
      href={path(t.locale, 'demo')}
      className={cn(
        'group inline-flex items-center gap-2.5 rounded-full bg-blue font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_14px_30px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0]',
        large ? 'h-14 px-9 text-[16px]' : 'h-12 px-7 text-[15px]',
        className,
      )}
    >
      {t.cta}
      <Fwd className="transition-transform duration-300 group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
    </Link>
  );
}

/** Quiet text link with an arrow. */
export function TextLink({ href, children, className }: { href: string; children: ReactNode; className?: string }) {
  return (
    <Link href={href} className={cn('group inline-flex min-h-11 items-center gap-2 text-[15px] font-medium text-blue', className)}>
      <span className="underline decoration-blue/30 underline-offset-4 transition-colors group-hover:decoration-blue">{children}</span>
      <Fwd className="transition-transform duration-300 group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
    </Link>
  );
}

/** Small "Illustrative" tag for product visuals with sample data. */
export function Illustrative({ className }: { className?: string }) {
  const t = useT();
  return (
    <span className={cn('inline-flex items-center gap-1.5 rounded-full border border-line bg-white px-2.5 py-1 font-mono text-[10.5px] uppercase tracking-[0.08em] text-muted', className)}>
      <span aria-hidden className="size-1.5 rounded-full bg-cyan" />
      {t.illustrative}
    </span>
  );
}

/** Inline text that may be Latin inside an Arabic page: keeps its own direction, takes the block's alignment. */
export function Bi({ children }: { children: ReactNode }) {
  return <span dir="auto">{children}</span>;
}
