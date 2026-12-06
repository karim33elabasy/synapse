'use client';

import { motion } from 'framer-motion';
import { Check, Info, RotateCcw } from 'lucide-react';
import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { EASE, Item, Reveal, Stagger } from '../ui/motion';

export function Offer({ t }: { t: Dict['offer'] }) {
  return (
    <section id="offer" className="section scroll-mt-20 overflow-hidden">
      <div className="container">
        <div className="grid items-end gap-10 lg:grid-cols-[1.4fr_1fr]">
          <SectionHeader eyebrow={t.eyebrow} title={t.title} lead={t.lead} />
          <Reveal className="flex items-end gap-4 lg:justify-end">
            <span className="font-display bg-gradient-to-b from-white to-white/15 bg-clip-text text-[160px] font-semibold tracking-[-0.04em] pe-[0.12em] ps-[0.04em] leading-[0.8] text-transparent md:text-[210px]">{t.zero}</span>
            <span className="mb-3 max-w-[8ch] text-lg leading-tight text-fg-2">{t.zeroCaption}</span>
          </Reveal>
        </div>

        <div className="relative mt-16">
          <div className="absolute inset-x-0 top-[15px] hidden h-px bg-line-strong md:block" aria-hidden>
            <motion.div
              className="h-px origin-left bg-gradient-to-r from-brand-500 via-navy-400 to-mint-400 rtl:origin-right rtl:bg-gradient-to-l"
              initial={{ scaleX: 0 }}
              whileInView={{ scaleX: 1 }}
              viewport={{ once: true, margin: '-100px' }}
              transition={{ duration: 2, ease: EASE, delay: 0.3 }}
            />
          </div>
          <Stagger as="ol" className="grid gap-8 md:grid-cols-3">
            {t.timeline.map((s, i) => (
              <Item as="li" key={s.day} className="relative">
                <span className={`relative z-10 grid h-8 w-8 place-items-center rounded-full border bg-ink-950 ${i === 2 ? 'border-mint-400/60 text-mint-400' : 'border-line-strong text-fg'}`}>
                  <span className={`h-2 w-2 rounded-full ${i === 0 ? 'bg-brand-500' : i === 1 ? 'bg-navy-400' : 'bg-mint-400'}`} />
                </span>
                <p className="num mt-5 text-[13px] text-fg-3">{s.day}</p>
                <h3 className="mt-1 text-xl font-semibold text-fg">{s.title}</h3>
                <p className="mt-2 text-[15px] leading-relaxed text-fg-2">{s.body}</p>
              </Item>
            ))}
          </Stagger>
        </div>

        <Stagger className="mt-14 grid gap-4 md:grid-cols-2">
          <Item className="flex items-start gap-4 rounded-3xl border border-mint-400/25 bg-mint-400/[0.06] p-6">
            <span className="grid h-9 w-9 shrink-0 place-items-center rounded-full bg-mint-400/15 text-mint-400"><Check className="h-4 w-4" /></span>
            <p className="pt-1 text-[17px] font-medium text-fg">{t.yes}</p>
          </Item>
          <Item className="flex items-start gap-4 rounded-3xl border border-line-strong bg-white/[0.03] p-6">
            <span className="grid h-9 w-9 shrink-0 place-items-center rounded-full bg-white/[0.06] text-fg-2"><RotateCcw className="h-4 w-4" /></span>
            <p className="pt-1 text-[17px] font-medium text-fg">{t.no}</p>
          </Item>
        </Stagger>

        <Reveal className="mt-8">
          <ul className="grid gap-3 md:grid-cols-3">
            {t.fine.map((f) => (
              <li key={f} className="flex gap-2.5 text-[13px] leading-relaxed text-fg-3">
                <Info className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                {f}
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}
