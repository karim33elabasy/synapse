'use client';

import { motion, useScroll, useSpring } from 'framer-motion';
import { X } from 'lucide-react';
import { useRef } from 'react';
import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { Item, Reveal, Stagger } from '../ui/motion';

export function Signature({ t }: { t: Dict['signature'] }) {
  const ref = useRef<HTMLOListElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start 75%', 'end 55%'] });
  const fill = useSpring(scrollYProgress, { stiffness: 120, damping: 30 });

  return (
    <section id="signature" className="section scroll-mt-20">
      <div className="container">
        <SectionHeader eyebrow={t.eyebrow} title={t.title} lead={t.lead} />
        <div className="mt-14 grid gap-6 lg:grid-cols-[1fr_1.5fr]">
          <Reveal className="card h-fit p-7 md:p-8">
            <p className="text-[13px] font-medium uppercase tracking-wider text-fg-3 rtl:normal-case rtl:tracking-normal">{t.diyLabel}</p>
            <ul className="mt-6 space-y-4">
              {t.diy.map((d) => (
                <li key={d} className="flex items-center gap-3 text-[15px] text-fg-3">
                  <span className="grid h-6 w-6 shrink-0 place-items-center rounded-full border border-line-strong">
                    <X className="h-3 w-3" />
                  </span>
                  {d}
                </li>
              ))}
            </ul>
          </Reveal>

          <div className="card overflow-hidden p-7 md:p-8">
            <div className="pointer-events-none absolute -end-32 -top-32 h-72 w-72 rounded-full bg-brand-600/20 blur-[90px]" aria-hidden />
            <p className="relative text-[13px] font-medium uppercase tracking-wider text-brand-300 rtl:normal-case rtl:tracking-normal">{t.bondxLabel}</p>
            <div className="relative mt-6">
              <div className="absolute bottom-4 start-[15px] top-4 w-px bg-line-strong" aria-hidden>
                <motion.div className="h-full w-px origin-top bg-gradient-to-b from-brand-400 to-navy-400" style={{ scaleY: fill }} />
              </div>
              <Stagger as="ol" className="space-y-8">
                {t.steps.map((s, i) => (
                  <Item as="li" key={s.title} className="relative flex gap-5">
                    <span ref={i === 0 ? undefined : undefined} className="num relative z-10 grid h-8 w-8 shrink-0 place-items-center rounded-full border border-line-strong bg-ink-850 text-xs text-fg">
                      {i + 1}
                    </span>
                    <div className="pt-0.5">
                      <h3 className="text-lg font-semibold text-fg">{s.title}</h3>
                      <p className="mt-1.5 text-[15px] leading-relaxed text-fg-2">{s.body}</p>
                    </div>
                  </Item>
                ))}
              </Stagger>
              <ol ref={ref} className="pointer-events-none absolute inset-0" aria-hidden />
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
