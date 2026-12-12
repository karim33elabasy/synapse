'use client';

import { useEffect, useId, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { LayoutGrid, Megaphone, Sparkles, TrendingUp } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '../Reveal';
import { HomeAHead } from './homeA-head';

const EASE = [0.22, 1, 0.36, 1] as const;

/* Three links of the same family as the logo mark (rounded squares turned 45 degrees), meeting in one core. */
const CORE = [300, 318] as const;
const LINKS = [
  { c: [300, 208], from: '#2d74f5', to: '#22b8d8', solid: '#2d74f5', icon: Megaphone, ip: [300, 150], lp: [300, 44] },
  { c: [205, 372], from: '#14275a', to: '#2d4a9a', solid: '#14275a', icon: LayoutGrid, ip: [158, 396], lp: [150, 548] },
  { c: [395, 372], from: '#6b4eeb', to: '#9a6bff', solid: '#6b4eeb', icon: Sparkles, ip: [442, 396], lp: [450, 548] },
] as const;
const S = 196; // side of a link
const BO = {
  en: 'Point at a shape to see what it adds. Alone each one helps. Together they meet in one place: your clinic growing.',
  ar: 'أشّر على أي شكل عشان تشوف دوره. كل واحد لوحده بيساعد، ومع بعض بيتقابلوا في حاجة واحدة: عيادتك بتكبر.',
};

export function Ecosystem() {
  const site = useT();
  const t = site.ecosystem;
  const uid = useId().replace(/:/g, '');
  const reduce = useReducedMotion() ?? false;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.3 });
  const [active, setActive] = useState(0);
  const [held, setHeld] = useState(false);

  useEffect(() => {
    if (held || reduce || !inView) return;
    const id = window.setInterval(() => setActive((a) => (a + 1) % 3), 3600);
    return () => window.clearInterval(id);
  }, [held, reduce, inView]);

  const pick = (i: number) => {
    setHeld(true);
    setActive(i);
  };
  const onKey = (e: React.KeyboardEvent, i: number) => {
    const d = e.key === 'ArrowDown' || e.key === 'ArrowRight' ? 1 : e.key === 'ArrowUp' || e.key === 'ArrowLeft' ? -1 : 0;
    if (!d) return;
    e.preventDefault();
    const n = (i + d + 3) % 3;
    pick(n);
    document.getElementById(`eco-tab-${n}`)?.focus();
  };
  const g = (n: string | number) => `eco-${n}-${uid}`;

  return (
    <section id="ecosystem" aria-labelledby="eco-title" className="relative isolate overflow-clip border-t border-line bg-white py-16 md:py-24 lg:py-[128px]">
      <style>{`
        @keyframes eco-in { 0% { transform: translate(0,0); opacity: 0 } 20% { opacity: 1 } 80% { opacity: 1 } 100% { transform: translate(var(--dx), var(--dy)); opacity: 0 } }
        @keyframes eco-spin { to { transform: rotate(360deg) } }
        @keyframes eco-dash { to { stroke-dashoffset: -28 } }
        @keyframes eco-ping { 0% { transform: scale(1); opacity: .5 } 100% { transform: scale(1.9); opacity: 0 } }
        @keyframes eco-float { 50% { transform: translateY(-5px) } }
        .eco-dot { animation: eco-in 2.6s cubic-bezier(.5,0,.3,1) infinite; }
        .eco-orbit { transform-origin: 300px 318px; animation: eco-spin 60s linear infinite; }
        .eco-flow { animation: eco-dash 1.4s linear infinite; }
        .eco-ping { transform-origin: 300px 318px; animation: eco-ping 2.8s ease-out infinite; }
        .eco-float { animation: eco-float 6s ease-in-out infinite; }
        .eco-paused * { animation-play-state: paused !important; }
        @media (prefers-reduced-motion: reduce) { .eco-dot, .eco-orbit, .eco-flow, .eco-ping, .eco-float { animation: none; } .eco-dot, .eco-ping { opacity: 0; } }
      `}</style>
      <div aria-hidden className="hair-grid absolute inset-0 -z-10 [mask-image:radial-gradient(ellipse_55%_60%_at_28%_60%,#000_5%,transparent_75%)] rtl:[mask-image:radial-gradient(ellipse_55%_60%_at_72%_60%,#000_5%,transparent_75%)]" />

      <div className="container-x">
        <HomeAHead wide eyebrow={t.eyebrow} title={<span id="eco-title">{t.title}</span>} lead={t.body} />

        <div ref={ref} className={`mt-10 grid items-center gap-10 lg:mt-14 lg:grid-cols-12 lg:gap-12 ${inView ? '' : 'eco-paused'}`}>
          {/* illustration */}
          <Reveal className="lg:col-span-7">
            <div dir="ltr" className="relative mx-auto w-full max-w-[600px]">
              <svg viewBox="0 0 600 640" className="block h-auto w-full overflow-visible" role="img" aria-label={`${t.tagline} ${t.circles.map((c) => c.title).join(', ')}: ${t.outcome}`}>
                <defs>
                  {LINKS.map((l, i) => (
                    <linearGradient key={i} id={g(i)} x1="0" y1="0" x2="1" y2="1">
                      <stop offset="0" stopColor={l.from} />
                      <stop offset="1" stopColor={l.to} />
                    </linearGradient>
                  ))}
                  <linearGradient id={g('out')} x1="0" y1="0" x2="1" y2="0">
                    <stop offset="0" stopColor="#2d74f5" />
                    <stop offset="1" stopColor="#6b4eeb" />
                  </linearGradient>
                  <radialGradient id={g('halo')}>
                    <stop offset="0" stopColor="#2d74f5" stopOpacity="0.16" />
                    <stop offset="1" stopColor="#2d74f5" stopOpacity="0" />
                  </radialGradient>
                  <filter id={g('sh')} x="-50%" y="-50%" width="200%" height="200%">
                    <feDropShadow dx="0" dy="10" stdDeviation="12" floodColor="#14275a" floodOpacity="0.18" />
                  </filter>
                </defs>

                <circle cx={CORE[0]} cy={CORE[1]} r="250" fill={`url(#${g('halo')})`} />
                <g className="eco-orbit">
                  <circle cx={CORE[0]} cy={CORE[1]} r="262" fill="none" stroke="var(--color-line)" strokeDasharray="2 9" strokeWidth="1.5" />
                  <circle cx={CORE[0]} cy={CORE[1] - 262} r="4" fill="#2d74f5" />
                  <circle cx={CORE[0] + 227} cy={CORE[1] + 131} r="4" fill="#6b4eeb" />
                  <circle cx={CORE[0] - 227} cy={CORE[1] + 131} r="4" fill="#14275a" />
                </g>

                <g className="eco-float">
                  {LINKS.map((l, i) => {
                    const on = active === i;
                    const Icon = l.icon;
                    return (
                      <g
                        key={i}
                        onPointerEnter={() => pick(i)}
                        onClick={() => pick(i)}
                        className="cursor-pointer"
                        style={{ transformOrigin: `${l.c[0]}px ${l.c[1]}px`, transform: `scale(${on ? 1.045 : 1})`, opacity: on ? 1 : 0.5, transition: 'transform .7s cubic-bezier(.22,1,.36,1), opacity .5s' }}
                      >
                        <rect x={l.c[0] - S / 2} y={l.c[1] - S / 2} width={S} height={S} rx="62" transform={`rotate(45 ${l.c[0]} ${l.c[1]})`} fill={`url(#${g(i)})`} fillOpacity={on ? 0.1 : 0.04} stroke={`url(#${g(i)})`} strokeWidth="17" style={{ transition: 'fill-opacity .5s' }} />
                        <g style={{ color: l.solid }}>
                          <Icon x={l.ip[0] - 15} y={l.ip[1] - 15} width={30} height={30} strokeWidth={1.6} aria-hidden />
                        </g>
                      </g>
                    );
                  })}

                  {/* each capability feeds the core */}
                  {LINKS.map((l, i) =>
                    [0, 1.3].map((d) => (
                      <circle
                        key={`${i}-${d}`}
                        className="eco-dot"
                        cx={l.ip[0]}
                        cy={l.ip[1]}
                        r="4"
                        fill={l.solid}
                        style={{ ['--dx' as string]: `${CORE[0] - l.ip[0]}px`, ['--dy' as string]: `${CORE[1] - l.ip[1]}px`, animationDelay: `${d + i * 0.45}s` }}
                      />
                    )),
                  )}

                  {/* the Bondx core */}
                  <circle className="eco-ping" cx={CORE[0]} cy={CORE[1]} r="46" fill="none" stroke="#2d74f5" strokeWidth="1.5" />
                  <circle cx={CORE[0]} cy={CORE[1]} r="54" fill="#fff" filter={`url(#${g('sh')})`} />
                  <circle cx={CORE[0]} cy={CORE[1]} r="54" fill="none" stroke="var(--color-line)" />
                  <svg x={CORE[0] - 27} y={CORE[1] - 27} width="54" height="34.6" viewBox="150 280 724 464" fill="none">
                    <rect x="212" y="344" width="336" height="336" rx="106" transform="rotate(45 380 512)" stroke="#14275A" strokeWidth="68" />
                    <rect x="476" y="344" width="336" height="336" rx="106" transform="rotate(45 644 512)" stroke={`url(#${g('out')})`} strokeWidth="68" />
                  </svg>
                  <text x={CORE[0]} y={CORE[1] + 30} textAnchor="middle" fontSize="14" fontWeight="700" fill="#0b1235" style={{ fontFamily: 'var(--font-display)' }}>
                    {t.center}
                  </text>
                </g>

                {/* titles */}
                {LINKS.map((l, i) => (
                  <text
                    key={i}
                    x={l.lp[0]}
                    y={l.lp[1]}
                    textAnchor="middle"
                    fontWeight="600"
                    paintOrder="stroke"
                    stroke="#fff"
                    strokeWidth="7"
                    strokeLinejoin="round"
                    onPointerEnter={() => pick(i)}
                    onClick={() => pick(i)}
                    className="cursor-pointer select-none text-[23px] sm:text-[17px]"
                    fill={active === i ? l.solid : '#5e6b8c'}
                    style={{ fontFamily: 'var(--font-display)', transition: 'fill .4s' }}
                  >
                    {t.circles[i].title}
                  </text>
                ))}

                {/* into the outcome */}
                <line x1={CORE[0]} y1={CORE[1] + 58} x2={CORE[0]} y2="584" stroke={`url(#${g('out')})`} strokeWidth="2" strokeDasharray="4 10" strokeLinecap="round" className="eco-flow" gradientUnits="userSpaceOnUse" />
                <path d="M293 577 L300 586 L307 577" fill="none" stroke="#6b4eeb" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
              </svg>
              <div className="pointer-events-none absolute inset-x-0 bottom-0 flex justify-center">
                <p className="inline-flex h-11 items-center gap-2.5 rounded-full bg-ink px-5 text-[14.5px] font-medium text-white shadow-[0_18px_36px_-16px_rgb(11_18_53/0.6)] sm:px-6 sm:text-[15.5px]">
                  <TrendingUp className="size-4 text-[#7fb0ff]" strokeWidth={1.9} aria-hidden />
                  {t.outcome}
                </p>
              </div>
            </div>
          </Reveal>

          {/* the three capabilities */}
          <div className="lg:col-span-5">
            <Reveal>
              <p dir="ltr" className="font-display text-[clamp(22px,2.3vw,28px)] font-semibold leading-tight tracking-[-0.012em] rtl:text-end">
                <span className="bg-gradient-to-r from-blue to-violet bg-clip-text text-transparent">{t.tagline}</span>
              </p>
            </Reveal>
            <div role="tablist" aria-orientation="vertical" aria-label={t.tagline} className="mt-6 grid gap-2.5">
              {t.circles.map((c, i) => {
                const on = active === i;
                const Icon = LINKS[i].icon;
                return (
                  <button
                    key={c.key}
                    id={`eco-tab-${i}`}
                    role="tab"
                    aria-selected={on}
                    aria-controls={`eco-panel-${i}`}
                    tabIndex={on ? 0 : -1}
                    onClick={() => pick(i)}
                    onPointerEnter={(e) => e.pointerType === 'mouse' && pick(i)}
                    onFocus={() => pick(i)}
                    onKeyDown={(e) => onKey(e, i)}
                    className={`relative overflow-hidden rounded-card border p-4 text-start transition-all duration-300 sm:p-5 ${on ? 'border-line bg-white shadow-[0_22px_44px_-30px_rgb(20_39_90/0.45)]' : 'border-transparent bg-page hover:border-line'}`}
                  >
                    <span aria-hidden className="absolute inset-y-0 start-0 w-[3px] origin-top rounded-full transition-transform duration-500" style={{ background: `linear-gradient(${LINKS[i].from}, ${LINKS[i].to})`, transform: `scaleY(${on ? 1 : 0})` }} />
                    <span className="flex items-center gap-3.5">
                      <span className="grid size-10 shrink-0 place-items-center rounded-xl transition-colors duration-300" style={{ color: on ? '#fff' : LINKS[i].solid, background: on ? `linear-gradient(135deg, ${LINKS[i].from}, ${LINKS[i].to})` : 'var(--color-tint)' }}>
                        <Icon className="size-[19px]" strokeWidth={1.7} aria-hidden />
                      </span>
                      <span dir="ltr" className="font-display text-[18px] font-semibold tracking-[-0.01em] text-ink">
                        {c.title}
                      </span>
                    </span>
                    <AnimatePresence initial={false}>
                      {on && (
                        <motion.span
                          id={`eco-panel-${i}`}
                          role="tabpanel"
                          initial={{ height: 0, opacity: 0 }}
                          animate={{ height: 'auto', opacity: 1 }}
                          exit={{ height: 0, opacity: 0 }}
                          transition={{ duration: reduce ? 0 : 0.45, ease: EASE }}
                          className="block overflow-hidden"
                        >
                          <span className="block pt-3 text-[15.5px] leading-relaxed text-muted sm:ps-[54px]">{c.body}</span>
                        </motion.span>
                      )}
                    </AnimatePresence>
                  </button>
                );
              })}
            </div>
            <Reveal delay={0.1}>
              <p className="mt-7 border-s-2 border-blue/40 ps-4 text-[16px] leading-relaxed text-ink/80">{t.closing}</p>
            </Reveal>
            <BoGuide className="mt-8" text={BO} size={56} />
          </div>
        </div>
      </div>
    </section>
  );
}
