'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion } from 'motion/react';
import { BarChart3, Bot, Check, ClipboardCheck, Loader2, RotateCcw, Sparkles } from 'lucide-react';
import { cn } from '@/lib/utils';
import { PageHero } from './chrome';
import { FinalCta } from './home-b';
import { Arrow, EASE, Reveal, Section, frame, spot, useT } from './kit';
import { ProductVisual, type VisualKey } from './visuals';

const ICONS = { mgmt: ClipboardCheck, mkt: BarChart3, ai: Bot } as const;

export function FeaturesPage() {
  const t = useT().featuresPage;
  const [current, setCurrent] = useState('mgmt');

  useEffect(() => {
    const els = t.sections.map(s => document.getElementById(s.key)).filter(Boolean) as HTMLElement[];
    const io = new IntersectionObserver(
      entries => entries.forEach(e => e.isIntersecting && setCurrent(e.target.id)),
      { rootMargin: '-45% 0px -50% 0px' },
    );
    els.forEach(el => io.observe(el));
    return () => io.disconnect();
  }, [t.sections]);

  return (
    <>
      <PageHero title={t.title} body={t.body}>
        <ul className="mt-14 grid gap-3 sm:grid-cols-3">
          {t.sections.map((s, i) => {
            const Icon = ICONS[s.key as keyof typeof ICONS];
            return (
              <Reveal as="li" key={s.key} delay={0.4 + i * 0.08}>
                <a
                  href={`#${s.key}`}
                  onPointerMove={spot}
                  className="bx-spot bx-card group flex h-full flex-col gap-6 rounded-2xl p-5 transition-transform duration-300 hover:-translate-y-0.5"
                >
                  <span className="flex items-center justify-between">
                    <span className="grid size-10 place-items-center rounded-xl bg-accent/10 text-accent">
                      <Icon className="size-5" />
                    </span>
                    <span className="font-mono text-[12px] text-grey">{s.num}</span>
                  </span>
                  <span dir="ltr" className="flex items-center justify-between gap-2 text-[17px] font-medium text-ink">
                    {s.label}
                    <Arrow className="rotate-90 text-accent transition-transform group-hover:translate-y-0.5 rtl:-scale-x-100" />
                  </span>
                </a>
              </Reveal>
            );
          })}
        </ul>
      </PageHero>

      {/* sticky section switcher */}
      <nav aria-label={t.groupsLabel} className="sticky top-(--n3-nav-space) z-40 border-y border-line bg-page/85 backdrop-blur-xl">
        <div className={cn(frame, 'bx-noscroll flex gap-1 overflow-x-auto py-2')}>
          {t.sections.map(s => (
            <a
              key={s.key}
              href={`#${s.key}`}
              aria-current={current === s.key ? 'true' : undefined}
              className={cn(
                'relative inline-flex h-10 shrink-0 items-center gap-2 rounded-full px-4 text-[14.5px] transition-colors',
                current === s.key ? 'text-white' : 'text-grey hover:text-ink',
              )}
            >
              {current === s.key && <motion.span layoutId="feat-pill" className="absolute inset-0 rounded-full bg-ink" transition={{ duration: 0.4, ease: EASE }} />}
              <span className="relative font-mono text-[11px] opacity-60">{s.num}</span>
              <span dir="ltr" className="relative">
                {s.label}
              </span>
            </a>
          ))}
        </div>
      </nav>

      {t.sections.map((s, i) => (
        <FeatureSection key={s.key} s={s} tone={i % 2 ? 'white' : 'light'} />
      ))}

      <FinalCta minimal />
    </>
  );
}

type Sec = ReturnType<typeof useT>['featuresPage']['sections'][number];

function FeatureSection({ s, tone }: { s: Sec; tone: 'light' | 'white' }) {
  const site = useT();
  const [g, setG] = useState(0);
  const group = s.groups[g];
  return (
    <Section id={s.key} tone={tone} label={`${s.key}-title`} className="scroll-mt-40">
      <div className={frame}>
        <Reveal>
          <p className="font-mono text-[13px] text-accent">
            {s.num} — <span dir="ltr">{s.label}</span>
          </p>
        </Reveal>
        <Reveal delay={0.06}>
          <h2 id={`${s.key}-title`} className="bx-h2 mt-5 max-w-[24ch] font-normal text-ink">
            {s.title}
          </h2>
        </Reveal>
        <Reveal delay={0.12}>
          <p className="mt-6 max-w-[62ch] text-[17px] leading-[1.7] text-grey">{s.body}</p>
        </Reveal>

        <div className="mt-12 grid gap-6 lg:grid-cols-[17rem_minmax(0,1fr)] lg:gap-10">
          {/* side menu */}
          <div role="tablist" aria-orientation="vertical" aria-label={site.featuresPage.groupsLabel} className="bx-noscroll -mx-5 flex gap-2 overflow-x-auto px-5 lg:mx-0 lg:flex-col lg:gap-1 lg:overflow-visible lg:px-0">
            {s.groups.map((x, i) => (
              <button
                key={x.name}
                role="tab"
                aria-selected={g === i}
                aria-controls={`${s.key}-panel`}
                onClick={() => setG(i)}
                className={cn(
                  'relative shrink-0 rounded-xl px-4 py-3 text-start text-[14.5px] transition-colors lg:shrink',
                  g === i ? 'text-ink' : 'text-grey hover:text-ink',
                )}
              >
                {g === i && <motion.span layoutId={`${s.key}-side`} className="absolute inset-0 rounded-xl border border-line bg-white shadow-[0_10px_30px_-22px_rgb(11_23_54/0.4)]" transition={{ duration: 0.4, ease: EASE }} />}
                {g === i && <motion.span layoutId={`${s.key}-bar`} className="absolute inset-y-3 start-0 hidden w-[3px] rounded-full bg-brand lg:block" />}
                <span dir="ltr" className="relative whitespace-nowrap lg:whitespace-normal">
                  {x.name}
                </span>
              </button>
            ))}
          </div>

          {/* group */}
          <AnimatePresence mode="wait">
            <motion.div
              key={g}
              id={`${s.key}-panel`}
              role="tabpanel"
              initial={{ opacity: 0, y: 12, filter: 'blur(6px)' }}
              animate={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
              exit={{ opacity: 0, y: -8, filter: 'blur(6px)' }}
              transition={{ duration: 0.4, ease: EASE }}
              className="grid items-start gap-8 xl:grid-cols-[minmax(0,0.85fr)_minmax(0,1.15fr)]"
            >
              <div>
                <h3 dir="ltr" className="text-[26px] font-medium tracking-[-0.02em] text-ink rtl:text-end">
                  {group.name}
                </h3>
                <ul className="mt-6 grid gap-3">
                  {group.items.map((it, n) => (
                    <motion.li
                      key={it}
                      initial={{ opacity: 0, x: -6 }}
                      animate={{ opacity: 1, x: 0 }}
                      transition={{ delay: 0.1 + n * 0.06, duration: 0.35 }}
                      className="flex items-start gap-3 text-[16px] text-ink"
                    >
                      <span className="mt-1 grid size-5 shrink-0 place-items-center rounded-full bg-accent/10 text-accent">
                        <Check className="size-3" strokeWidth={2.5} />
                      </span>
                      {it}
                    </motion.li>
                  ))}
                </ul>
              </div>
              <ProductVisual k={group.visual as VisualKey} label={site.illustrative} />
            </motion.div>
          </AnimatePresence>
        </div>

        {s.key === 'ai' && <AiInAction />}
      </div>
    </Section>
  );
}

/* AI in Action: a plain request becomes a reviewed workflow. */
function AiInAction() {
  const site = useT();
  const t = site.featuresPage.aiAction;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.45 });
  const reduce = useReducedMotion();
  const [run, setRun] = useState(0);
  const [typed, setTyped] = useState(0);
  const [step, setStep] = useState(-1);
  const started = useRef(false);

  useEffect(() => {
    if (!inView || started.current) return;
    started.current = true;
    setRun(1);
  }, [inView]);

  useEffect(() => {
    if (!run) return;
    if (reduce) {
      setTyped(t.prompt.length);
      setStep(t.steps.length - 1);
      return;
    }
    setTyped(0);
    setStep(-1);
    let n = 0;
    const type = setInterval(() => {
      n += 2;
      setTyped(Math.min(n, t.prompt.length));
      if (n >= t.prompt.length) {
        clearInterval(type);
        let k = 0;
        const next = () => {
          setStep(k);
          k += 1;
          if (k < t.steps.length) timer = setTimeout(next, 900);
        };
        let timer = setTimeout(next, 500);
        cleanup = () => clearTimeout(timer);
      }
    }, 28);
    let cleanup = () => {};
    return () => {
      clearInterval(type);
      cleanup();
    };
  }, [run, reduce, t.prompt.length, t.steps.length]);

  const done = step >= t.steps.length - 1;

  return (
    <div ref={ref} className="bx-dark relative mt-20 overflow-hidden rounded-3xl p-6 sm:p-10">
      <div aria-hidden className="bx-dark-grid pointer-events-none absolute inset-0" />
      <div className="relative flex flex-wrap items-end justify-between gap-4">
        <div>
          <p dir="ltr" className="inline-flex items-center gap-2 text-[13px] font-medium tracking-[0.14em] text-[#7393ff] uppercase">
            <Sparkles className="size-4" /> {t.title}
          </p>
          <p dir="ltr" className="mt-3 text-[24px] font-medium tracking-[-0.02em] text-white sm:text-[30px] rtl:text-end">
            {t.tagline}
          </p>
        </div>
        <button
          type="button"
          onClick={() => setRun(r => r + 1)}
          className="inline-flex h-10 items-center gap-2 rounded-full border border-white/15 px-4 text-[13.5px] text-white/80 transition-colors hover:border-white/40 hover:text-white"
        >
          <RotateCcw className="size-3.5" /> {t.replay}
        </button>
      </div>

      <div className="relative mt-8 grid gap-6 lg:grid-cols-2">
        {/* prompt */}
        <div className="bx-glass rounded-2xl p-5">
          <p className="text-[12px] text-white/50">Bondx AI</p>
          <p className="mt-3 min-h-[5.5rem] text-[17px] leading-[1.7] text-white">
            {t.prompt.slice(0, typed)}
            {typed < t.prompt.length && <span className="ms-0.5 inline-block h-5 w-[2px] animate-pulse bg-[#7393ff] align-middle" />}
          </p>
          <div className="mt-4 flex items-center gap-2 text-[12px] text-white/45">
            <span className="size-1.5 rounded-full bg-mint" /> {site.illustrative}
          </div>
        </div>

        {/* steps */}
        <ol className="grid gap-2">
          {t.steps.map((x, i) => {
            const state = i < step || (i === step && done) ? 'done' : i === step ? 'run' : 'wait';
            const last = i === t.steps.length - 1;
            return (
              <li
                key={x}
                className={cn(
                  'flex items-center gap-3 rounded-xl border px-4 py-3 text-[14.5px] transition-all duration-500',
                  state === 'wait' && 'border-white/8 text-white/35',
                  state === 'run' && 'border-[#7393ff]/50 bg-[#7393ff]/10 text-white',
                  state === 'done' && (last ? 'border-mint/50 bg-mint/15 text-white' : 'border-white/12 text-white/80'),
                )}
              >
                <span className="grid size-5 place-items-center">
                  {state === 'done' ? (
                    <Check className={cn('size-4', last ? 'text-mint' : 'text-[#7393ff]')} />
                  ) : state === 'run' ? (
                    <Loader2 className="size-4 animate-spin text-[#7393ff]" />
                  ) : (
                    <span className="size-1.5 rounded-full bg-white/25" />
                  )}
                </span>
                <span dir="ltr">{x}</span>
              </li>
            );
          })}
        </ol>
      </div>
      <AnimatePresence>
        {done && (
          <motion.p initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} className="relative mt-6 text-[15px] text-white/70">
            {t.review}
          </motion.p>
        )}
      </AnimatePresence>
    </div>
  );
}
