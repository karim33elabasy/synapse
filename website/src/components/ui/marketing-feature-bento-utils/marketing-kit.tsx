'use client';

import type { ElementType, ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { cn } from '@/lib/utils';

/** BondX tokens under the names the 21st.dev bento expects. */
export const BLOCK_TOKENS = {
  '--bjork-bg': '#f5f7fb',
  '--bjork-surface': '#ffffff',
  '--bjork-panel': '#f7f9fc',
  '--bjork-surface-active': '#f1f4f9',
  '--bjork-border': '#e3e7ef',
  '--bjork-border-strong': '#cfd5e1',
  '--bjork-text': '#0b1736',
  '--bjork-text-medium': '#3b4562',
  '--bjork-text-muted': '#5d6681',
  '--bjork-text-soft': '#7f88a2',
  '--bjork-text-faint': '#c6cddb',
  '--bjork-accent': '#1b52e8',
  '--bjork-accent-soft': 'rgb(27 82 232 / 0.1)',
  '--bjork-brand': '#e3192c',
  '--bjork-ring-offset': '#f5f7fb',
  '--bjork-shadow-panel': '0 1px 2px rgb(11 23 54 / 0.04), 0 18px 40px -28px rgb(11 23 54 / 0.28)',
  '--bjork-shadow-menu': '0 1px 2px rgb(11 23 54 / 0.05), 0 10px 24px -14px rgb(11 23 54 / 0.25)',
} as Record<string, string>;

export const blockFrame = 'mx-auto w-full max-w-360 px-5 sm:px-8 lg:px-14';

export type BlockLink = { label: string; href: string };

export const useBlockReducedMotion = () => useReducedMotion() ?? false;

export const EASE = [0.22, 1, 0.36, 1] as const;

/** Scroll-triggered entrance: fade and rise once, as the guide asks. */
export function Reveal({
  as = 'div',
  delay = 0,
  className,
  children,
}: {
  as?: 'div' | 'li' | 'section';
  delay?: number;
  className?: string;
  children: ReactNode;
}) {
  const reduce = useBlockReducedMotion();
  const Tag = (as === 'li' ? motion.li : as === 'section' ? motion.section : motion.div) as ElementType;
  return (
    <Tag
      className={className}
      initial={reduce ? false : { opacity: 0, y: 22 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, amount: 0.25 }}
      transition={{ duration: 0.8, ease: EASE, delay }}
    >
      {children}
    </Tag>
  );
}

export function SectionHeader({ id, eyebrow, title }: { id: string; eyebrow?: string; title: ReactNode }) {
  return (
    <Reveal>
      {eyebrow ? (
        <p className="inline-flex items-center gap-2.5 text-[14px] font-medium text-[color:var(--bjork-text-muted)]">
          <span aria-hidden className="h-px w-6 bg-[color:var(--bjork-brand)]" />
          {eyebrow}
        </p>
      ) : null}
      <h2
        id={id}
        className="mt-4 max-w-[18ch] text-balance text-[clamp(2rem,1.2rem+2.6vw,3.4rem)] font-normal leading-[1.08] tracking-[-0.03em] text-[color:var(--bjork-text)] rtl:max-w-[20ch] rtl:font-semibold rtl:leading-[1.3] rtl:tracking-normal"
      >
        {title}
      </h2>
    </Reveal>
  );
}

export function CtaLink({ link, className }: { link: BlockLink; className?: string }) {
  return (
    <a
      href={link.href}
      className={cn(
        'inline-flex h-12 items-center rounded-full border border-[color:var(--bjork-border-strong)] bg-white/70 px-6 text-[15px] text-[color:var(--bjork-text)] transition-colors duration-200 hover:border-[color:var(--bjork-text)]',
        className,
      )}
    >
      {link.label}
    </a>
  );
}
