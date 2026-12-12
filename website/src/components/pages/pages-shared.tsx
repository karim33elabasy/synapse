'use client';

import type { ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';

export const EASE = [0.22, 1, 0.36, 1] as const;

/** Hero shared by the inner pages: eyebrow pill, the page h1, lead, a Latin tagline and an illustration. */
export function PageHero({ eyebrow, title, body, tagline, aside, children }: { eyebrow: string; title: string; body: string; tagline: string; aside: ReactNode; children?: ReactNode }) {
  const reduce = useReducedMotion();
  const rise = (delay: number) => ({
    initial: reduce ? false : ({ opacity: 0, y: 14, filter: 'blur(6px)' } as const),
    animate: { opacity: 1, y: 0, filter: 'blur(0px)' },
    transition: { duration: 0.7, ease: EASE, delay },
  });
  return (
    <section className="relative isolate overflow-clip pb-16 pt-[112px] lg:pb-24 lg:pt-[148px]">
      <div aria-hidden className="hair-grid absolute inset-0 -z-10 [mask-image:radial-gradient(ellipse_70%_70%_at_72%_45%,#000_10%,transparent_75%)] rtl:[mask-image:radial-gradient(ellipse_70%_70%_at_28%_45%,#000_10%,transparent_75%)]" />
      <div className="container-x grid items-center gap-12 lg:grid-cols-12 lg:gap-8">
        <div className="lg:col-span-7">
          <motion.p {...rise(0)} className="eyebrow inline-flex items-center gap-2.5 rounded-full border border-line bg-white px-3.5 py-1.5">
            <span aria-hidden className="size-1.5 rounded-full bg-blue" />
            {eyebrow}
          </motion.p>
          <motion.h1 {...rise(0.06)} className="mt-6 max-w-[16ch] text-balance font-display text-[clamp(40px,6vw,76px)] font-semibold leading-[1.04] tracking-[-0.018em] rtl:leading-[1.25] rtl:tracking-normal">
            {title}
          </motion.h1>
          <motion.p {...rise(0.14)} className="mt-6 max-w-[52ch] text-[17px] leading-relaxed text-muted lg:mt-8 lg:text-[19px]">
            {body}
          </motion.p>
          <motion.p {...rise(0.22)} className="mt-7 flex items-center gap-3">
            <span aria-hidden className="h-px w-10 bg-gradient-to-r from-blue to-violet rtl:bg-gradient-to-l" />
            <span dir="ltr" className="bg-gradient-to-r from-blue to-violet bg-clip-text font-display text-[20px] font-semibold tracking-[-0.01em] text-transparent sm:text-[22px]">
              {tagline}
            </span>
          </motion.p>
          {children && <motion.div {...rise(0.3)}>{children}</motion.div>}
        </div>
        <motion.div
          className="lg:col-span-5"
          initial={reduce ? false : { opacity: 0, scale: 0.96 }}
          animate={{ opacity: 1, scale: 1 }}
          transition={{ duration: 0.9, ease: EASE, delay: 0.15 }}
        >
          {aside}
        </motion.div>
      </div>
    </section>
  );
}

/** Small "Illustrative" tag for symbolic visuals. */
export function IllustrativeTag({ children, onDark = false }: { children: ReactNode; onDark?: boolean }) {
  return (
    <span className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 font-mono text-[10.5px] uppercase tracking-[0.08em] rtl:font-sans rtl:text-[12px] rtl:tracking-normal ${onDark ? 'border-white/15 text-white/60' : 'border-line bg-page text-muted'}`}>
      <span aria-hidden className={`size-1 rounded-full ${onDark ? 'bg-cyan' : 'bg-violet'}`} />
      {children}
    </span>
  );
}
