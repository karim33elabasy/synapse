'use client';

import { useEffect, useRef, useState } from 'react';
import { motion, useInView, useReducedMotion } from 'motion/react';
import { Check, Minus } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { cn } from '@/lib/utils';
import { Mark } from '../Logo';
import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';
import { Bi, EASE, Fwd } from './homeB-kit';

/** 05. Beyond Traditional Software: what a classic system does, and where Bondx goes further. */
export function Beyond() {
  const t = useT().beyond;
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const seen = useInView(ref, { once: true, amount: 0.25 });
  const inView = useInView(ref, { amount: 0.4 });
  const [row, setRow] = useState(0);
  const [held, setHeld] = useState(false);
  const n = t.pairs.length;

  // Walks down the rows by itself while on screen; a pointer or the keyboard takes over.
  useEffect(() => {
    if (held || reduce || !inView) return;
    const id = window.setInterval(() => setRow((r) => (r + 1) % n), 2600);
    return () => window.clearInterval(id);
  }, [held, reduce, inView, n]);

  const lit = seen || !!reduce;

  return (
    <Section id="beyond" className="border-t border-line bg-white">
      <div className="grid gap-8 lg:grid-cols-12 lg:items-end lg:gap-16">
        <SectionHead className="lg:col-span-7" eyebrow={t.eyebrow} title={t.title} />
        <Reveal className="lg:col-span-5" delay={0.1}>
          <p className="max-w-[52ch] text-[17px] leading-relaxed text-muted">{t.body}</p>
        </Reveal>
      </div>

      <div ref={ref} className="relative mt-12 lg:mt-16" onPointerLeave={() => setHeld(false)}>
        {/* column heads */}
        <div className="grid grid-cols-2 gap-3 md:grid-cols-[1fr_72px_1fr] md:gap-0">
          <Reveal className="rounded-card border border-line bg-page p-4 md:rounded-b-none md:border-b-0 md:px-8 md:pb-5 md:pt-7">
            <p className="eyebrow"><Bi>{t.left.kicker}</Bi></p>
            <p className="mt-2 font-display text-[16px] font-semibold leading-tight tracking-[-0.01em] text-ink/70 md:text-[22px]"><Bi>{t.left.title}</Bi></p>
            <p className="mt-1.5 text-[13px] text-muted md:text-[14px]"><Bi>{t.left.focus}</Bi></p>
          </Reveal>
          <div aria-hidden className="hidden md:block" />
          <Reveal delay={0.08} className="relative overflow-hidden rounded-card border border-blue/30 bg-gradient-to-b from-tint to-white p-4 md:rounded-b-none md:border-b-0 md:px-8 md:pb-5 md:pt-7">
            <Mark className="absolute end-6 top-7 hidden h-6 w-auto md:block" />
            <p className="eyebrow !text-blue"><Bi>{t.right.kicker}</Bi></p>
            <p className="mt-2 font-display text-[16px] font-semibold leading-tight tracking-[-0.01em] text-ink md:text-[22px]"><Bi>{t.right.title}</Bi></p>
            <p className="mt-1.5 text-[13px] text-blue md:text-[14px]"><Bi>{t.right.focus}</Bi></p>
          </Reveal>
        </div>

        {/* the five pairs */}
        <ol className="mt-3 grid gap-3 md:mt-0 md:gap-0">
          {t.pairs.map(([a, b], i) => {
            const on = row === i;
            const shown = lit;
            return (
              <li
                key={a}
                onPointerEnter={() => {
                  setHeld(true);
                  setRow(i);
                }}
                className="grid overflow-hidden rounded-card border border-line md:grid-cols-[1fr_72px_1fr] md:overflow-visible md:rounded-none md:border-0"
              >
                {/* traditional */}
                <div className={cn('flex items-center gap-3 bg-page px-4 py-3.5 transition-colors duration-500 md:border-x md:border-t md:border-line md:px-8 md:py-5', on ? 'text-ink/80' : 'text-muted')}>
                  <Minus aria-hidden className="size-4 shrink-0 text-muted/60" strokeWidth={1.6} />
                  <span className="sr-only">{t.left.kicker}: </span>
                  <span className="text-[14.5px] leading-snug md:text-[16.5px]">{a}</span>
                </div>

                {/* the bridge between the two */}
                <div aria-hidden className="relative hidden items-center md:flex">
                  <span className="h-px w-full bg-line" />
                  <motion.span
                    className="absolute inset-x-0 h-[2px] origin-left bg-gradient-to-r from-blue/20 to-blue rtl:origin-right rtl:bg-gradient-to-l"
                    initial={false}
                    animate={{ scaleX: on ? 1 : 0, opacity: on ? 1 : 0 }}
                    transition={{ duration: reduce ? 0 : 0.55, ease: EASE }}
                  />
                  <span className="absolute inset-0 grid place-items-center">
                  <motion.span
                      className="grid size-7 place-items-center rounded-full border border-blue/30 bg-white text-blue shadow-[0_6px_16px_-8px_rgb(45_116_245/0.8)]"
                      initial={false}
                      animate={{ scale: on ? 1 : 0.5, opacity: on ? 1 : 0 }}
                      transition={{ duration: reduce ? 0 : 0.35, delay: on && !reduce ? 0.2 : 0 }}
                    >
                      <Fwd className="size-3.5" />
                    </motion.span>
                  </span>
                </div>

                {/* Bondx */}
                <motion.div
                  initial={false}
                  animate={{ opacity: shown ? 1 : 0.25 }}
                  transition={{ duration: reduce ? 0 : 0.7, delay: reduce ? 0 : 0.15 + i * 0.14, ease: EASE }}
                  className={cn(
                    'relative flex items-center gap-3 border-t border-line px-4 py-3.5 transition-[background-color,box-shadow] duration-500 md:border-x md:border-t md:border-blue/30 md:border-t-blue/15 md:px-8 md:py-5',
                    on ? 'bg-tint md:shadow-[0_18px_40px_-28px_rgb(45_116_245/0.9)]' : 'bg-white md:bg-[#f7f9ff]',
                  )}
                >
                  <span aria-hidden className={cn('absolute inset-y-0 start-0 w-[3px] origin-top bg-blue transition-transform duration-500', on ? 'scale-y-100' : 'scale-y-0')} />
                  <span className={cn('grid size-6 shrink-0 place-items-center rounded-full transition-colors duration-500', on ? 'bg-blue text-white' : 'bg-blue/10 text-blue')}>
                    <Check aria-hidden className="size-3.5" strokeWidth={2.4} />
                  </span>
                  <span className="sr-only">{t.right.kicker}: </span>
                  <span className={cn('text-[15px] font-medium leading-snug transition-colors duration-500 md:text-[16.5px]', on ? 'text-ink' : 'text-ink/75')}>{b}</span>
                </motion.div>
              </li>
            );
          })}
        </ol>

        {/* column feet */}
        <div className="mt-3 grid grid-cols-2 gap-3 md:mt-0 md:grid-cols-[1fr_72px_1fr] md:gap-0">
          <p className="rounded-card border border-line bg-page px-4 py-3.5 text-[13.5px] font-medium text-muted md:rounded-t-none md:px-8 md:py-5 md:text-[15px]"><Bi>{t.left.foot}</Bi></p>
          <div aria-hidden className="hidden md:block" />
          <p className="rounded-card border border-blue/30 bg-gradient-to-r from-blue to-violet px-4 py-3.5 font-display text-[13.5px] font-semibold text-white md:rounded-t-none md:px-8 md:py-5 md:text-[17px]"><Bi>{t.right.foot}</Bi></p>
        </div>
      </div>

      <Reveal className="mt-10 lg:mt-14">
        <p className="max-w-[60ch] text-balance font-display text-[20px] font-medium leading-snug tracking-[-0.01em] text-ink lg:text-[24px]">{t.closing}</p>
      </Reveal>
    </Section>
  );
}
