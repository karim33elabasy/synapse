'use client';

import { useEffect, useRef, useState } from 'react';
import type { KeyboardEvent } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { Banknote, Check, ChevronRight, CircleCheck, CircleDashed, CircleSlash, UserCheck, Workflow } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '@/components/Reveal';
import { Section, SectionHead } from '@/components/sections/shared';
import { AdsSimSlot } from '@/components/slots';
import { useT } from '@/lib/i18n';
import { cn } from '@/lib/utils';
import { EASE, IllustrativeTag } from './pages-shared';

const L = {
  en: { day90: 'Day 90', scenario: 'Scenario', example: 'Example: spend against collected revenue, per ad' },
  ar: { day90: 'اليوم 90', scenario: 'السيناريو', example: 'مثال: الإنفاق مقابل الإيرادات المحصلة لكل إعلان' },
} as const;

/* ---------------------------------------------------------------
   Hero illustration: a 90-tick dial that fills once.
   --------------------------------------------------------------- */
const TICKS = Array.from({ length: 90 }, (_, i) => i);
/** blue -> violet -> cyan around the ring */
function tickColor(i: number) {
  const stops = [
    [45, 116, 245],
    [107, 78, 235],
    [34, 184, 216],
  ];
  const p = (i / 89) * 2;
  const a = stops[Math.min(1, Math.floor(p))];
  const b = stops[Math.min(2, Math.floor(p) + 1)];
  const k = p - Math.min(1, Math.floor(p));
  return `rgb(${a.map((v, j) => Math.round(v + (b[j] - v) * k)).join(' ')})`;
}

export function NinetyDial() {
  const site = useT();
  const t = site.partnershipPage;
  const reduce = useReducedMotion();
  const chip = 'absolute z-10 flex items-center gap-2.5 rounded-card border border-line bg-white/95 px-3.5 py-2.5 shadow-[0_18px_40px_-22px_rgb(20_39_90/0.45)] backdrop-blur';
  return (
    <div className="relative mx-auto aspect-square w-full max-w-[440px]">
      <div aria-hidden className="absolute inset-[6%] rounded-full bg-[radial-gradient(closest-side,rgb(45_116_245/0.14),transparent)]" />
      <svg viewBox="0 0 200 200" className="absolute inset-0 size-full" aria-hidden>
        <circle cx="100" cy="100" r="96" fill="none" stroke="var(--color-line)" strokeWidth="0.6" strokeDasharray="1 5" />
        {TICKS.map((i) => (
          <g key={i} transform={`rotate(${i * 4} 100 100)`}>
            <line x1="100" y1="13" x2="100" y2={i % 15 === 0 ? 27 : 23} stroke="var(--color-line)" strokeWidth="1.6" strokeLinecap="round" />
            <motion.line
              x1="100"
              y1="13"
              x2="100"
              y2={i % 15 === 0 ? 27 : 23}
              stroke={tickColor(i)}
              strokeWidth="1.8"
              strokeLinecap="round"
              initial={reduce ? false : { opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ duration: 0.3, delay: reduce ? 0 : 0.6 + i * 0.026 }}
            />
          </g>
        ))}
        <circle cx="100" cy="100" r="64" fill="#fff" stroke="var(--color-line)" />
      </svg>
      <div className="absolute inset-0 grid place-items-center text-center">
        <div className="w-[52%]">
          <p dir="ltr" className="bg-gradient-to-br from-navy via-blue to-violet bg-clip-text font-display text-[clamp(64px,11vw,104px)] font-semibold leading-none tracking-[-0.04em] text-transparent">
            90
          </p>
          <p className="mt-1.5 text-[13px] leading-snug text-muted sm:text-[14px]">{site.hero.facts[1].label}</p>
        </div>
      </div>
      <motion.div
        className={cn(chip, 'start-0 top-[7%]')}
        initial={reduce ? false : { opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.6, ease: EASE, delay: 0.7 }}
      >
        <span aria-hidden className="size-2 rounded-full bg-blue" />
        <span className="leading-tight">
          <span dir="ltr" className="block font-mono text-[10.5px] uppercase tracking-[0.08em] text-muted rtl:text-end">{t.steps[0].tag}</span>
          <span className="block text-[13.5px] font-semibold text-ink">{t.steps[0].title}</span>
        </span>
      </motion.div>
      <motion.div
        className={cn(chip, 'bottom-[7%] end-0')}
        initial={reduce ? false : { opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.6, ease: EASE, delay: reduce ? 0 : 3 }}
      >
        <span aria-hidden className="grid size-6 place-items-center rounded-full bg-success text-white">
          <Check className="size-3.5" strokeWidth={2.5} />
        </span>
        <span className="leading-tight">
          <span dir="ltr" className="block font-mono text-[10.5px] uppercase tracking-[0.08em] text-muted rtl:text-end">{t.steps[3].tag}</span>
          <span className="block text-[13.5px] font-semibold text-ink">{t.steps[3].title}</span>
        </span>
      </motion.div>
    </div>
  );
}

/* ---------------------------------------------------------------
   How the partnership works: timeline + symbolic meter
   --------------------------------------------------------------- */
type Scenario = 'yes' | 'no';
// Symbolic geometry only (viewBox 400 x 160). Target line at y=24, day 90 at x=372.
const CURVE: Record<Scenario, { d: string; end: [number, number] }> = {
  yes: { d: 'M0 138 C70 133 118 104 166 68 S 226 28 258 24', end: [258, 24] },
  no: { d: 'M0 138 C90 135 170 120 250 106 S 340 94 372 92', end: [372, 92] },
};

export function HowPartnership() {
  const site = useT();
  const t = site.partnershipPage;
  const l = L[site.locale];
  const reduce = useReducedMotion();
  const [scenario, setScenario] = useState<Scenario>('yes');
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.35 });
  const steps = t.steps.slice(0, 3);
  const outcomes = { yes: t.steps[3], no: t.steps[4] };
  const curve = CURVE[scenario];
  const color = scenario === 'yes' ? 'var(--color-success)' : 'var(--color-navy)';
  const btns = useRef<Record<Scenario, HTMLButtonElement | null>>({ yes: null, no: null });

  const onKey = (e: KeyboardEvent) => {
    if (!['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown'].includes(e.key)) return;
    e.preventDefault();
    const next: Scenario = scenario === 'yes' ? 'no' : 'yes';
    setScenario(next);
    btns.current[next]?.focus();
  };

  return (
    <Section id="how" className="border-t border-line bg-white">
      <SectionHead eyebrow={t.howEyebrow} title={t.howTitle} />

      <ol className="mt-12 grid gap-8 md:grid-cols-3 md:gap-0 lg:mt-16">
        {steps.map((s, i) => (
          <li key={s.title}>
            <Reveal delay={i * 0.1}>
              <div className="flex items-center" aria-hidden>
                <span className="grid size-10 shrink-0 place-items-center rounded-full border border-line bg-white font-mono text-[12px] text-blue shadow-[0_8px_18px_-10px_rgb(45_116_245/0.6)]">
                  {String(i + 1).padStart(2, '0')}
                </span>
                <span className="relative h-px flex-1 bg-line">
                  <motion.span
                    className="absolute inset-0 bg-gradient-to-r from-blue to-violet ltr:origin-left rtl:origin-right rtl:bg-gradient-to-l"
                    initial={reduce ? false : { scaleX: 0 }}
                    whileInView={{ scaleX: 1 }}
                    viewport={{ once: true, margin: '0px 0px -10% 0px' }}
                    transition={{ duration: 0.9, ease: EASE, delay: 0.3 + i * 0.45 }}
                  />
                </span>
              </div>
              <div className="mt-6 md:pe-10">
                <p dir="ltr" className="font-mono text-[12px] uppercase tracking-[0.08em] text-blue rtl:text-end">{s.tag}</p>
                <h3 className="mt-2.5 font-display text-[22px] font-semibold tracking-[-0.012em]">{s.title}</h3>
                <p className="mt-2.5 max-w-[34ch] text-[15.5px] leading-relaxed text-muted">{s.body}</p>
              </div>
            </Reveal>
          </li>
        ))}
      </ol>

      <Reveal className="mt-14 lg:mt-20">
        <div ref={ref} className="overflow-hidden rounded-panel border border-line bg-page shadow-[0_40px_80px_-60px_rgb(20_39_90/0.5)]">
          <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 border-b border-line bg-white px-5 py-4 sm:px-8">
            <div className="flex flex-wrap items-center gap-3">
              <p className="text-[15px] font-semibold text-ink">{t.meterLabel}</p>
              <IllustrativeTag>{site.illustrative}</IllustrativeTag>
            </div>
            <div role="radiogroup" aria-label={l.scenario} onKeyDown={onKey} className="inline-flex max-w-full rounded-full border border-line bg-page p-1">
              {(['yes', 'no'] as const).map((k) => (
                <button
                  key={k}
                  ref={(el) => { btns.current[k] = el; }}
                  type="button"
                  role="radio"
                  aria-checked={scenario === k}
                  tabIndex={scenario === k ? 0 : -1}
                  onClick={() => setScenario(k)}
                  className={cn('relative min-h-11 rounded-full px-4 text-[13.5px] font-medium transition-colors sm:px-5', scenario === k ? 'text-white' : 'text-muted hover:text-ink')}
                >
                  {scenario === k && (
                    <motion.span layoutId="pp-scn" transition={{ duration: reduce ? 0 : 0.35, ease: EASE }} className={cn('absolute inset-0 rounded-full', k === 'yes' ? 'bg-success' : 'bg-navy')} />
                  )}
                  <span className="relative">{outcomes[k].title}</span>
                </button>
              ))}
            </div>
          </div>

          <div className="grid lg:grid-cols-12">
            <div className="px-5 pb-12 pt-10 sm:px-8 lg:col-span-7 lg:border-e lg:border-line">
              <div dir="ltr" className="relative">
                <svg viewBox="0 0 400 160" preserveAspectRatio="none" className="block h-52 w-full sm:h-64 lg:h-[19rem]" aria-hidden>
                  <defs>
                    <linearGradient id="pp-area" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="0" stopColor={color} stopOpacity="0.2" />
                      <stop offset="1" stopColor={color} stopOpacity="0" />
                    </linearGradient>
                  </defs>
                  <rect x="0" y="24" width="372" height="116" fill="var(--color-tint)" opacity="0.45" />
                  {[53, 82, 111].map((y) => (
                    <line key={y} x1="0" y1={y} x2="400" y2={y} stroke="var(--color-line)" strokeWidth="1" strokeOpacity="0.7" vectorEffect="non-scaling-stroke" />
                  ))}
                  <line x1="0" y1="140" x2="400" y2="140" stroke="var(--color-line)" strokeWidth="1" vectorEffect="non-scaling-stroke" />
                  <line x1="372" y1="8" x2="372" y2="140" stroke="var(--color-navy)" strokeOpacity="0.4" strokeDasharray="3 4" strokeWidth="1" vectorEffect="non-scaling-stroke" />
                  <line x1="0" y1="24" x2="400" y2="24" stroke="var(--color-violet)" strokeDasharray="5 5" strokeWidth="1.5" vectorEffect="non-scaling-stroke" />
                  <motion.path
                    key={`${scenario}-a`}
                    d={`${curve.d} L ${curve.end[0]} 140 L 0 140 Z`}
                    fill="url(#pp-area)"
                    initial={reduce ? false : { opacity: 0 }}
                    animate={inView ? { opacity: 1 } : {}}
                    transition={{ duration: 0.8, delay: reduce ? 0 : 0.9 }}
                  />
                  <motion.path
                    key={scenario}
                    d={curve.d}
                    fill="none"
                    stroke={color}
                    strokeWidth="3"
                    strokeLinecap="round"
                    vectorEffect="non-scaling-stroke"
                    initial={reduce ? false : { pathLength: 0 }}
                    animate={inView ? { pathLength: 1 } : {}}
                    transition={{ duration: 1.5, ease: EASE }}
                  />
                </svg>
                <motion.span
                  key={`${scenario}-dot`}
                  aria-hidden
                  className="absolute -translate-x-1/2 -translate-y-1/2"
                  style={{ left: `${(curve.end[0] / 400) * 100}%`, top: `${(curve.end[1] / 160) * 100}%` }}
                  initial={reduce ? false : { scale: 0, opacity: 0 }}
                  animate={inView ? { scale: 1, opacity: 1 } : {}}
                  transition={{ delay: reduce ? 0 : 1.25, duration: 0.35 }}
                >
                  {scenario === 'yes' && !reduce && (
                    <motion.span className="absolute inset-0 rounded-full bg-success" animate={{ scale: [1, 2.6], opacity: [0.45, 0] }} transition={{ duration: 1.8, repeat: Infinity, ease: 'easeOut' }} />
                  )}
                  <span className={cn('relative grid size-6 place-items-center rounded-full text-white ring-4 ring-page', scenario === 'yes' ? 'bg-success' : 'bg-navy')}>
                    {scenario === 'yes' ? <Check className="size-3.5" strokeWidth={3} /> : <span className="size-1.5 rounded-full bg-white" />}
                  </span>
                </motion.span>
                <span className="absolute left-0 top-[15%] -translate-y-[calc(100%+6px)] rounded-full bg-violet/10 px-2.5 py-1 text-[11.5px] font-medium text-violet" dir="auto">
                  {t.target}
                </span>
                <span className="absolute left-0 top-full pt-2 font-mono text-[11px] uppercase tracking-[0.08em] text-muted">{t.steps[0].tag}</span>
                <span className="absolute left-[93%] top-full -translate-x-1/2 whitespace-nowrap pt-2 font-mono text-[11px] uppercase tracking-[0.08em] text-ink">{l.day90}</span>
              </div>
            </div>

            <div className="flex flex-col justify-between gap-8 border-t border-line bg-white px-5 py-8 sm:px-8 lg:col-span-5 lg:border-t-0" aria-live="polite">
              <AnimatePresence mode="wait" initial={false}>
                <motion.div
                  key={scenario}
                  initial={reduce ? false : { opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  exit={reduce ? undefined : { opacity: 0, y: -8 }}
                  transition={{ duration: 0.3, ease: EASE }}
                >
                  <span className={cn('grid size-11 place-items-center rounded-control', scenario === 'yes' ? 'bg-success/10 text-success' : 'bg-tint text-navy')} aria-hidden>
                    {scenario === 'yes' ? <CircleCheck className="size-[22px]" strokeWidth={1.75} /> : <CircleSlash className="size-[22px]" strokeWidth={1.75} />}
                  </span>
                  <p dir="ltr" className="mt-5 font-mono text-[12px] uppercase tracking-[0.08em] text-muted rtl:text-end">{outcomes[scenario].tag}</p>
                  <h3 className="mt-2 font-display text-[24px] font-semibold tracking-[-0.012em]">{outcomes[scenario].title}</h3>
                  <p className="mt-3 text-[15.5px] leading-relaxed text-muted">{outcomes[scenario].body}</p>
                </motion.div>
              </AnimatePresence>
              <div>
                <BoGuide size={52} text={{ en: 'Switch between the two outcomes above to see how the 90 days can end.', ar: 'بدّل بين النتيجتين فوق وشوف الـ90 يوم ممكن تنتهي إزاي.' }} />
                <p className="mt-5 border-t border-line pt-4 text-[13px] text-muted">{t.meterNote}</p>
              </div>
            </div>
          </div>
        </div>
      </Reveal>
    </Section>
  );
}

/* ---------------------------------------------------------------
   Revenue transparency: dark panel, tracked chain, ads -> collected revenue simulation
   --------------------------------------------------------------- */
const CHAIN_ICONS = [CircleDashed, Workflow, UserCheck, Banknote];

export function Transparency() {
  const site = useT();
  const t = site.partnershipPage;
  const l = L[site.locale];
  const reduce = useReducedMotion();
  const ref = useRef<HTMLOListElement>(null);
  const inView = useInView(ref, { amount: 0.4 });
  const n = t.transparencyChain.length;
  const [active, setActive] = useState(n - 1);

  useEffect(() => {
    if (reduce || !inView) return;
    const id = setInterval(() => setActive((a) => (a + 1) % (n + 1)), 1100);
    return () => clearInterval(id);
  }, [reduce, inView, n]);

  // active === n is a short rest with the whole chain lit.
  const lit = (i: number) => reduce || active === n || i <= active;

  return (
    <Section id="transparency" className="!pt-0 bg-white">
      <Reveal>
        <div className="relative overflow-hidden rounded-panel bg-deep px-5 py-12 text-white sm:px-10 lg:px-16 lg:py-20">
          <div aria-hidden className="absolute -end-32 -top-32 size-[480px] rounded-full bg-[radial-gradient(closest-side,rgb(34_184_216/0.22),transparent)]" />
          <div aria-hidden className="absolute -bottom-40 start-1/3 size-[420px] rounded-full bg-[radial-gradient(closest-side,rgb(91_69_232/0.28),transparent)]" />

          <div className="relative">
            <div className="grid gap-6 lg:grid-cols-12 lg:items-end">
              <h2 className="max-w-[16ch] text-balance font-display text-[clamp(32px,4.4vw,56px)] font-semibold leading-[1.05] tracking-[-0.014em] !text-white lg:col-span-7 rtl:leading-[1.3] rtl:tracking-normal">
                {t.transparencyTitle}
              </h2>
              <p className="max-w-[46ch] text-[16.5px] leading-relaxed text-white/65 lg:col-span-5">{t.transparencyBody}</p>
            </div>

            <ol ref={ref} className="mt-10 grid gap-2.5 sm:grid-cols-2 lg:mt-14 lg:grid-cols-4 lg:gap-0">
              {t.transparencyChain.map((s, i) => {
                const Icon = CHAIN_ICONS[i];
                const on = lit(i);
                const last = i === n - 1;
                return (
                  <li key={s} className="flex items-stretch">
                    <div
                      className={cn(
                        'flex flex-1 items-center gap-3.5 rounded-card border px-4 py-4 transition-[background-color,border-color,box-shadow] duration-500 lg:flex-col lg:items-start lg:gap-5 lg:p-5',
                        on ? (last ? 'border-cyan/50 bg-[linear-gradient(135deg,rgb(45_116_245/0.55),rgb(34_184_216/0.35))] shadow-[0_18px_50px_-24px_rgb(34_184_216/0.9)]' : 'border-white/25 bg-white/[0.1]') : 'border-white/10 bg-white/[0.04]',
                      )}
                    >
                      <span className={cn('grid size-10 shrink-0 place-items-center rounded-control transition-colors duration-500', on ? 'bg-white text-deep' : 'bg-white/10 text-white/60')} aria-hidden>
                        <Icon className="size-5" strokeWidth={1.75} />
                      </span>
                      <span>
                        <span dir="ltr" className="block font-mono text-[11px] tracking-[0.08em] text-cyan rtl:text-end">{String(i + 1).padStart(2, '0')}</span>
                        <span className={cn('mt-0.5 block text-[15.5px] font-medium transition-colors duration-500', on ? 'text-white' : 'text-white/60')}>{s}</span>
                      </span>
                    </div>
                    {!last && (
                      <span aria-hidden className="hidden w-9 shrink-0 place-items-center lg:grid">
                        <ChevronRight className={cn('size-4 transition-colors duration-500 rtl:-scale-x-100', lit(i + 1) ? 'text-cyan' : 'text-white/25')} strokeWidth={2} />
                      </span>
                    )}
                  </li>
                );
              })}
            </ol>

            <div className="mt-10 lg:mt-14">
              <p className="mb-4 text-[13.5px] text-white/60">{l.example}</p>
              <div dir="ltr" className="overflow-hidden rounded-card bg-white text-ink shadow-[0_40px_90px_-40px_rgb(0_0_0/0.8)]">
                <AdsSimSlot />
              </div>
            </div>
          </div>
        </div>
      </Reveal>
    </Section>
  );
}
