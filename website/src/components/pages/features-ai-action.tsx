'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { Check, Loader2, RotateCcw, ShieldCheck, Sparkles } from 'lucide-react';
import { BoAvatar, type BoState } from '@/components/orb/BoAvatar';
import { useT } from '@/lib/i18n';

const EASE = [0.22, 1, 0.36, 1] as const;

/** AI in Action: a plain request, typed out, becomes a workflow that waits for the clinic's review. Bo does the steps. */
export function AiInAction() {
  const site = useT();
  const t = site.featuresPage.aiAction;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.35 });
  const reduce = useReducedMotion();
  const [run, setRun] = useState(0);
  const [typed, setTyped] = useState(0);
  const [step, setStep] = useState(-1);
  const started = useRef(false);
  const last = t.steps.length - 1;

  useEffect(() => {
    if (!inView || started.current) return;
    started.current = true;
    setRun(1);
  }, [inView]);

  useEffect(() => {
    if (!run) return;
    if (reduce) {
      setTyped(t.prompt.length);
      setStep(last);
      return;
    }
    setTyped(0);
    setStep(-1);
    const timers: number[] = [];
    let n = 0;
    const type = window.setInterval(() => {
      n += 2;
      setTyped(Math.min(n, t.prompt.length));
      if (n >= t.prompt.length) {
        window.clearInterval(type);
        t.steps.forEach((_, k) => timers.push(window.setTimeout(() => setStep(k), 600 + k * 950)));
      }
    }, 30);
    return () => {
      window.clearInterval(type);
      timers.forEach(clearTimeout);
    };
  }, [run, reduce, t.prompt.length, t.steps, last]);

  const typing = typed < t.prompt.length;
  const done = step >= last;
  const bo: BoState = !run ? 'idle' : typing ? 'listening' : done ? 'happy' : 'thinking';
  const progress = done ? 1 : Math.max(0, step) / last;

  return (
    <div ref={ref} className="relative mt-16 overflow-hidden rounded-panel bg-deep p-5 text-white sm:p-10 lg:mt-24 lg:p-14">
      <div aria-hidden className="pointer-events-none absolute inset-0 opacity-60" style={{ backgroundImage: 'linear-gradient(to right, rgb(255 255 255 / 0.04) 1px, transparent 1px), linear-gradient(to bottom, rgb(255 255 255 / 0.04) 1px, transparent 1px)', backgroundSize: '56px 56px', maskImage: 'radial-gradient(120% 90% at 50% 0%, #000 30%, transparent 75%)' }} />
      <div aria-hidden className="pointer-events-none absolute -top-40 start-1/4 size-[520px] rounded-full bg-violet/30 blur-[120px]" />
      <div aria-hidden className="pointer-events-none absolute -bottom-48 end-0 size-[460px] rounded-full bg-blue/25 blur-[120px]" />

      <div className="relative flex flex-wrap items-end justify-between gap-5">
        <div>
          <p className="inline-flex items-center gap-2 font-mono text-[12px] uppercase tracking-[0.1em] text-[#9db8ff]">
            <Sparkles className="size-4" aria-hidden /> <span dir="auto">{t.title}</span>
          </p>
          <h3 className="mt-4 max-w-[20ch] text-balance font-display text-[clamp(26px,3.4vw,42px)] font-semibold leading-[1.08] tracking-[-0.015em] text-white">
            <bdi>{t.tagline}</bdi>
          </h3>
        </div>
        <button
          type="button"
          onClick={() => setRun(r => r + 1)}
          className="inline-flex h-11 items-center gap-2 rounded-full border border-white/20 px-5 text-[14px] font-medium text-white/85 transition-colors hover:border-white/50 hover:text-white focus-visible:outline-white"
        >
          <RotateCcw className="size-4" aria-hidden /> {t.replay}
        </button>
      </div>

      <div className="relative mt-9 grid gap-5 lg:mt-12 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.05fr)] lg:gap-8">
        {/* request */}
        <div className="flex flex-col rounded-[20px] border border-white/12 bg-white/[0.06] p-5 backdrop-blur sm:p-6">
          <div className="flex items-center gap-3">
            <span className="relative shrink-0">
              <span aria-hidden className="absolute inset-[-20%] rounded-full bg-blue/40 blur-xl" />
              <BoAvatar state={bo} size={52} className="relative" />
            </span>
            <div>
              <p className="text-[15px] font-semibold text-white">{site.locale === 'ar' ? 'Bo · ذكاء بوندكس' : 'Bo · Bondx AI'}</p>
              <p className="flex items-center gap-1.5 text-[12.5px] text-white/55">
                <span className="size-1.5 rounded-full bg-[#5fd6a0]" /> {site.illustrative}
              </p>
            </div>
          </div>
          <p className="sr-only">{t.prompt}</p>
          <p aria-hidden className="relative mt-5 flex-1 rounded-2xl border border-white/10 bg-deep/60 p-4 text-[17px] leading-[1.7] text-white">
            <span className="invisible">{t.prompt}</span>
            <span className="absolute inset-0 p-4">
              {t.prompt.slice(0, typed)}
              {typing && <span className="ms-0.5 inline-block h-[1.1em] w-[2px] translate-y-[3px] animate-[bx-pulse_0.9s_ease-in-out_infinite] bg-[#9db8ff]" />}
            </span>
          </p>
          <div aria-hidden className="mt-5 h-1 overflow-hidden rounded-full bg-white/10">
            <motion.div className="h-full origin-left rounded-full rtl:origin-right" style={{ background: 'linear-gradient(100deg,#7557f2,#2d74f5,#22b8d8)' }} initial={false} animate={{ scaleX: progress }} transition={{ duration: reduce ? 0 : 0.8, ease: EASE }} />
          </div>
          <div className="mt-4 min-h-[28px]">
            <AnimatePresence>
              {done && (
                <motion.p initial={reduce ? false : { opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0 }} transition={{ duration: 0.5, ease: EASE }} className="flex items-center gap-2 text-[15px] font-medium text-white">
                  <ShieldCheck className="size-[18px] shrink-0 text-[#5fd6a0]" aria-hidden /> {t.review}
                </motion.p>
              )}
            </AnimatePresence>
          </div>
        </div>

        {/* steps */}
        <ol className="grid gap-2.5" aria-live="off">
          {t.steps.map((x, i) => {
            const state = i < step || (i === step && done) ? 'done' : i === step ? 'run' : 'wait';
            const final = i === last;
            return (
              <li
                key={x}
                className={`flex min-h-[52px] items-center gap-3 rounded-2xl border px-4 py-3 text-[15px] transition-[background-color,border-color,color,opacity,transform] duration-500 ${
                  state === 'wait'
                    ? 'translate-y-1 border-white/[0.07] text-white/30'
                    : state === 'run'
                      ? 'border-[#7f9dff]/60 bg-[#7f9dff]/[0.12] text-white'
                      : final
                        ? 'border-transparent text-white shadow-[0_18px_40px_-18px_rgb(45_116_245/0.9)]'
                        : 'border-white/12 bg-white/[0.04] text-white/85'
                }`}
                style={state === 'done' && final ? { background: 'linear-gradient(100deg,#5b45e8 0%,#7557f2 50%,#2377f8 100%)' } : undefined}
              >
                <span className="grid size-6 shrink-0 place-items-center">
                  {state === 'done' ? (
                    <span className={`grid size-5 place-items-center rounded-full ${final ? 'bg-white text-blue' : 'bg-white/15 text-[#9db8ff]'}`}>
                      <Check className="size-3" strokeWidth={3} aria-hidden />
                    </span>
                  ) : state === 'run' ? (
                    <Loader2 className="size-[18px] animate-spin text-[#9db8ff]" aria-hidden />
                  ) : (
                    <span className="font-mono text-[11px] text-white/35">{String(i + 1).padStart(2, '0')}</span>
                  )}
                </span>
                <span className={final && state === 'done' ? 'font-semibold' : ''}><bdi>{x}</bdi></span>
              </li>
            );
          })}
        </ol>
      </div>

      <p className="relative mt-8 border-t border-white/10 pt-5 text-[13.5px] leading-relaxed text-white/55">{site.journey.note}</p>
    </div>
  );
}
