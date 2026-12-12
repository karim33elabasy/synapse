'use client';

import type { ElementType, PointerEvent, ReactNode } from 'react';
import { createContext, useContext } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowRight } from 'lucide-react';
import { cn } from '@/lib/utils';
import type { Site } from '@/content/site-en';

export const EASE = [0.22, 1, 0.36, 1] as const;
export const frame = 'mx-auto w-full max-w-360 px-5 sm:px-8 lg:px-14';

/* ---------- Copy context: one site dictionary per page ---------- */
const SiteContext = createContext<Site | null>(null);
export const SiteProvider = ({ t, children }: { t: Site; children: ReactNode }) => (
  <SiteContext.Provider value={t}>{children}</SiteContext.Provider>
);
export const useT = () => {
  const t = useContext(SiteContext);
  if (!t) throw new Error('Site copy missing');
  return t;
};

/* ---------- Motion ---------- */
export function Reveal({
  as = 'div',
  delay = 0,
  y = 22,
  className,
  children,
}: {
  as?: 'div' | 'li' | 'section' | 'p' | 'span';
  delay?: number;
  y?: number;
  className?: string;
  children: ReactNode;
}) {
  const reduce = useReducedMotion();
  const Tag = (motion as unknown as Record<string, ElementType>)[as];
  return (
    <Tag
      className={className}
      initial={reduce ? false : { opacity: 0, y, filter: 'blur(6px)' }}
      whileInView={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
      viewport={{ once: true, amount: 0.2 }}
      transition={{ duration: 0.8, ease: EASE, delay }}
    >
      {children}
    </Tag>
  );
}

/* ---------- Layout ---------- */
export function Section({
  id,
  tone = 'light',
  className,
  children,
  label,
}: {
  id?: string;
  tone?: 'light' | 'white' | 'dark';
  className?: string;
  children: ReactNode;
  label?: string;
}) {
  return (
    <section
      id={id}
      aria-labelledby={label}
      className={cn(
        'relative isolate scroll-mt-24 overflow-hidden py-22 sm:py-28 lg:py-32',
        tone === 'dark' && 'bx-dark',
        tone === 'white' && 'bg-white',
        className,
      )}
    >
      {tone === 'dark' && <div aria-hidden className="bx-dark-grid pointer-events-none absolute inset-0 -z-10" />}
      {children}
    </section>
  );
}

export function Eyebrow({ children, tone = 'light', className }: { children: ReactNode; tone?: 'light' | 'dark'; className?: string }) {
  return (
    <p
      dir="ltr"
      className={cn(
        'inline-flex items-center gap-2.5 rounded-full border py-1.5 ps-3 pe-4 text-[13px] font-medium tracking-[0.01em]',
        tone === 'dark' ? 'border-white/12 bg-white/5 text-white/75' : 'border-line bg-white/70 text-grey',
        className,
      )}
    >
      <span aria-hidden className="relative grid size-2 place-items-center">
        <span className="bx-pulse absolute size-2 rounded-full bg-accent/40" />
        <span className="size-1.5 rounded-full bg-accent" />
      </span>
      {children}
    </p>
  );
}

export function Head({
  id,
  eyebrow,
  title,
  body,
  tone = 'light',
  center,
  className,
}: {
  id: string;
  eyebrow?: string;
  title: ReactNode;
  body?: ReactNode;
  tone?: 'light' | 'dark';
  center?: boolean;
  className?: string;
}) {
  return (
    <div className={cn(center && 'mx-auto flex flex-col items-center text-center', className)}>
      {eyebrow && (
        <Reveal>
          <Eyebrow tone={tone}>{eyebrow}</Eyebrow>
        </Reveal>
      )}
      <Reveal delay={0.06}>
        <h2 id={id} className={cn('bx-h2 mt-6 max-w-[22ch] font-normal', tone === 'dark' ? 'text-white' : 'text-ink')}>
          {title}
        </h2>
      </Reveal>
      {body && (
        <Reveal delay={0.12}>
          <p className={cn('mt-6 max-w-[60ch] text-[17px] leading-[1.7] lg:text-[18px]', tone === 'dark' ? 'text-white/65' : 'text-grey')}>{body}</p>
        </Reveal>
      )}
    </div>
  );
}

/* ---------- Actions ---------- */
export function Arrow({ className }: { className?: string }) {
  return <ArrowRight aria-hidden className={cn('size-4 shrink-0 transition-transform duration-200 rtl:-scale-x-100', className)} strokeWidth={1.8} />;
}

export function CtaButton({ href, children, size = 'lg', className }: { href: string; children: ReactNode; size?: 'md' | 'lg'; className?: string }) {
  return (
    <a
      href={href}
      className={cn(
        'bx-cta group inline-flex items-center gap-2.5 rounded-full font-medium focus-visible:outline-2 focus-visible:outline-offset-3',
        size === 'lg' ? 'h-14 px-7 text-[16px]' : 'h-12 px-6 text-[15px]',
        className,
      )}
    >
      {children}
      <Arrow className="group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
    </a>
  );
}

export function GhostLink({ href, children, tone = 'light', className }: { href: string; children: ReactNode; tone?: 'light' | 'dark'; className?: string }) {
  return (
    <a
      href={href}
      className={cn(
        'group inline-flex h-12 items-center gap-2.5 rounded-full border px-6 text-[15px] transition-colors duration-200',
        tone === 'dark' ? 'border-white/15 text-white hover:border-white/40' : 'border-line bg-white/70 text-ink hover:border-ink/40',
        className,
      )}
    >
      {children}
      <Arrow className="group-hover:translate-x-0.5 rtl:group-hover:-translate-x-0.5" />
    </a>
  );
}

/* ---------- Pointer spotlight (cards follow the cursor) ---------- */
export const spot = (e: PointerEvent<HTMLElement>) => {
  const el = e.currentTarget;
  const r = el.getBoundingClientRect();
  el.style.setProperty('--x', `${e.clientX - r.left}px`);
  el.style.setProperty('--y', `${e.clientY - r.top}px`);
};

export function Tag({ children, tone = 'light', className }: { children: ReactNode; tone?: 'light' | 'dark' | 'accent' | 'brand' | 'mint'; className?: string }) {
  return (
    <span
      className={cn(
        'inline-flex items-center rounded-full px-2.5 py-1 text-[12px] font-medium leading-none',
        tone === 'light' && 'bg-ink/5 text-grey',
        tone === 'dark' && 'bg-white/8 text-white/70',
        tone === 'accent' && 'bg-accent/10 text-accent',
        tone === 'brand' && 'bg-brand/10 text-brand',
        tone === 'mint' && 'bg-mint/12 text-[#0b8a63]',
        className,
      )}
    >
      {children}
    </span>
  );
}

/** Latin terms inside Arabic copy stay readable: isolate them. */
export const Ltr = ({ children, className }: { children: ReactNode; className?: string }) => (
  <bdi dir="ltr" className={className}>
    {children}
  </bdi>
);

export function Mark({ className }: { className?: string }) {
  return (
    <svg viewBox="-28 -18 56 36" className={className} aria-hidden>
      <path d="M -1.94 -15.96 A 17.6 17.6 0 1 0 -1.94 15.96 A 19.55 19.55 0 0 1 -1.94 -15.96 Z" fill="currentColor" />
      <circle cx="9.35" cy="0" r="17.6" fill="#E3192C" />
    </svg>
  );
}
