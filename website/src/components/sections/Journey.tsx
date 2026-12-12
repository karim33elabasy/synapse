'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { ArrowRight, BadgeCheck, CalendarCheck, ChevronLeft, ChevronRight, HeartHandshake, MessagesSquare, Pause, Play, Repeat, Sparkles, Stethoscope, Target, Wallet, type LucideIcon } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { BoGuide } from '@/components/BoGuide';
import { AdsSimSlot, InboxSimSlot, LifecycleSimSlot, RecallSimSlot } from '../slots';
import { Reveal } from '../Reveal';
import { HomeAHead } from './homeA-head';
import { LoyaltyVisual, TreatmentVisual } from './homeA-journey-visuals';

const EASE = [0.22, 1, 0.36, 1] as const;
const STAGE_MS = 9000;
const ICONS: LucideIcon[] = [Target, MessagesSquare, CalendarCheck, Stethoscope, Wallet, Repeat, HeartHandshake];
/** Which live simulation illustrates each stage. */
const VISUAL = ['ads', 'inbox', 'life', 'life', 'treatment', 'recall', 'loyalty'] as const;
const UI = {
  en: { stages: 'Patient journey stages', of: 'of' },
  ar: { stages: 'مراحل رحلة المريض', of: 'من' },
};
const BO = {
  en: 'Pick a stage, or let it play. Each one shows an everyday moment where a patient can drift away, and what Bondx does next.',
  ar: 'اختار مرحلة أو سيبها تشتغل لوحدها. كل مرحلة فيها موقف بيحصل كل يوم ممكن المريض يضيع فيه، وبوندكس بيعمل إيه بعده.',
};

function StageVisual({ kind, reduce }: { kind: (typeof VISUAL)[number]; reduce: boolean }) {
  if (kind === 'ads') return <AdsSimSlot />;
  if (kind === 'inbox') return <InboxSimSlot />;
  if (kind === 'life') return <LifecycleSimSlot />;
  if (kind === 'recall') return <RecallSimSlot />;
  if (kind === 'treatment') return <TreatmentVisual reduce={reduce} />;
  return <LoyaltyVisual reduce={reduce} />;
}

export function Journey() {
  const site = useT();
  const t = site.journey;
  const rtl = site.locale === 'ar';
  const ui = UI[site.locale];
  const N = t.stages.length;
  const reduce = useReducedMotion() ?? false;
  const ref = useRef<HTMLDivElement>(null);
  const rail = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.25 });
  const near = useInView(ref, { once: true, margin: '300px 0px' });
  const [i, setI] = useState(0);
  const [playing, setPlaying] = useState(true);
  const [hover, setHover] = useState(false);
  const [lit, setLit] = useState(0);
  const s = t.stages[i];
  const running = playing && !reduce && inView && !hover;

  // on phones the panel is long, so it only advances when the visitor asks
  useEffect(() => {
    if (window.matchMedia('(max-width: 767px)').matches) setPlaying(false);
  }, []);

  // autoplay
  useEffect(() => {
    if (!running) return;
    const id = window.setTimeout(() => setI((v) => (v + 1) % N), STAGE_MS);
    return () => window.clearTimeout(id);
  }, [i, running, N]);

  // the workflow chain lights up step by step
  useEffect(() => {
    if (reduce) {
      setLit(5);
      return;
    }
    setLit(0);
    if (!inView) return;
    let k = 0;
    const id = window.setInterval(() => {
      k += 1;
      setLit(k);
      if (k >= 5) window.clearInterval(id);
    }, 850);
    return () => window.clearInterval(id);
  }, [i, reduce, inView]);

  // keep the active tab visible in the scrollable rail (mobile) without moving the page
  useEffect(() => {
    const r = rail.current;
    const el = r?.querySelector<HTMLElement>(`[data-i="${i}"]`);
    if (!r || !el || r.scrollWidth <= r.clientWidth) return;
    const a = r.getBoundingClientRect();
    const b = el.getBoundingClientRect();
    r.scrollBy({ left: b.left - a.left - (a.width - b.width) / 2, behavior: reduce ? 'auto' : 'smooth' });
  }, [i, reduce]);

  const go = (n: number, focus = false) => {
    const v = (n + N) % N;
    setPlaying(false);
    setI(v);
    if (focus) window.requestAnimationFrame(() => document.getElementById(`jr-tab-${v}`)?.focus());
  };
  const onKey = (e: React.KeyboardEvent) => {
    const fwd = rtl ? 'ArrowLeft' : 'ArrowRight';
    const back = rtl ? 'ArrowRight' : 'ArrowLeft';
    if (e.key === fwd) go(i + 1, true);
    else if (e.key === back) go(i - 1, true);
    else if (e.key === 'Home') go(0, true);
    else if (e.key === 'End') go(N - 1, true);
    else return;
    e.preventDefault();
  };

  const kind = VISUAL[i];
  const ctl = 'grid size-11 place-items-center rounded-full border border-line bg-white text-ink transition-colors hover:border-ink/30';
  const msg = 'message' in s;

  return (
    <section id="journey" aria-labelledby="journey-title" className="relative isolate overflow-clip border-t border-line bg-page py-16 md:py-24 lg:py-[128px]">
      <style>{`
        @keyframes jr-fill { from { transform: scaleX(0) } to { transform: scaleX(1) } }
        .jr-fill { animation: jr-fill ${STAGE_MS}ms linear forwards; }
        .jr-hold .jr-fill { animation-play-state: paused; }
      `}</style>
      <div className="container-x">
        <div className="flex flex-col gap-6 lg:flex-row lg:items-end lg:justify-between">
          <HomeAHead wide eyebrow={t.eyebrow} title={<span id="journey-title">{t.title}</span>} lead={t.body} />
          <div className="flex shrink-0 items-center gap-2">
            <button type="button" onClick={() => setPlaying((p) => !p)} aria-pressed={playing} className="inline-flex h-11 items-center gap-2 rounded-full border border-line bg-white px-4 text-[14px] font-medium text-ink transition-colors hover:border-ink/30">
              {playing ? <Pause className="size-4" strokeWidth={1.8} aria-hidden /> : <Play className="size-4" strokeWidth={1.8} aria-hidden />}
              {playing ? t.pause : t.autoplay}
            </button>
            <button type="button" onClick={() => go(i - 1)} aria-label={t.prev} title={t.prev} className={ctl}>
              <ChevronLeft className="size-[18px] rtl:-scale-x-100" strokeWidth={1.8} aria-hidden />
            </button>
            <button type="button" onClick={() => go(i + 1)} aria-label={t.next} title={t.next} className={ctl}>
              <ChevronRight className="size-[18px] rtl:-scale-x-100" strokeWidth={1.8} aria-hidden />
            </button>
          </div>
        </div>

        <div ref={ref} className={`mt-10 lg:mt-14 ${running ? '' : 'jr-hold'}`} onPointerEnter={(e) => e.pointerType === 'mouse' && setHover(true)} onPointerLeave={() => setHover(false)}>
          {/* stage rail */}
          <div ref={rail} className="-mx-5 overflow-x-auto px-5 [scrollbar-width:none] sm:-mx-8 sm:px-8 lg:mx-0 lg:overflow-visible lg:px-0 [&::-webkit-scrollbar]:hidden">
            <div role="tablist" aria-label={ui.stages} onKeyDown={onKey} className="relative flex w-max gap-2 lg:grid lg:w-full lg:grid-cols-7 lg:gap-0">
              {/* track */}
              <span aria-hidden className="absolute inset-x-[7.14%] top-[21px] hidden h-px bg-line lg:block" />
              <span aria-hidden className="absolute inset-x-[7.14%] top-[20px] hidden h-[3px] lg:block">
                <span className="block h-full origin-left rounded-full bg-gradient-to-r from-blue to-violet transition-transform duration-700 ease-out rtl:origin-right rtl:bg-gradient-to-l" style={{ transform: `scaleX(${i / (N - 1)})` }} />
              </span>
              {t.stages.map((st, n) => {
                const on = n === i;
                const done = n < i;
                const Icon = ICONS[n];
                return (
                  <button
                    key={st.name}
                    id={`jr-tab-${n}`}
                    data-i={n}
                    role="tab"
                    aria-selected={on}
                    aria-controls="jr-panel"
                    tabIndex={on ? 0 : -1}
                    onClick={() => go(n)}
                    className={`group relative flex min-h-11 shrink-0 items-center gap-2 rounded-full border px-3.5 py-2 transition-colors lg:flex-col lg:gap-3 lg:rounded-none lg:border-0 lg:bg-transparent lg:px-1 lg:py-0 ${on ? 'border-blue/40 bg-white text-ink' : 'border-line bg-white/60 text-muted'}`}
                  >
                    <span className={`relative grid size-7 shrink-0 place-items-center rounded-full border transition-all duration-500 lg:size-[42px] ${on ? 'border-transparent bg-gradient-to-br from-blue to-violet text-white shadow-[0_10px_24px_-10px_rgb(45_116_245/0.9)] lg:scale-110' : done ? 'border-blue/30 bg-tint text-blue' : 'border-line bg-white text-muted group-hover:border-ink/30 group-hover:text-ink'}`}>
                      <Icon className="size-3.5 lg:size-[18px]" strokeWidth={1.7} aria-hidden />
                    </span>
                    <span dir="ltr" className={`whitespace-nowrap text-[14px] font-medium transition-colors lg:text-[14.5px] ${on ? 'text-ink' : 'group-hover:text-ink'}`}>
                      {st.name}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>

          {/* stage panel */}
          <div id="jr-panel" role="tabpanel" aria-labelledby={`jr-tab-${i}`} className="relative mt-6 overflow-hidden rounded-panel border border-line bg-white shadow-[0_40px_80px_-60px_rgb(20_39_90/0.5)] lg:mt-9">
            <span aria-hidden className="absolute inset-x-0 top-0 z-10 block h-[3px] bg-line/60">
              {playing && !reduce && <span key={i} className="jr-fill block h-full origin-left bg-gradient-to-r from-blue to-violet rtl:origin-right rtl:bg-gradient-to-l" />}
            </span>

            <div className="grid xl:grid-cols-12">
              <div className="p-5 sm:p-8 xl:col-span-4 xl:p-9">
                <AnimatePresence mode="wait" initial={false}>
                  <motion.div key={i} className="md:grid md:grid-cols-2 md:items-start md:gap-10 xl:block" initial={reduce ? false : { opacity: 0, y: 14 }} animate={{ opacity: 1, y: 0 }} exit={reduce ? undefined : { opacity: 0, y: -10, transition: { duration: 0.2 } }} transition={{ duration: 0.5, ease: EASE }}>
                    <div>
                    <p className="font-mono text-[12px] tracking-[0.08em] text-blue rtl:text-end" dir="ltr">
                      {String(i + 1).padStart(2, '0')} <span className="text-muted">/ {String(N).padStart(2, '0')}</span>
                    </p>
                    <h3 dir="ltr" className="mt-3 font-display text-[clamp(26px,2.6vw,33px)] font-semibold leading-[1.08] tracking-[-0.015em] rtl:text-end">
                      {s.name}
                    </h3>
                    <p className="mt-3 text-[17px] leading-relaxed text-muted">{s.desc}</p>
                    </div>

                    <div>
                    <div className="mt-6 rounded-card md:mt-0 xl:mt-6 border border-line bg-page p-4">
                      <p className="font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[13px] rtl:tracking-normal">{t.exampleLabel}</p>
                      <p className="mt-1.5 text-[16px] leading-relaxed text-ink">{s.example}</p>
                    </div>

                    <dl className="mt-6 grid gap-4 sm:grid-cols-2 xl:grid-cols-1">
                      <div>
                        <dt className="font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[13px] rtl:tracking-normal">{t.productLabel}</dt>
                        <dd dir="ltr" className="mt-1.5 flex items-start gap-2 text-[15px] font-medium leading-snug text-ink rtl:flex-row-reverse rtl:text-end">
                          <Sparkles className="mt-0.5 size-4 shrink-0 text-violet" strokeWidth={1.8} aria-hidden />
                          {s.product}
                        </dd>
                      </div>
                      <div>
                        <dt className="font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[13px] rtl:tracking-normal">{t.outcomeLabel}</dt>
                        <dd dir="auto" className="mt-1.5 flex items-start gap-2 text-[15px] font-medium leading-snug text-ink">
                          <BadgeCheck className="mt-0.5 size-4 shrink-0 text-blue" strokeWidth={1.8} aria-hidden />
                          <span className="bg-gradient-to-r from-blue to-violet bg-clip-text text-transparent">{s.outcome}</span>
                        </dd>
                      </div>
                    </dl>
                    </div>
                  </motion.div>
                </AnimatePresence>
              </div>

              {/* stage visual: the matching live simulation, mounted only for the active stage */}
              <div className="relative border-t border-line bg-gradient-to-br from-tint/70 via-page to-white p-3 sm:p-6 xl:col-span-8 xl:border-s xl:border-t-0">
                <div aria-hidden className="hair-grid absolute inset-0 [mask-image:radial-gradient(ellipse_70%_70%_at_50%_50%,#000_10%,transparent_80%)]" />
                <div className={`relative flex items-center ${msg || kind === 'loyalty' ? 'min-h-[300px]' : 'sm:min-h-[420px]'} xl:h-full xl:min-h-[447px]`}>
                  <AnimatePresence mode="wait" initial={false}>
                    <motion.div key={kind} className="w-full" initial={reduce ? false : { opacity: 0, scale: 0.98 }} animate={{ opacity: 1, scale: 1 }} exit={reduce ? undefined : { opacity: 0, transition: { duration: 0.2 } }} transition={{ duration: 0.5, ease: EASE }}>
                      {near && <StageVisual kind={kind} reduce={reduce} />}
                    </motion.div>
                  </AnimatePresence>
                </div>
              </div>
            </div>

            {/* workflow chain */}
            <div className="border-t border-line p-5 sm:px-8 sm:py-6 lg:px-10">
              <p dir="ltr" className="font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:text-end">
                {t.workflowLabel}
              </p>
              <ol className="mt-4 grid gap-0 lg:grid-cols-4 lg:gap-5">
                {s.chain.map((step, n) => {
                  const on = lit > n;
                  const last = n === s.chain.length - 1;
                  return (
                    <li key={`${i}-${n}`} className="relative flex gap-3 pb-4 last:pb-0 lg:block lg:pb-0">
                      {/* connector */}
                      {!last && (
                        <>
                          <span aria-hidden className="absolute start-[13px] top-7 h-[calc(100%-28px)] w-px bg-line lg:hidden">
                            <span className="block h-full w-full origin-top bg-blue transition-transform duration-700" style={{ transform: `scaleY(${lit > n + 1 ? 1 : 0})` }} />
                          </span>
                          <span aria-hidden className="absolute -end-[10px] top-1/2 z-10 hidden -translate-y-1/2 translate-x-1/2 lg:block rtl:-translate-x-1/2">
                            <ArrowRight className={`size-4 transition-colors duration-500 rtl:-scale-x-100 ${lit > n + 1 ? 'text-blue' : 'text-line'}`} strokeWidth={2} />
                          </span>
                        </>
                      )}
                      <span className={`relative z-10 grid size-7 shrink-0 place-items-center rounded-full font-mono text-[11.5px] transition-all duration-500 lg:hidden ${on ? (last ? 'bg-gradient-to-br from-blue to-violet text-white' : 'bg-blue text-white') : 'border border-line bg-white text-muted'}`}>{n + 1}</span>
                      <span
                        className={`flex min-h-0 flex-1 items-center gap-2.5 pt-0.5 text-[15px] font-medium leading-snug transition-all duration-500 lg:h-full lg:min-h-[58px] lg:rounded-card lg:border lg:px-4 lg:py-3 lg:pt-3 ${
                          on
                            ? last
                              ? 'text-ink lg:border-transparent lg:bg-gradient-to-br lg:from-blue lg:to-violet lg:text-white lg:shadow-[0_16px_30px_-18px_rgb(45_116_245/0.9)]'
                              : 'text-ink lg:border-blue/30 lg:bg-tint/60'
                            : 'text-muted/60 lg:border-line lg:bg-white'
                        }`}
                      >
                        <span className={`hidden font-mono text-[11.5px] lg:inline ${on ? (last ? 'text-white/70' : 'text-blue') : 'text-muted/60'}`} dir="ltr">
                          {String(n + 1).padStart(2, '0')}
                        </span>
                        <span dir="auto">{step}</span>
                      </span>
                    </li>
                  );
                })}
              </ol>
            </div>
          </div>

          <p className="mt-4 text-[13px] leading-relaxed text-muted">{t.note}</p>
        </div>

        <div className="mt-12 grid items-end gap-8 lg:mt-16 lg:grid-cols-12 lg:gap-10">
          <Reveal className="lg:col-span-7">
            <p className="max-w-[34ch] text-balance font-display text-[clamp(22px,2.5vw,30px)] font-semibold leading-[1.25] tracking-[-0.01em] text-ink rtl:leading-[1.6] rtl:tracking-normal">{t.closing}</p>
          </Reveal>
          <div className="lg:col-span-5">
            <BoGuide text={BO} size={56} />
          </div>
        </div>
      </div>
    </section>
  );
}
