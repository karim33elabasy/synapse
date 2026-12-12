'use client';

import { useEffect, useId, useRef, useState } from 'react';
import { motion, useInView, useReducedMotion } from 'motion/react';
import { ChevronsDown } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '../Reveal';
import { HomeAHead } from './homeA-head';

const EASE = [0.22, 1, 0.36, 1] as const;

/*
 * The iceberg, in a 1000 x 600 box with the waterline at y = 150.
 * The submerged mass is cut into eight shards, one per leak. Sizes are symbolic.
 * c = where the number sits, e = x of the outer edge at that height (the leader line starts there).
 */
const SHARDS = [
  { d: 'M420 150 L506 150 L492 258 L320 265 L340 212 Z', c: [412, 212], e: 343 },
  { d: 'M506 150 L592 150 L668 215 L685 270 L492 258 Z', c: [585, 214], e: 667 },
  { d: 'M320 265 L492 258 L512 362 L308 352 L300 318 Z', c: [404, 312], e: 302 },
  { d: 'M492 258 L685 270 L700 320 L692 358 L512 362 Z', c: [602, 314], e: 698 },
  { d: 'M308 352 L512 362 L498 462 L352 462 L328 430 Z', c: [416, 412], e: 323 },
  { d: 'M512 362 L692 358 L676 430 L650 466 L498 462 Z', c: [598, 414], e: 680 },
  { d: 'M352 462 L498 462 L505 572 L398 524 Z', c: [440, 504], e: 383 },
  { d: 'M498 462 L650 466 L610 520 L505 572 Z', c: [566, 502], e: 624 },
] as const;
const FILL = [0.62, 0.5, 0.46, 0.4, 0.34, 0.3, 0.24, 0.2];
const BUBBLES = [
  [250, 520, 3, 0], [770, 470, 2.5, 1.6], [180, 400, 2, 3.1], [840, 560, 3, 0.8], [700, 580, 2, 2.4], [300, 585, 2.5, 4],
];

const BO = {
  en: 'Above the water is what you already see. Below it are eight places where income slips away quietly. Pick one to light it up.',
  ar: 'اللي فوق المية هو اللي إنت شايفه. واللي تحتها 8 أماكن الدخل بيضيع فيها في هدوء. اختار واحد منهم عشان ينوّر.',
};

export function HiddenRevenue() {
  const site = useT();
  const t = site.hidden;
  const uid = useId().replace(/:/g, '');
  const reduce = useReducedMotion() ?? false;
  const stage = useRef<HTMLDivElement>(null);
  const near = useInView(stage, { amount: 0.55 });
  const visible = useInView(stage, { amount: 0.15 });
  const [opened, setOpened] = useState(false);
  const [hot, setHot] = useState<number | null>(null);
  const [auto, setAuto] = useState(0);
  const revealed = opened || reduce;

  // Scrolling the iceberg into view reveals what is under the surface.
  useEffect(() => {
    if (near) setOpened(true);
  }, [near]);

  // While nobody points at a leak, a soft highlight walks through them.
  useEffect(() => {
    if (!revealed || !visible || reduce || hot !== null) return;
    const id = window.setInterval(() => setAuto((a) => (a + 1) % SHARDS.length), 2200);
    return () => window.clearInterval(id);
  }, [revealed, visible, reduce, hot]);

  const active = hot ?? (revealed && !reduce ? auto : null);
  const g = (n: string) => `hr-${n}-${uid}`;
  const hover = (i: number) => ({
    onPointerEnter: () => setHot(i),
    onPointerLeave: () => setHot(null),
    onFocus: () => setHot(i),
    onBlur: () => setHot(null),
  });

  return (
    <section id="hidden" aria-labelledby="hidden-title" className="relative isolate overflow-clip bg-deep py-16 text-white md:py-24 lg:py-[120px]">
      <style>{`
        @keyframes hr-rise { 0% { transform: translateY(0); opacity: 0 } 15% { opacity: .5 } 100% { transform: translateY(-150px); opacity: 0 } }
        @keyframes hr-wave { to { transform: translateX(-120px) } }
        @keyframes hr-bob { 50% { transform: translateY(5px) } }
        .hr-bubble { animation: hr-rise 7s linear infinite; }
        .hr-wave { animation: hr-wave 9s linear infinite; }
        .hr-bob { animation: hr-bob 7s ease-in-out infinite; }
        .hr-paused .hr-bubble, .hr-paused .hr-wave, .hr-paused .hr-bob { animation-play-state: paused; }
        @media (prefers-reduced-motion: reduce) { .hr-bubble, .hr-wave, .hr-bob { animation: none; } .hr-bubble { opacity: 0; } }
      `}</style>
      <div aria-hidden className="absolute inset-0 -z-10 [background-image:linear-gradient(to_right,rgb(255_255_255/0.035)_1px,transparent_1px),linear-gradient(to_bottom,rgb(255_255_255/0.035)_1px,transparent_1px)] [background-size:64px_64px] [mask-image:radial-gradient(ellipse_80%_70%_at_50%_30%,#000_20%,transparent_80%)]" />
      <div aria-hidden className="absolute -top-40 start-1/2 -z-10 h-[520px] w-[900px] -translate-x-1/2 rounded-full bg-[radial-gradient(closest-side,rgb(45_116_245/0.22),transparent)] rtl:translate-x-1/2" />

      <div className="container-x">
        <div className="grid gap-8 lg:grid-cols-12 lg:items-end lg:gap-10">
          <div className="lg:col-span-7">
            <HomeAHead dark wide eyebrow={t.eyebrow} title={<span id="hidden-title">{t.title}</span>} />
          </div>
          <Reveal delay={0.1} className="lg:col-span-5">
            <p className="text-[17px] leading-relaxed text-white/65">{t.body}</p>
          </Reveal>
        </div>

        <div ref={stage} className={`relative mt-10 lg:mt-14 ${visible ? '' : 'hr-paused'}`}>
          <div dir="ltr" className="relative mx-auto aspect-[460/600] w-full max-w-[460px] overflow-hidden md:aspect-[1000/600] md:max-w-none md:overflow-visible">
            <svg viewBox="0 0 1000 600" className="absolute inset-y-0 start-0 h-full w-[217.4%] max-w-none -translate-x-[27%] md:w-full md:translate-x-0" aria-hidden>
              <defs>
                <linearGradient id={g('tip')} x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0" stopColor="#ffffff" />
                  <stop offset="1" stopColor="#c9d6ff" />
                </linearGradient>
                <linearGradient id={g('mass')} x1="0" y1="150" x2="0" y2="572" gradientUnits="userSpaceOnUse">
                  <stop offset="0" stopColor="#5b8cff" />
                  <stop offset="0.55" stopColor="#6b4eeb" />
                  <stop offset="1" stopColor="#3a2bb0" />
                </linearGradient>
                <linearGradient id={g('hot')} x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0" stopColor="#7fe3f5" />
                  <stop offset="1" stopColor="#2d74f5" />
                </linearGradient>
                <linearGradient id={g('water')} x1="0" y1="150" x2="0" y2="600" gradientUnits="userSpaceOnUse">
                  <stop offset="0" stopColor="#2d74f5" stopOpacity="0.2" />
                  <stop offset="0.6" stopColor="#2d74f5" stopOpacity="0.05" />
                  <stop offset="1" stopColor="#2d74f5" stopOpacity="0" />
                </linearGradient>
                <linearGradient id={g('line')} x1="0" y1="0" x2="1" y2="0">
                  <stop offset="0" stopColor="#fff" stopOpacity="0" />
                  <stop offset="0.2" stopColor="#9fb9ff" stopOpacity="0.7" />
                  <stop offset="0.8" stopColor="#9fb9ff" stopOpacity="0.7" />
                  <stop offset="1" stopColor="#fff" stopOpacity="0" />
                </linearGradient>
                <radialGradient id={g('glow')}>
                  <stop offset="0" stopColor="#ffffff" stopOpacity="0.3" />
                  <stop offset="1" stopColor="#ffffff" stopOpacity="0" />
                </radialGradient>
                <linearGradient id={g('fade')} x1="0" y1="0" x2="1" y2="0">
                  <stop offset="0" stopColor="#fff" stopOpacity="0" />
                  <stop offset="0.22" stopColor="#fff" />
                  <stop offset="0.78" stopColor="#fff" />
                  <stop offset="1" stopColor="#fff" stopOpacity="0" />
                </linearGradient>
                <mask id={g('m')} maskUnits="userSpaceOnUse" x="0" y="150" width="1000" height="450">
                  <rect x="0" y="150" width="1000" height="450" fill={`url(#${g('fade')})`} />
                </mask>
                <clipPath id={g('sea')}>
                  <rect x="0" y="150" width="1000" height="450" />
                </clipPath>
              </defs>

              <rect x="0" y="150" width="1000" height="450" fill={`url(#${g('water')})`} mask={`url(#${g('m')})`} />
              <circle cx="505" cy="100" r="130" fill={`url(#${g('glow')})`} />

              {/* bubbles */}
              <g clipPath={`url(#${g('sea')})`}>
                {BUBBLES.map(([x, y, r, d], i) => (
                  <circle key={i} className="hr-bubble" cx={x} cy={y} r={r} fill="none" stroke="#9fb9ff" strokeOpacity="0.6" style={{ animationDelay: `${d}s` }} />
                ))}
              </g>

              <g className="hr-bob">
                {/* leader lines to the labels (desktop) */}
                <g className="hidden md:block">
                  {SHARDS.map((s, i) => {
                    const left = i % 2 === 0;
                    const on = active === i;
                    return (
                      <g key={i} style={{ opacity: revealed ? 1 : 0, transition: `opacity .6s ${0.9 + i * 0.09}s` }}>
                        <line x1={s.e + (left ? -6 : 6)} y1={s.c[1]} x2={left ? 262 : 738} y2={s.c[1]} stroke={on ? '#7fe3f5' : '#ffffff'} strokeOpacity={on ? 0.9 : 0.22} strokeWidth="1" strokeDasharray={on ? undefined : '2 5'} style={{ transition: 'stroke .3s, stroke-opacity .3s' }} />
                        <circle cx={left ? 262 : 738} cy={s.c[1]} r="2.5" fill={on ? '#7fe3f5' : '#ffffff'} fillOpacity={on ? 1 : 0.4} />
                      </g>
                    );
                  })}
                </g>

                {/* submerged mass: one shard per leak */}
                {SHARDS.map((s, i) => {
                  const on = active === i;
                  return (
                    <g
                      key={i}
                      style={{
                        opacity: revealed ? 1 : 0.1,
                        transform: revealed ? 'none' : 'translateY(14px)',
                        transition: reduce ? 'none' : `opacity .9s ${0.15 + i * 0.09}s, transform .9s cubic-bezier(.22,1,.36,1) ${0.15 + i * 0.09}s`,
                      }}
                    >
                      <path d={s.d} fill={`url(#${g('mass')})`} fillOpacity={FILL[i]} stroke="#0a1030" strokeWidth="5" strokeLinejoin="round" />
                      <path d={s.d} fill={`url(#${g('hot')})`} stroke="#0a1030" strokeWidth="5" strokeLinejoin="round" style={{ opacity: on ? 0.95 : 0, transition: 'opacity .35s' }} />
                      <path d={s.d} fill="transparent" stroke="#b9c8ff" strokeOpacity={on ? 0.9 : 0.28} strokeWidth="1" strokeLinejoin="round" className="cursor-pointer" style={{ transition: 'stroke-opacity .3s' }} onPointerEnter={() => setHot(i)} onPointerLeave={() => setHot(null)} onClick={() => setHot(i)} />
                      <text x={s.c[0]} y={s.c[1] + 5} textAnchor="middle" fontSize="15" fontWeight="600" fill={on ? '#0a1030' : '#ffffff'} fillOpacity={on ? 1 : 0.85} className="pointer-events-none select-none" style={{ fontFamily: 'var(--font-mono)', transition: 'fill .3s' }}>
                        {String(i + 1).padStart(2, '0')}
                      </text>
                    </g>
                  );
                })}

                {/* the tip above the surface */}
                <path d="M420 150 L462 92 L500 38 L526 96 L548 76 L592 150 Z" fill={`url(#${g('tip')})`} />
                <path d="M462 92 L506 150 L500 38 M506 150 L526 96 M548 76 L540 150" stroke="#9fb4f5" strokeWidth="1" fill="none" strokeOpacity="0.8" />
              </g>

              {/* waterline */}
              <rect x="0" y="149.5" width="1000" height="1" fill={`url(#${g('line')})`} />
              <g opacity="0.5">
                <path className="hr-wave" d="M0 156 q15 -5 30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0" fill="none" stroke={`url(#${g('line')})`} strokeWidth="1" />
              </g>
            </svg>

            {/* surface labels */}
            <p className="absolute bottom-[76.5%] start-0 flex items-center gap-2 text-[12.5px] font-medium text-white md:start-[4%] md:text-[13.5px]" dir={site.locale === 'ar' ? 'rtl' : 'ltr'}>
              <span aria-hidden className="size-2 rounded-full bg-white" />
              {t.surface}
            </p>
            <p className="absolute start-0 top-[26.5%] flex items-center gap-2 text-[12.5px] font-medium text-[#7fe3f5] md:start-[4%] md:text-[13.5px]" dir={site.locale === 'ar' ? 'rtl' : 'ltr'}>
              <span aria-hidden className="size-2 rounded-full bg-gradient-to-br from-[#7fe3f5] to-blue" />
              {t.below}
            </p>

            {/* reveal control */}
            {!revealed && (
              <button
                type="button"
                onClick={() => setOpened(true)}
                className="absolute start-1/2 top-[52%] inline-flex min-h-11 -translate-x-1/2 items-center gap-2 whitespace-nowrap rounded-full border border-white/25 bg-white/10 px-5 text-[14.5px] font-medium text-white backdrop-blur transition-colors hover:bg-white/20"
                dir={site.locale === 'ar' ? 'rtl' : 'ltr'}
              >
                {t.reveal}
                <ChevronsDown className="size-4 motion-safe:animate-bounce" strokeWidth={1.75} aria-hidden />
              </button>
            )}

            {/* labels around the mass (desktop) */}
            <ul className="hidden md:block">
              {t.leaks.map((leak, i) => {
                const left = i % 2 === 0;
                const on = active === i;
                return (
                  <motion.li
                    key={leak}
                    initial={false}
                    animate={{ opacity: revealed ? 1 : 0, x: revealed ? 0 : left ? -10 : 10 }}
                    transition={{ duration: reduce ? 0 : 0.6, ease: EASE, delay: reduce ? 0 : 0.9 + i * 0.09 }}
                    style={{ top: `${(SHARDS[i].c[1] / 600) * 100}%`, [left ? 'left' : 'right']: 0 }}
                    className="absolute w-[25.4%] -translate-y-1/2"
                  >
                    <button
                      type="button"
                      {...hover(i)}
                      tabIndex={revealed ? 0 : -1}
                      aria-pressed={hot === i}
                      dir={site.locale === 'ar' ? 'rtl' : 'ltr'}
                      className={`flex min-h-11 w-full items-center gap-3 rounded-xl border px-3.5 py-2.5 text-start text-[14px] leading-snug transition-colors duration-300 lg:text-[15px] ${left ? 'ltr:flex-row-reverse ltr:text-end' : 'rtl:flex-row-reverse rtl:text-end'} ${on ? 'border-[#7fe3f5]/60 bg-[#7fe3f5]/10 text-white' : 'border-white/10 bg-white/[0.04] text-white/70'}`}
                    >
                      <span className={`shrink-0 font-mono text-[12px] ${on ? 'text-[#7fe3f5]' : 'text-white/40'}`} dir="ltr">
                        {String(i + 1).padStart(2, '0')}
                      </span>
                      <span className="min-w-0 flex-1">{leak}</span>
                    </button>
                  </motion.li>
                );
              })}
            </ul>
          </div>

          {/* labels as a list (mobile) */}
          <ul className="mt-6 grid grid-cols-2 gap-2 md:hidden">
            {t.leaks.map((leak, i) => {
              const on = active === i;
              return (
                <li key={leak}>
                  <button
                    type="button"
                    {...hover(i)}
                    onClick={() => setHot(i)}
                    aria-pressed={hot === i}
                    className={`flex h-full min-h-11 w-full items-start gap-2 rounded-xl border px-3 py-2.5 text-start text-[13px] leading-snug transition-colors duration-300 ${on ? 'border-[#7fe3f5]/60 bg-[#7fe3f5]/10 text-white' : 'border-white/10 bg-white/[0.04] text-white/75'}`}
                  >
                    <span className={`mt-px shrink-0 font-mono text-[11.5px] ${on ? 'text-[#7fe3f5]' : 'text-white/40'}`} dir="ltr">
                      {String(i + 1).padStart(2, '0')}
                    </span>
                    {leak}
                  </button>
                </li>
              );
            })}
          </ul>
          <p className="mt-5 text-center text-[12.5px] text-white/45">{t.note}</p>
        </div>

        <div className="mt-12 grid gap-8 border-t border-white/10 pt-10 lg:mt-14 lg:grid-cols-12 lg:gap-10">
          <Reveal className="lg:col-span-7">
            <p className="max-w-[26ch] text-balance font-display text-[clamp(24px,2.9vw,36px)] font-semibold leading-[1.15] tracking-[-0.012em] text-white rtl:leading-[1.45] rtl:tracking-normal">{t.hook}</p>
            <p className="mt-5 max-w-[52ch] text-[17px] leading-relaxed text-white/65">{t.imagine}</p>
          </Reveal>
          <div className="lg:col-span-5 lg:self-end">
            <BoGuide tone="dark" text={BO} />
          </div>
        </div>
      </div>
    </section>
  );
}
