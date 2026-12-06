'use client';

import { AnimatePresence, motion } from 'framer-motion';
import { Plus } from 'lucide-react';
import { useState } from 'react';
import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { EASE, Reveal } from '../ui/motion';

export function Faq({ t }: { t: Dict['faq'] }) {
  const [open, setOpen] = useState<number | null>(0);
  return (
    <section id="faq" className="section scroll-mt-20">
      <div className="container grid gap-12 lg:grid-cols-[1fr_1.6fr]">
        <SectionHeader eyebrow={t.eyebrow} title={t.title} />
        <Reveal>
          <ul className="divide-y divide-white/[0.07] border-y border-line">
            {t.items.map((it, i) => {
              const isOpen = open === i;
              return (
                <li key={it.q}>
                  <button
                    className="flex w-full items-center justify-between gap-6 py-5 text-start"
                    onClick={() => setOpen(isOpen ? null : i)}
                    aria-expanded={isOpen}
                  >
                    <span className="text-[17px] font-medium text-fg">{it.q}</span>
                    <motion.span animate={{ rotate: isOpen ? 45 : 0 }} transition={{ duration: 0.25 }} className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-line-strong text-fg-2">
                      <Plus className="h-4 w-4" />
                    </motion.span>
                  </button>
                  <AnimatePresence initial={false}>
                    {isOpen && (
                      <motion.div
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.35, ease: EASE }}
                        className="overflow-hidden"
                      >
                        <p className="max-w-2xl pb-6 text-[15px] leading-relaxed text-fg-2">{it.a}</p>
                      </motion.div>
                    )}
                  </AnimatePresence>
                </li>
              );
            })}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}
