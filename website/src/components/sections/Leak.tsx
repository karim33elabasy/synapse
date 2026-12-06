'use client';

import { motion } from 'framer-motion';
import { ShieldCheck } from 'lucide-react';
import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { EASE, Item, Reveal, Stagger } from '../ui/motion';

function Drip({ delay }: { delay: number }) {
  return (
    <span className="relative block h-10 w-px bg-gradient-to-b from-amber-400/40 to-transparent" aria-hidden>
      <motion.span
        className="absolute -start-[3px] top-0 h-[7px] w-[7px] rounded-full bg-amber-400 shadow-[0_0_10px_rgba(255,200,87,.8)]"
        animate={{ y: [0, 36], opacity: [0, 1, 0] }}
        transition={{ duration: 1.8, delay, repeat: Infinity, repeatDelay: 1.2, ease: 'easeIn' }}
      />
    </span>
  );
}

export function Leak({ t }: { t: Dict['leak'] }) {
  return (
    <section id="leak" className="section scroll-mt-20">
      <div className="container">
        <SectionHeader eyebrow={t.eyebrow} title={t.title} lead={t.lead} />

        <div className="relative mt-16">
          {/* pipe */}
          <div className="absolute inset-x-0 top-[27px] hidden h-px bg-line-strong lg:block" aria-hidden>
            <motion.div
              className="h-px origin-left bg-gradient-to-r from-navy-500 via-navy-400 to-mint-400 rtl:origin-right rtl:bg-gradient-to-l"
              initial={{ scaleX: 0 }}
              whileInView={{ scaleX: 1 }}
              viewport={{ once: true, margin: '-120px' }}
              transition={{ duration: 2.4, ease: EASE, delay: 0.4 }}
            />
          </div>
          <Stagger as="ol" className="grid gap-4 sm:grid-cols-2 lg:grid-cols-6 lg:gap-3">
            {t.stages.map((s, i) => (
              <Item as="li" key={s.stage} className="relative">
                <div className="relative z-10 flex h-14 items-center gap-3 rounded-2xl border border-line-strong bg-ink-850 px-4">
                  <span className="num text-xs text-fg-3">0{i + 1}</span>
                  <span className="text-[15px] font-medium text-fg">{s.stage}</span>
                </div>
                <div className="ps-7">
                  <Drip delay={i * 0.35} />
                </div>
                <p className="rounded-2xl border border-amber-400/15 bg-amber-400/[0.04] p-4 text-[14px] leading-relaxed text-fg-2">{s.leak}</p>
              </Item>
            ))}
          </Stagger>
        </div>

        <Reveal className="mt-10 flex flex-col gap-4 rounded-3xl border border-mint-400/20 bg-gradient-to-r from-mint-400/[0.07] to-transparent p-6 sm:flex-row sm:items-center sm:justify-between md:p-7 rtl:bg-gradient-to-l">
          <p className="flex items-center gap-3 text-lg font-medium text-fg md:text-xl">
            <ShieldCheck className="h-6 w-6 shrink-0 text-mint-400" />
            {t.outcome}
          </p>
          <p className="text-[12px] text-fg-3">{t.note}</p>
        </Reveal>
      </div>
    </section>
  );
}
