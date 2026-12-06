'use client';

import { AnimatePresence, motion, type Variants } from 'framer-motion';
import { useEffect, useState } from 'react';
import type { Dict } from '@/content';
import { CountUp, EASE } from '../ui/motion';

const DRAW = {
  hidden: { pathLength: 0 },
  show: { pathLength: 1, transition: { delay: 0.5, duration: 2, ease: EASE } },
} as unknown as Variants; // pathLength typing quirk in framer-motion 11 + TS 5.9

const SPARK = 'M0 62 C 30 60, 50 58, 70 54 S 110 50, 130 44 S 170 40, 190 30 S 230 26, 250 20 S 290 12, 320 6';

export function RevenueConsole({ t }: { t: Dict['console'] }) {
  const [tick, setTick] = useState(0);
  useEffect(() => {
    const id = setInterval(() => setTick((n) => n + 1), 2800);
    return () => clearInterval(id);
  }, []);
  const visible = [0, 1, 2].map((i) => {
    const idx = (tick + i) % t.events.length;
    return { ...t.events[idx], key: tick + i };
  }).reverse();
  const max = Math.max(...t.stages.map((s) => s.count));

  return (
    <div className="relative overflow-hidden rounded-[28px] border border-line-strong bg-ink-900/80 text-start shadow-[inset_0_1px_0_rgba(255,255,255,.08),0_40px_120px_-40px_rgba(0,0,0,.9)] backdrop-blur-xl">
      {/* header */}
      <div className="flex items-center justify-between border-b border-line px-5 py-3.5 md:px-6">
        <div className="flex items-center gap-3">
          <span className="text-sm font-medium text-fg">{t.title}</span>
          <span className="inline-flex items-center gap-1.5 rounded-full bg-mint-400/10 px-2 py-0.5 text-[11px] font-medium text-mint-400">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-mint-400" />
            {t.live}
          </span>
        </div>
        <span className="rounded-full border border-line px-2.5 py-0.5 text-[11px] text-fg-3">{t.illustrative}</span>
      </div>

      <div className="grid gap-px bg-white/[0.06] md:grid-cols-[1.15fr_1fr]">
        {/* left: recovered + stages */}
        <div className="bg-ink-900 p-5 md:p-6">
          <p className="text-[13px] text-fg-3">{t.recovered}</p>
          <div className="mt-1.5 flex items-baseline gap-2" dir="ltr">
            <span className="num text-[40px] font-medium leading-none text-fg md:text-[46px]">
              <CountUp value={184250} duration={2.4} />
            </span>
            <span className="text-sm text-fg-3">{t.currency}</span>
          </div>
          <p className="mt-1.5 text-[13px] text-mint-400/90">{t.recoveredSub}</p>
          <svg viewBox="0 0 320 70" className="mt-4 h-16 w-full" preserveAspectRatio="none" aria-hidden>
            <defs>
              <linearGradient id="spark-fill" x1="0" x2="0" y1="0" y2="1">
                <stop offset="0%" stopColor="#34E39A" stopOpacity=".28" />
                <stop offset="100%" stopColor="#34E39A" stopOpacity="0" />
              </linearGradient>
            </defs>
            <motion.path
              d={`${SPARK} L320 70 L0 70 Z`}
              fill="url(#spark-fill)"
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ delay: 1.2, duration: 1 }}
            />
            <motion.path
              d={SPARK}
              fill="none"
              stroke="#34E39A"
              strokeWidth="2"
              strokeLinecap="round"
              variants={DRAW}
              initial="hidden"
              animate="show"
            />
          </svg>

          <ul className="mt-5 space-y-3">
            {t.stages.map((s, i) => (
              <li key={s.label}>
                <div className="flex items-center justify-between text-[13px]">
                  <span className="text-fg-2">{s.label}</span>
                  <span className="num text-fg-3">{s.count}</span>
                </div>
                <div className="relative mt-1.5 h-1.5 overflow-hidden rounded-full bg-amber-400/15">
                  <motion.div
                    className="absolute inset-y-0 start-0 rounded-full bg-gradient-to-r from-navy-600 to-navy-400 rtl:bg-gradient-to-l"
                    initial={{ width: 0 }}
                    animate={{ width: `${(s.count / max) * (0.42 + i * 0.1) * 100}%` }}
                    transition={{ delay: 0.8 + i * 0.12, duration: 1.4, ease: EASE }}
                  />
                </div>
              </li>
            ))}
          </ul>
        </div>

        {/* right: activity + flows */}
        <div className="flex flex-col bg-ink-900 p-5 md:p-6">
          <ul className="relative flex-1 space-y-2.5">
            <AnimatePresence initial={false} mode="popLayout">
              {visible.map((e, i) => (
                <motion.li
                  key={e.key}
                  layout
                  initial={{ opacity: 0, y: -14, scale: 0.98 }}
                  animate={{ opacity: i === 0 ? 1 : 0.55 - i * 0.12 + 0.12, y: 0, scale: 1 }}
                  exit={{ opacity: 0, y: 10 }}
                  transition={{ duration: 0.6, ease: EASE }}
                  className="flex items-start gap-3 rounded-2xl border border-line bg-white/[0.025] p-3"
                >
                  <span className="mt-0.5 grid h-7 w-7 shrink-0 place-items-center rounded-full bg-navy-500/15 text-[11px] font-semibold text-navy-300">
                    {e.who.replace(/^م\. /, '').slice(0, 1)}
                  </span>
                  <span className="min-w-0 flex-1 text-[13px] leading-snug">
                    <span className="font-medium text-fg">{e.who}</span>{' '}
                    <span className="text-fg-2">{e.what}</span>
                  </span>
                  {e.amount && <span className="num shrink-0 text-[13px] text-mint-400" dir="ltr">{e.amount}</span>}
                </motion.li>
              ))}
            </AnimatePresence>
          </ul>
          <div className="mt-5 border-t border-line pt-4">
            <p className="text-[12px] uppercase tracking-wider text-fg-3 rtl:normal-case rtl:tracking-normal">{t.flowsTitle}</p>
            <ul className="mt-3 space-y-2">
              {t.flows.map((f, i) => (
                <li key={f} className="flex items-center gap-2.5 text-[13px] text-fg-2">
                  <span className="relative h-4 w-8 overflow-hidden rounded-full bg-navy-500/15">
                    <motion.span
                      className="absolute top-1/2 h-1.5 w-1.5 -translate-y-1/2 rounded-full bg-navy-400 shadow-[0_0_8px_#7393FF]"
                      animate={{ left: ['10%', '80%', '10%'] }}
                      transition={{ duration: 3.2 + i * 0.7, repeat: Infinity, ease: 'easeInOut' }}
                    />
                  </span>
                  {f}
                </li>
              ))}
            </ul>
          </div>
        </div>
      </div>
    </div>
  );
}
