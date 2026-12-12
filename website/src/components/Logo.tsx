'use client';

import Link from 'next/link';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';

export function Mark({ className = 'h-7 w-auto' }: { className?: string }) {
  return (
    <svg viewBox="150 280 724 464" className={className} aria-hidden fill="none">
      <defs>
        <linearGradient id="lm-g" x1="644" y1="280" x2="644" y2="744" gradientUnits="userSpaceOnUse" gradientTransform="rotate(-45 644 512)">
          <stop offset="0" stopColor="#5B45E8" />
          <stop offset=".55" stopColor="#7557F2" />
          <stop offset="1" stopColor="#2377F8" />
        </linearGradient>
      </defs>
      <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="var(--logo-link, #14275A)" strokeWidth="68" />
      <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" stroke="url(#lm-g)" strokeWidth="68" />
    </svg>
  );
}

type Props = { variant?: 'full' | 'mark'; onDark?: boolean; className?: string; href?: string | null };

export function Logo({ variant = 'full', onDark = false, className = '', href }: Props) {
  const t = useT();
  const home = href === undefined ? path(t.locale, 'home') : href;
  const inner = (
    <span
      dir="ltr"
      className={`inline-flex items-center gap-2.5 ${className}`}
      style={{ ['--logo-link' as string]: onDark ? '#FFFFFF' : '#14275A' }}
    >
      <Mark className="h-[26px] w-auto" />
      {variant === 'full' && (
        <span className={`font-display text-[24px] font-extrabold leading-none tracking-[-0.018em] ${onDark ? 'text-white' : 'text-ink'}`}>
          Bond<span className="text-blue">X</span>
        </span>
      )}
    </span>
  );
  if (home === null) return inner;
  return (
    <Link href={home} aria-label={t.nav.homeLabel} className="inline-flex min-h-11 items-center">
      {inner}
    </Link>
  );
}
