'use client';

import { motion } from 'framer-motion';
import { Check } from 'lucide-react';
import type { Dict } from '@/content';
import { Button, Eyebrow } from '../ui/Button';
import { EASE } from '../ui/motion';
import { RevenueConsole } from './RevenueConsole';

function Words({ text, delay, className }: { text: string; delay: number; className?: string }) {
  return (
    <span className={className}>
      {text.split(' ').map((w, i) => (
        <motion.span
          key={i}
          className="inline-block whitespace-pre"
          initial={{ opacity: 0, y: 22, filter: 'blur(10px)' }}
          animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
          transition={{ delay: delay + i * 0.07, duration: 0.9, ease: EASE }}
        >
          {w + ' '}
        </motion.span>
      ))}
    </span>
  );
}

export function Hero({ t, c, demo }: { t: Dict['hero']; c: Dict['console']; demo: string }) {
  return (
    <section className="relative overflow-hidden pt-36 md:pt-44">
      {/* backdrop */}
      <div className="grid-bg pointer-events-none absolute inset-0" aria-hidden />
      <div className="pointer-events-none absolute left-1/2 top-[-280px] h-[560px] w-[1100px] -translate-x-1/2 rounded-full bg-[radial-gradient(closest-side,rgba(79,116,255,.18),transparent)]" aria-hidden />

      <div className="container relative text-center">
        <motion.div initial={{ opacity: 0, y: 10 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.7, ease: EASE }}>
          <Eyebrow>{t.eyebrow}</Eyebrow>
        </motion.div>
        <h1 className="mx-auto mt-7 max-w-5xl font-display text-[44px] font-semibold leading-[1.02] tracking-[-0.035em] sm:text-6xl md:text-[84px]">
          <Words text={t.titleA} delay={0.1} className="block text-fg" />
          <Words text={t.titleB} delay={0.35} className="text-gradient block pb-2" />
        </h1>
        <motion.p
          className="mx-auto mt-7 max-w-2xl text-[17px] leading-relaxed text-fg-2 md:text-xl"
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.7, duration: 0.8, ease: EASE }}
        >
          {t.lead}
        </motion.p>
        <motion.div
          className="mt-9 flex flex-col items-center justify-center gap-3 sm:flex-row"
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.85, duration: 0.8, ease: EASE }}
        >
          <Button href={demo} size="lg" arrow>{t.primary}</Button>
          <Button href="#leak" size="lg" variant="secondary">{t.secondary}</Button>
        </motion.div>
        <motion.ul
          className="mt-7 flex flex-wrap items-center justify-center gap-x-6 gap-y-2 text-[13px] text-fg-3"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ delay: 1.1, duration: 0.8 }}
        >
          {t.assurances.map((a) => (
            <li key={a} className="inline-flex items-center gap-1.5">
              <Check className="h-3.5 w-3.5 text-mint-400" />
              {a}
            </li>
          ))}
        </motion.ul>
      </div>

      {/* product moment */}
      <div className="container relative mt-16 pb-24 md:mt-20 md:pb-32">
        {/* eclipse: the logo's two discs, as light */}
        <div className="pointer-events-none absolute inset-x-0 top-[6%] mx-auto h-[520px] max-w-[1000px]" aria-hidden>
          <motion.div
            className="absolute start-[12%] top-0 h-[460px] w-[460px] rounded-full bg-navy-600/40 blur-[110px]"
            animate={{ x: [0, 24, 0] }}
            transition={{ duration: 14, repeat: Infinity, ease: 'easeInOut' }}
          />
          <motion.div
            className="absolute end-[12%] top-6 h-[460px] w-[460px] rounded-full bg-brand-600/30 blur-[120px]"
            animate={{ x: [0, -24, 0] }}
            transition={{ duration: 14, repeat: Infinity, ease: 'easeInOut' }}
          />
        </div>
        <motion.div
          className="relative mx-auto max-w-[980px]"
          initial={{ opacity: 0, y: 60, rotateX: 18, scale: 0.96 }}
          animate={{ opacity: 1, y: 0, rotateX: 0, scale: 1 }}
          transition={{ delay: 0.6, duration: 1.4, ease: EASE }}
          style={{ transformPerspective: 1400 }}
        >
          <div className="absolute -inset-px rounded-[29px] bg-gradient-to-b from-white/20 via-white/5 to-transparent" aria-hidden />
          <RevenueConsole t={c} />
        </motion.div>
        <div className="pointer-events-none absolute inset-x-0 bottom-0 h-40 bg-gradient-to-t from-ink-950 to-transparent" aria-hidden />
      </div>
    </section>
  );
}
