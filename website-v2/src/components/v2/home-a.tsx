'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion, useScroll, useTransform } from 'motion/react';
import { ChevronLeft, ChevronRight, Pause, Play, Sparkles } from 'lucide-react';
import { cn } from '@/lib/utils';
import { href } from '@/lib/site';
import { CtaButton, EASE, Head, Mark, Reveal, Section, Tag, frame, spot, useT } from './kit';

/* ================================================================
   02 — The Hidden Revenue: a revenue iceberg
   ================================================================ */

// Anchor of each leak on the submerged mass (viewBox 600 × 640) and where its label sits (%).
const LEAKS = [
  { a: [268, 232], l: [3, 34] },
  { a: [372, 238], l: [64, 32] },
  { a: [212, 318], l: [0, 46] },
  { a: [430, 330], l: [68, 45] },
  { a: [196, 430], l: [1, 59] },
  { a: [440, 440], l: [67, 58] },
  { a: [262, 540], l: [6, 75] },
  { a: [372, 548], l: [62, 74] },
] as const;

export function HiddenRevenue() {
  const site = useT();
  const t = site.hidden;
  const rtl = site.locale === 'ar';
  const [hot, setHot] = useState<number | null>(null);
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.35 });
  const reduce = useReducedMotion();
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start end', 'end start'] });
  const drift = useTransform(scrollYProgress, [0, 1], reduce ? [0, 0] : [18, -18]);

  return (
    <Section id="hidden-revenue" tone="dark" label="hidden-title">
      <div className={cn(frame, 'grid items-center gap-14 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:gap-16')}>
        <div>
          <Head id="hidden-title" tone="dark" eyebrow={t.eyebrow} title={t.title} body={t.body} />
          <Reveal delay={0.2}>
            <p className="mt-10 border-s-2 border-brand ps-5 text-[19px] leading-[1.6] text-white lg:text-[21px]">{t.hook}</p>
          </Reveal>
          <Reveal delay={0.28}>
            <p className="mt-6 max-w-[52ch] text-[16px] leading-[1.7] text-white/60">{t.imagine}</p>
          </Reveal>
        </div>

        <div ref={ref} className="relative">
          <div dir="ltr" className="relative mx-auto aspect-[600/640] w-full max-w-[560px]">
            <svg viewBox="0 0 600 640" className="absolute inset-0 size-full" aria-hidden>
              <defs>
                <linearGradient id="ice-tip" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0" stopColor="#ffffff" />
                  <stop offset="1" stopColor="#bcd0ff" />
                </linearGradient>
                <linearGradient id="ice-deep" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0" stopColor="#4f74ff" stopOpacity="0.55" />
                  <stop offset="0.6" stopColor="#1b52e8" stopOpacity="0.18" />
                  <stop offset="1" stopColor="#1b52e8" stopOpacity="0.02" />
                </linearGradient>
                <linearGradient id="water" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0" stopColor="#1b52e8" stopOpacity="0.16" />
                  <stop offset="1" stopColor="#040a1c" stopOpacity="0" />
                </linearGradient>
                <radialGradient id="tip-glow">
                  <stop offset="0" stopColor="#ffffff" stopOpacity="0.35" />
                  <stop offset="1" stopColor="#ffffff" stopOpacity="0" />
                </radialGradient>
              </defs>

              <rect x="0" y="180" width="600" height="460" fill="url(#water)" />
              <circle cx="301" cy="130" r="110" fill="url(#tip-glow)" />

              <motion.g style={{ y: drift }}>
                {/* submerged mass, drawn in as the section enters */}
                <motion.path
                  d="M250 180 L352 180 L424 236 L474 330 L460 452 L404 544 L302 604 L198 548 L138 440 L150 320 L192 238 Z"
                  fill="url(#ice-deep)"
                  stroke="#7393ff"
                  strokeOpacity="0.55"
                  strokeWidth="1.2"
                  initial={reduce ? false : { pathLength: 0, opacity: 0 }}
                  animate={inView ? { pathLength: 1, opacity: 1 } : {}}
                  transition={{ duration: 1.8, ease: EASE }}
                />
                {/* crystal facets */}
                <motion.g
                  stroke="#7393ff"
                  strokeOpacity="0.22"
                  strokeWidth="1"
                  fill="none"
                  initial={reduce ? false : { opacity: 0 }}
                  animate={inView ? { opacity: 1 } : {}}
                  transition={{ duration: 1.2, delay: 0.9 }}
                >
                  <path d="M250 180 L300 300 L352 180 M300 300 L192 238 M300 300 L424 236 M300 300 L150 320 M300 300 L474 330 M300 300 L302 604 M300 300 L198 548 M300 300 L404 544 M138 440 L300 300 L460 452" />
                </motion.g>
                {LEAKS.map(({ a }, i) => (
                  <motion.circle
                    key={i}
                    cx={a[0]}
                    cy={a[1]}
                    r={hot === i ? 7 : 4}
                    fill={hot === i ? '#ffc857' : '#ffc857'}
                    fillOpacity={hot === null || hot === i ? 1 : 0.35}
                    initial={reduce ? false : { scale: 0 }}
                    animate={inView ? { scale: 1 } : {}}
                    transition={{ delay: 1 + i * 0.14, duration: 0.4 }}
                    style={{ transformOrigin: `${a[0]}px ${a[1]}px` }}
                  />
                ))}
              </motion.g>

              {/* tip above the surface */}
              <path d="M250 180 L284 96 L301 68 L318 94 L352 180 Z" fill="url(#ice-tip)" />
              <path d="M284 96 L301 140 L318 94 M301 140 L250 180 M301 140 L352 180" stroke="#9fb6ff" strokeWidth="1" fill="none" />

              {/* waterline */}
              <line x1="0" y1="180" x2="600" y2="180" stroke="#9fb6ff" strokeOpacity="0.5" strokeWidth="1" className="bx-flow" />
            </svg>

            <span className="absolute left-[60%] top-[11%] rounded-full bg-white px-3 py-1.5 text-[12.5px] font-medium text-ink shadow-lg">
              {t.surface}
            </span>
            <span className="absolute left-[2%] top-[23%] text-[11px] font-medium tracking-[0.18em] text-[#ffc857] uppercase rtl:tracking-normal">
              {t.below}
            </span>

            {/* labels around the mass (md+) */}
            <ul className="hidden md:block">
              {t.leaks.map((leak, i) => (
                <motion.li
                  key={leak}
                  initial={reduce ? false : { opacity: 0, y: 8 }}
                  animate={inView ? { opacity: 1, y: 0 } : {}}
                  transition={{ delay: 1.05 + i * 0.14, duration: 0.6, ease: EASE }}
                  style={{ left: `${LEAKS[i].l[0]}%`, top: `${LEAKS[i].l[1]}%` }}
                  className="absolute"
                  dir={rtl ? 'rtl' : 'ltr'}
                >
                  <button
                    type="button"
                    onPointerEnter={() => setHot(i)}
                    onPointerLeave={() => setHot(null)}
                    onFocus={() => setHot(i)}
                    onBlur={() => setHot(null)}
                    className={cn(
                      'max-w-[13.5rem] rounded-xl border px-3 py-2 text-start text-[12.5px] leading-snug backdrop-blur transition-colors duration-200',
                      hot === i ? 'border-[#ffc857]/70 bg-[#ffc857]/12 text-white' : 'border-white/10 bg-white/[0.04] text-white/75',
                    )}
                  >
                    {leak}
                  </button>
                </motion.li>
              ))}
            </ul>
          </div>

          {/* labels as a list (mobile) */}
          <ul className="mt-6 grid grid-cols-2 gap-2 md:hidden">
            {t.leaks.map(leak => (
              <li key={leak} className="flex items-start gap-2 rounded-xl border border-white/10 bg-white/[0.04] px-3 py-2.5 text-[13px] leading-snug text-white/80">
                <span aria-hidden className="mt-1.5 size-1.5 shrink-0 rounded-full bg-[#ffc857]" />
                {leak}
              </li>
            ))}
          </ul>
          <p className="mt-4 text-center text-[12px] text-white/40">{t.note}</p>
        </div>
      </div>
    </Section>
  );
}

/* ================================================================
   03 — The Growth Ecosystem: three overlapping circles
   ================================================================ */

const CIRCLES = [
  { cx: 300, cy: 215, color: '#e3192c', lx: 300, ly: 120 },
  { cx: 212, cy: 368, color: '#1b52e8', lx: 150, ly: 432 },
  { cx: 388, cy: 368, color: '#06215f', lx: 450, ly: 432 },
];

export function Ecosystem() {
  const t = useT().ecosystem;
  const [active, setActive] = useState(0);
  const [touched, setTouched] = useState(false);
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.3 });

  useEffect(() => {
    if (touched || reduce || !inView) return;
    const id = setInterval(() => setActive(a => (a + 1) % 3), 3800);
    return () => clearInterval(id);
  }, [touched, reduce, inView]);

  const pick = (i: number) => {
    setTouched(true);
    setActive(i);
  };

  return (
    <Section id="ecosystem" tone="white" label="eco-title">
      <div className={frame}>
        <Head id="eco-title" center eyebrow={t.eyebrow} title={t.title} body={t.body} />

        <div ref={ref} className="mt-16 grid items-center gap-12 lg:mt-20 lg:grid-cols-[minmax(0,1.1fr)_minmax(0,0.9fr)]">
          <Reveal className="relative mx-auto w-full max-w-[560px]">
            <svg viewBox="0 0 600 640" className="w-full" role="img" aria-label={t.tagline}>
              <defs>
                {CIRCLES.map((c, i) => (
                  <radialGradient key={i} id={`eco-${i}`} cx="50%" cy="50%" r="50%">
                    <stop offset="0" stopColor={c.color} stopOpacity="0.02" />
                    <stop offset="1" stopColor={c.color} stopOpacity="0.16" />
                  </radialGradient>
                ))}
              </defs>
              <circle cx="300" cy="318" r="262" fill="none" stroke="#d9dde7" strokeDasharray="2 8" className="bx-spin-slow" />
              {CIRCLES.map((c, i) => (
                <motion.circle
                  key={i}
                  cx={c.cx}
                  cy={c.cy}
                  r="150"
                  fill={`url(#eco-${i})`}
                  stroke={c.color}
                  strokeWidth={active === i ? 2 : 1}
                  animate={{ opacity: active === i ? 1 : 0.55, scale: active === i ? 1.03 : 1 }}
                  transition={{ duration: 0.6, ease: EASE }}
                  style={{ transformOrigin: `${c.cx}px ${c.cy}px`, cursor: 'pointer' }}
                  onClick={() => pick(i)}
                  onPointerEnter={() => pick(i)}
                />
              ))}
              {CIRCLES.map((c, i) => (
                <text
                  key={i}
                  x={c.lx}
                  y={c.ly}
                  textAnchor="middle"
                  className="pointer-events-none select-none"
                  fontSize="17"
                  fontWeight={active === i ? 600 : 500}
                  fill={active === i ? c.color : '#5d6681'}
                  style={{ fontFamily: 'var(--font-onest)' }}
                >
                  {t.circles[i].title}
                </text>
              ))}
              {/* core */}
              <circle cx="300" cy="318" r="44" fill="#fff" stroke="#d9dde7" />
              <circle cx="300" cy="318" r="44" fill="none" stroke="#1b52e8" strokeOpacity="0.35" className="bx-pulse" />
              <g transform="translate(300 312) scale(0.95)">
                <path d="M -1.94 -15.96 A 17.6 17.6 0 1 0 -1.94 15.96 A 19.55 19.55 0 0 1 -1.94 -15.96 Z" fill="#06215F" />
                <circle cx="9.35" cy="0" r="17.6" fill="#E3192C" />
              </g>
              <text x="300" y="349" textAnchor="middle" fontSize="11" fill="#0b1736" fontWeight="600" style={{ fontFamily: 'var(--font-onest)' }}>
                {t.center}
              </text>
              {/* to growth */}
              <line x1="300" y1="520" x2="300" y2="588" stroke="#1b52e8" strokeWidth="1.5" className="bx-flow" />
              <rect x="160" y="588" width="280" height="44" rx="22" fill="#0b1736" />
              <text x="300" y="616" textAnchor="middle" fontSize="15" fill="#fff" fontWeight="500" style={{ fontFamily: 'var(--font-onest)' }}>
                {t.outcome}
              </text>
            </svg>
          </Reveal>

          <div>
            <div role="tablist" aria-label={t.tagline} className="grid gap-3">
              {t.circles.map((c, i) => (
                <button
                  key={c.key}
                  role="tab"
                  aria-selected={active === i}
                  onClick={() => pick(i)}
                  onPointerMove={spot}
                  className={cn(
                    'bx-spot rounded-2xl border p-5 text-start transition-all duration-300',
                    active === i ? 'border-ink/15 bg-white shadow-[0_18px_40px_-28px_rgb(11_23_54/0.35)]' : 'border-transparent bg-page/70 hover:bg-page',
                  )}
                >
                  <span className="flex items-center gap-3">
                    <span aria-hidden className="size-2.5 rounded-full" style={{ background: CIRCLES[i].color }} />
                    <span dir="ltr" className="text-[17px] font-medium text-ink">
                      {c.title}
                    </span>
                  </span>
                  <AnimatePresence initial={false}>
                    {active === i && (
                      <motion.p
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        transition={{ duration: 0.4, ease: EASE }}
                        className="overflow-hidden ps-5.5 text-[15.5px] leading-[1.7] text-grey"
                      >
                        <span className="block pt-2">{c.body}</span>
                      </motion.p>
                    )}
                  </AnimatePresence>
                </button>
              ))}
            </div>
            <Reveal delay={0.1}>
              <p dir="ltr" className="mt-10 text-[22px] font-medium tracking-[-0.02em] text-ink rtl:text-end">
                {t.tagline}
              </p>
              <p className="mt-3 max-w-[52ch] text-[16px] leading-[1.7] text-grey">{t.closing}</p>
            </Reveal>
          </div>
        </div>
      </div>
    </Section>
  );
}

/* ================================================================
   04 — Growth Throughout the Patient Journey: a circular lifecycle
   ================================================================ */

const N = 7;
const nodePos = (i: number, r = 41) => {
  const a = (-90 + (360 / N) * i) * (Math.PI / 180);
  return { x: 50 + r * Math.cos(a), y: 50 + r * Math.sin(a) };
};

export function Journey() {
  const site = useT();
  const t = site.journey;
  const [i, setI] = useState(0);
  const [playing, setPlaying] = useState(true);
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.35 });
  const s = t.stages[i];

  useEffect(() => {
    if (!playing || reduce || !inView) return;
    const id = setTimeout(() => setI(v => (v + 1) % N), 7000);
    return () => clearTimeout(id);
  }, [i, playing, reduce, inView]);

  const go = (n: number) => {
    setPlaying(false);
    setI((n + N) % N);
  };

  // progress arc around the ring
  const R = 41;
  const C = 2 * Math.PI * R;
  const frac = (i + 1) / N;

  return (
    <Section id="journey" label="journey-title">
      <div className={frame}>
        <Head id="journey-title" eyebrow={t.eyebrow} title={t.title} body={t.body} />

        <div ref={ref} className="mt-14 grid items-start gap-10 lg:mt-20 lg:grid-cols-[minmax(0,0.95fr)_minmax(0,1.05fr)] lg:gap-16">
          {/* ring */}
          <div className="relative mx-auto aspect-square w-full max-w-[520px]" dir="ltr">
            <svg viewBox="0 0 100 100" className="absolute inset-0 size-full -rotate-0" aria-hidden>
              <circle cx="50" cy="50" r={R} fill="none" stroke="#d9dde7" strokeWidth="0.35" />
              <motion.circle
                cx="50"
                cy="50"
                r={R}
                fill="none"
                stroke="#1b52e8"
                strokeWidth="0.7"
                strokeLinecap="round"
                strokeDasharray={C}
                animate={{ strokeDashoffset: C * (1 - frac) }}
                transition={{ duration: 0.9, ease: EASE }}
                transform="rotate(-90 50 50)"
              />
              <circle cx="50" cy="50" r="27" fill="none" stroke="#d9dde7" strokeWidth="0.25" strokeDasharray="0.6 1.6" className="bx-spin-slow" />
              {/* spoke to the active stage */}
              <motion.line
                x1="50"
                y1="50"
                animate={{ x2: nodePos(i, R - 5).x, y2: nodePos(i, R - 5).y }}
                transition={{ duration: 0.7, ease: EASE }}
                stroke="#1b52e8"
                strokeWidth="0.35"
                className="bx-flow"
              />
            </svg>

            {/* centre */}
            <div className="absolute start-1/2 top-1/2 grid size-[30%] -translate-x-1/2 -translate-y-1/2 place-items-center rounded-full border border-line bg-white shadow-[0_30px_60px_-30px_rgb(27_82_232/0.45)]">
              <div className="flex flex-col items-center gap-1.5">
                <Mark className="h-6 w-auto text-navy sm:h-8" />
                <AnimatePresence mode="wait">
                  <motion.span
                    key={i}
                    initial={{ opacity: 0, y: 4 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -4 }}
                    transition={{ duration: 0.3 }}
                    className="font-mono text-[10px] text-grey sm:text-[11px]"
                  >
                    {String(i + 1).padStart(2, '0')} / 07
                  </motion.span>
                </AnimatePresence>
              </div>
            </div>

            {/* nodes */}
            <div role="tablist" aria-label={t.eyebrow}>
              {t.stages.map((st, n) => {
                const p = nodePos(n, R);
                const on = n === i;
                const done = n < i;
                return (
                  <button
                    key={st.name}
                    role="tab"
                    id={`jt-${n}`}
                    aria-selected={on}
                    aria-controls="journey-panel"
                    onClick={() => go(n)}
                    style={{ left: `${p.x}%`, top: `${p.y}%` }}
                    className="group absolute -translate-x-1/2 -translate-y-1/2"
                  >
                    <span
                      className={cn(
                        'grid size-11 place-items-center rounded-full border font-mono text-[12px] transition-all duration-300 sm:size-13',
                        on ? 'scale-110 border-accent bg-accent text-white shadow-[0_10px_30px_-8px_rgb(27_82_232/0.7)]' : done ? 'border-accent/40 bg-white text-accent' : 'border-line bg-white text-grey group-hover:border-ink/30',
                      )}
                    >
                      {String(n + 1).padStart(2, '0')}
                    </span>
                    <span
                      className={cn(
                        'absolute start-1/2 top-full mt-1.5 hidden -translate-x-1/2 whitespace-nowrap text-[12px] font-medium sm:block',
                        on ? 'text-ink' : 'text-grey',
                      )}
                    >
                      {st.name}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>

          {/* panel */}
          <div>
            <div className="mb-4 flex items-center justify-between gap-3">
              <div className="flex items-center gap-2">
                <button type="button" onClick={() => go(i - 1)} aria-label={t.prev} className="grid size-10 place-items-center rounded-full border border-line bg-white text-ink transition-colors hover:border-ink/40">
                  <ChevronLeft className="size-4 rtl:-scale-x-100" />
                </button>
                <button type="button" onClick={() => go(i + 1)} aria-label={t.next} className="grid size-10 place-items-center rounded-full border border-line bg-white text-ink transition-colors hover:border-ink/40">
                  <ChevronRight className="size-4 rtl:-scale-x-100" />
                </button>
              </div>
              <button
                type="button"
                onClick={() => setPlaying(p => !p)}
                className="inline-flex h-10 items-center gap-2 rounded-full px-3 text-[13px] text-grey transition-colors hover:text-ink"
              >
                {playing ? <Pause className="size-3.5" /> : <Play className="size-3.5" />}
                {playing ? t.pause : t.autoplay}
              </button>
            </div>

            <AnimatePresence mode="wait">
              <motion.div
                key={i}
                id="journey-panel"
                role="tabpanel"
                aria-labelledby={`jt-${i}`}
                initial={{ opacity: 0, y: 14, filter: 'blur(6px)' }}
                animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
                exit={{ opacity: 0, y: -10, filter: 'blur(6px)' }}
                transition={{ duration: 0.45, ease: EASE }}
                className="bx-card overflow-hidden rounded-3xl"
              >
                <div className="p-6 sm:p-8">
                  <p dir="ltr" className="font-mono text-[12px] text-accent rtl:text-end">{String(i + 1).padStart(2, '0')} / 07</p>
                  <h3 dir="ltr" className="mt-2 text-[28px] font-medium tracking-[-0.02em] text-ink rtl:text-end">
                    {s.name}
                  </h3>
                  <p className="mt-2 text-[16.5px] leading-[1.7] text-grey">{s.desc}</p>

                  <div className="mt-6 rounded-2xl border border-line bg-page/70 p-4">
                    <p className="text-[12px] font-medium text-grey">{t.exampleLabel}</p>
                    <p className="mt-1 text-[15.5px] leading-[1.65] text-ink">{s.example}</p>
                    {'message' in s && s.message && (
                      <div className="mt-3 max-w-[90%] rounded-2xl rounded-ss-md bg-[#dcf8c6] px-3.5 py-2.5 text-[14px] leading-[1.65] text-[#173a1a] shadow-sm">
                        {s.message}
                        <span className="mt-1 block text-[11px] text-[#173a1a]/60">{t.messageLabel}</span>
                      </div>
                    )}
                  </div>

                  <p className="mt-6 text-[12px] font-medium text-grey">{t.workflowLabel}</p>
                  <WorkflowChain steps={s.chain} k={i} />
                </div>
                <div className="grid border-t border-line sm:grid-cols-2">
                  <div className="p-5 sm:px-8">
                    <p className="text-[12px] text-grey">{t.productLabel}</p>
                    <p dir="ltr" className="mt-1 text-[15px] font-medium text-ink rtl:text-end">
                      {s.product}
                    </p>
                  </div>
                  <div className="border-t border-line bg-[#f2fbf7] p-5 sm:border-s sm:border-t-0 sm:px-8">
                    <p className="text-[12px] text-[#0b8a63]">{t.outcomeLabel}</p>
                    <p dir="ltr" className="mt-1 flex items-center gap-2 text-[15px] font-medium text-ink rtl:justify-end">
                      <Sparkles className="size-4 text-mint" aria-hidden />
                      {s.outcome}
                    </p>
                  </div>
                </div>
              </motion.div>
            </AnimatePresence>
          </div>
        </div>

        <Reveal className="mt-16 flex flex-col items-start justify-between gap-6 border-t border-line pt-10 lg:flex-row lg:items-center">
          <div>
            <p className="max-w-[60ch] text-[18px] leading-[1.65] text-ink">{t.closing}</p>
            <p className="mt-2 text-[13px] text-grey">{t.note}</p>
          </div>
          <CtaButton href={href(site.locale, 'demo')}>{site.cta}</CtaButton>
        </Reveal>
      </div>
    </Section>
  );
}

/** A workflow chain that lights up one step after another. */
export function WorkflowChain({ steps, k, tone = 'light' }: { steps: string[]; k: number | string; tone?: 'light' | 'dark' }) {
  const reduce = useReducedMotion();
  return (
    <ol dir="ltr" className="mt-3 flex flex-wrap items-center gap-y-3">
      {steps.map((step, n) => (
        <li key={`${k}-${n}`} className="flex items-center">
          <motion.span
            initial={reduce ? false : { opacity: 0.25, scale: 0.96 }}
            animate={{ opacity: 1, scale: 1 }}
            transition={{ delay: 0.25 + n * 0.45, duration: 0.4 }}
            className={cn(
              'inline-flex items-center gap-1.5 rounded-full border px-3 py-1.5 text-[12.5px] font-medium',
              tone === 'dark'
                ? n === steps.length - 1 ? 'border-mint/50 bg-mint/15 text-white' : 'border-white/15 bg-white/5 text-white/80'
                : n === steps.length - 1 ? 'border-mint/40 bg-[#ecfaf4] text-[#0b6b4d]' : 'border-line bg-white text-ink',
            )}
          >
            <motion.span
              aria-hidden
              initial={reduce ? false : { backgroundColor: '#c6cddb' }}
              animate={{ backgroundColor: n === steps.length - 1 ? '#12b886' : '#1b52e8' }}
              transition={{ delay: 0.25 + n * 0.45, duration: 0.3 }}
              className="size-1.5 rounded-full"
            />
            {step}
          </motion.span>
          {n < steps.length - 1 && (
            <motion.span
              aria-hidden
              initial={reduce ? false : { scaleX: 0 }}
              animate={{ scaleX: 1 }}
              transition={{ delay: 0.45 + n * 0.45, duration: 0.3 }}
              className={cn('mx-1.5 h-px w-5 origin-left', tone === 'dark' ? 'bg-white/30' : 'bg-ink/25')}
            />
          )}
        </li>
      ))}
    </ol>
  );
}

export { Tag };
