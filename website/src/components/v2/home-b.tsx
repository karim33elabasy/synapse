'use client';

import { useEffect, useRef, useState } from 'react';
import { AnimatePresence, motion, useInView, useReducedMotion, useScroll, useSpring, useTransform } from 'motion/react';
import {
  BarChart3,
  Bot,
  ClipboardCheck,
  FileLock2,
  KeyRound,
  LayoutTemplate,
  Lock,
  MessagesSquare,
  Minus,
  Plus,
  ShieldCheck,
  SlidersHorizontal,
  UserCheck,
  Workflow,
} from 'lucide-react';
import { cn } from '@/lib/utils';
import { href } from '@/lib/site';
import { Arrow, CtaButton, EASE, GhostLink, Head, Mark, Reveal, Section, frame, spot, useT } from './kit';
import { ProductVisual, type VisualKey } from './visuals';

/* ================================================================
   05 — Beyond Traditional Software
   ================================================================ */
export function Beyond() {
  const t = useT().beyond;
  const [row, setRow] = useState(0);
  const [touched, setTouched] = useState(false);
  const reduce = useReducedMotion();
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { amount: 0.4 });

  useEffect(() => {
    if (touched || reduce || !inView) return;
    const id = setInterval(() => setRow(r => (r + 1) % t.pairs.length), 2600);
    return () => clearInterval(id);
  }, [touched, reduce, inView, t.pairs.length]);

  const pick = (i: number) => {
    setTouched(true);
    setRow(i);
  };

  return (
    <Section id="beyond" tone="white" label="beyond-title">
      <div className={frame}>
        <Head id="beyond-title" eyebrow={t.eyebrow} title={t.title} body={t.body} />

        <div ref={ref} className="mt-14 lg:mt-20">
          {/* headers */}
          <div className="grid grid-cols-[1fr_2.5rem_1fr] sm:grid-cols-[1fr_4rem_1fr]">
            <Reveal className="rounded-t-3xl border border-b-0 border-line bg-page px-4 pt-6 pb-4 sm:px-7">
              <p dir="ltr" className="text-[12px] text-grey rtl:text-end">{t.left.kicker}</p>
              <p dir="ltr" className="mt-1 text-[17px] font-medium text-ink sm:text-[20px] rtl:text-end">{t.left.title}</p>
              <p dir="ltr" className="mt-1 text-[12.5px] text-grey rtl:text-end">{t.left.focus}</p>
            </Reveal>
            <div />
            <Reveal delay={0.08} className="relative overflow-hidden rounded-t-3xl border border-b-0 border-accent/25 bg-[#f3f6ff] px-4 pt-6 pb-4 sm:px-7">
              <Mark className="absolute end-5 top-6 hidden h-5 w-auto text-navy sm:block" />
              <p dir="ltr" className="text-[12px] text-accent rtl:text-end">{t.right.kicker}</p>
              <p dir="ltr" className="mt-1 text-[17px] font-medium text-ink sm:text-[20px] rtl:text-end">{t.right.title}</p>
              <p dir="ltr" className="mt-1 text-[12.5px] text-accent rtl:text-end">{t.right.focus}</p>
            </Reveal>

            {t.pairs.map(([a, b], i) => {
              const on = row === i;
              return (
                <div key={a} className="contents">
                  <button
                    type="button"
                    onClick={() => pick(i)}
                    onPointerEnter={() => pick(i)}
                    className={cn(
                      'border-x border-t border-x-line border-t-ink/6 bg-page px-4 py-4 text-start text-[14px] leading-snug transition-colors duration-300 sm:px-7 sm:text-[15.5px]',
                      on ? 'text-ink' : 'text-grey',
                    )}
                  >
                    {a}
                  </button>
                  <div className="relative grid place-items-center" aria-hidden>
                    <span className="h-px w-full bg-line" />
                    <motion.span
                      className="absolute start-0 h-[2px] rounded-full bg-accent"
                      initial={false}
                      animate={{ width: on ? '100%' : '0%', opacity: on ? 1 : 0 }}
                      transition={{ duration: 0.6, ease: EASE }}
                    />
                    <motion.span
                      className="absolute grid size-6 place-items-center rounded-full bg-white text-accent shadow"
                      initial={false}
                      animate={{ scale: on ? 1 : 0.6, opacity: on ? 1 : 0 }}
                      transition={{ duration: 0.4, delay: on ? 0.25 : 0 }}
                    >
                      <Arrow className="size-3.5" />
                    </motion.span>
                  </div>
                  <button
                    type="button"
                    onClick={() => pick(i)}
                    onPointerEnter={() => pick(i)}
                    className={cn(
                      'border-x border-t border-x-accent/25 border-t-accent/10 px-4 py-4 text-start text-[14px] leading-snug transition-all duration-500 sm:px-7 sm:text-[15.5px]',
                      on ? 'bg-[#e8eeff] font-medium text-ink' : 'bg-[#f3f6ff] text-ink/70',
                    )}
                  >
                    {b}
                  </button>
                </div>
              );
            })}

            <div dir="ltr" className="rounded-b-3xl border border-t-0 border-line bg-page px-4 pt-3 pb-6 text-[14px] font-medium text-grey sm:px-7 rtl:text-end">
              {t.left.foot}
            </div>
            <div />
            <div dir="ltr" className="rounded-b-3xl border border-t-0 border-accent/25 bg-[#f3f6ff] px-4 pt-3 pb-6 text-[15px] font-semibold text-accent sm:px-7 rtl:text-end">
              {t.right.foot}
            </div>
          </div>
        </div>

        <Reveal className="mt-12">
          <p className="max-w-[62ch] text-[18px] leading-[1.65] text-ink">{t.closing}</p>
        </Reveal>
      </div>
    </Section>
  );
}

/* ================================================================
   06 — Features & Capabilities: interactive product showcase
   ================================================================ */
const TAB_VISUALS: Record<string, VisualKey[]> = {
  mgmt: ['calendar', 'profile', 'chart', 'invoice', 'team', 'reports'],
  mkt: ['inbox', 'funnel', 'workflow', 'whatsapp', 'recall', 'attribution'],
  ai: ['assistant', 'analysis', 'scoring', 'segments', 'workflow', 'content'],
};
const TAB_ICONS = { mgmt: ClipboardCheck, mkt: BarChart3, ai: Bot } as const;

export function Showcase() {
  const site = useT();
  const t = site.showcase;
  const [tab, setTab] = useState(0);
  const [item, setItem] = useState(0);
  const cur = t.tabs[tab];
  const vis = TAB_VISUALS[cur.key][item];

  return (
    <Section id="features" label="showcase-title">
      <div className={frame}>
        <div className="flex flex-col justify-between gap-8 lg:flex-row lg:items-end">
          <Head id="showcase-title" eyebrow={t.eyebrow} title={t.title} body={t.body} />
          <Reveal delay={0.1} className="shrink-0">
            <GhostLink href={href(site.locale, 'features')}>{t.explore}</GhostLink>
          </Reveal>
        </div>

        <Reveal delay={0.1} className="mt-12">
          <div role="tablist" aria-label={t.eyebrow} className="bx-noscroll -mx-5 flex gap-2 overflow-x-auto px-5 sm:mx-0 sm:px-0">
            {t.tabs.map((x, i) => {
              const Icon = TAB_ICONS[x.key as keyof typeof TAB_ICONS];
              const on = tab === i;
              return (
                <button
                  key={x.key}
                  role="tab"
                  aria-selected={on}
                  aria-controls="showcase-panel"
                  onClick={() => {
                    setTab(i);
                    setItem(0);
                  }}
                  className={cn(
                    'relative inline-flex h-12 shrink-0 items-center gap-2.5 rounded-full px-5 text-[15px] transition-colors duration-200',
                    on ? 'text-white' : 'border border-line bg-white text-ink hover:border-ink/30',
                  )}
                >
                  {on && <motion.span layoutId="showcase-pill" className="absolute inset-0 -z-0 rounded-full bg-ink" transition={{ duration: 0.45, ease: EASE }} />}
                  <Icon className="relative size-4" aria-hidden />
                  <span dir="ltr" className="relative">
                    {x.label}
                  </span>
                </button>
              );
            })}
          </div>
        </Reveal>

        <div id="showcase-panel" role="tabpanel" className="mt-8 grid gap-6 lg:grid-cols-[minmax(0,0.85fr)_minmax(0,1.15fr)] lg:gap-10">
          <ul className="grid content-start gap-1.5">
            {cur.items.map((x, i) => (
              <li key={`${tab}-${x}`}>
                <motion.button
                  type="button"
                  initial={{ opacity: 0, x: -8 }}
                  animate={{ opacity: 1, x: 0 }}
                  transition={{ delay: i * 0.05, duration: 0.4, ease: EASE }}
                  onClick={() => setItem(i)}
                  onPointerEnter={() => setItem(i)}
                  onFocus={() => setItem(i)}
                  className={cn(
                    'flex w-full items-center gap-4 rounded-2xl px-4 py-3.5 text-start text-[16px] transition-colors duration-200',
                    item === i ? 'bg-white text-ink shadow-[0_12px_30px_-22px_rgb(11_23_54/0.4)]' : 'text-grey hover:text-ink',
                  )}
                >
                  <span className={cn('font-mono text-[12px]', item === i ? 'text-accent' : 'text-grey/60')}>{String(i + 1).padStart(2, '0')}</span>
                  {x}
                  <Arrow className={cn('ms-auto transition-opacity', item === i ? 'opacity-100 text-accent' : 'opacity-0')} />
                </motion.button>
              </li>
            ))}
          </ul>

          <div className="relative">
            <div aria-hidden className="absolute -inset-6 -z-10 rounded-[2rem] bg-[radial-gradient(closest-side,rgb(27_82_232/0.12),transparent)]" />
            <AnimatePresence mode="wait">
              <motion.div
                key={`${tab}-${item}`}
                initial={{ opacity: 0, y: 14, scale: 0.985 }}
                animate={{ opacity: 1, y: 0, scale: 1 }}
                exit={{ opacity: 0, y: -8, scale: 0.985 }}
                transition={{ duration: 0.4, ease: EASE }}
              >
                <ProductVisual k={vis} label={site.illustrative} />
              </motion.div>
            </AnimatePresence>
          </div>
        </div>
      </div>
    </Section>
  );
}

/* ================================================================
   07 — Bondx Signature
   ================================================================ */
const SIG_ICONS = [ClipboardCheck, Workflow, MessagesSquare, LayoutTemplate, Bot, BarChart3];

export function Signature() {
  const t = useT().signature;
  const ref = useRef<HTMLDivElement>(null);
  const inView = useInView(ref, { once: true, amount: 0.4 });
  const reduce = useReducedMotion();
  const lit = (d: number) => (reduce ? {} : { initial: { opacity: 0.2 }, animate: inView ? { opacity: 1 } : {}, transition: { delay: d, duration: 0.6 } });

  return (
    <Section id="signature" tone="white" label="sig-title">
      <div className={frame}>
        <Head id="sig-title" eyebrow={t.eyebrow} title={t.title} body={t.body} />

        <ul className="mt-14 grid gap-px overflow-hidden rounded-3xl border border-line bg-line sm:grid-cols-2 lg:grid-cols-3">
          {t.bullets.map((b, i) => {
            const Icon = SIG_ICONS[i];
            return (
              <Reveal as="li" key={b.title} delay={i * 0.05} className="bg-white">
                <div onPointerMove={spot} className="bx-spot h-full p-7">
                  <Icon className="size-6 text-accent" strokeWidth={1.5} aria-hidden />
                  <h3 dir="ltr" className="mt-5 text-[17px] font-medium text-ink rtl:text-end">
                    {b.title}
                  </h3>
                  <p className="mt-2 text-[15px] leading-[1.65] text-grey">{b.body}</p>
                </div>
              </Reveal>
            );
          })}
        </ul>

        {/* Built Around Your Clinic */}
        <div ref={ref} className="bx-dark relative mt-10 overflow-hidden rounded-3xl p-6 sm:p-10">
          <div aria-hidden className="bx-dark-grid pointer-events-none absolute inset-0" />
          <p dir="ltr" className="relative text-[13px] font-medium tracking-[0.14em] text-white/60 uppercase rtl:text-end">
            {t.flowTitle}
          </p>
          <div dir="ltr" className="relative mt-8 grid items-center gap-6 lg:grid-cols-[1fr_auto_1.1fr_auto_1fr_auto_1fr]">
            <div className="grid grid-cols-2 gap-2 lg:grid-cols-1">
              {t.inputs.map((x, i) => (
                <motion.span key={x} {...lit(0.1 + i * 0.12)} className="bx-glass rounded-xl px-3 py-2.5 text-center text-[13.5px] text-white/85">
                  {x}
                </motion.span>
              ))}
            </div>
            <FlowArrow d={0.7} inView={inView} />
            <motion.div {...lit(0.9)} className="relative rounded-2xl border border-accent/50 bg-accent/15 p-5 text-center shadow-[0_0_60px_-10px_rgb(27_82_232/0.7)]">
              <Mark className="mx-auto h-7 w-auto text-white" />
              <p className="mt-3 text-[16px] font-medium text-white">{t.core}</p>
              <p className="mt-1 text-[12px] text-white/60">{t.coreSub}</p>
            </motion.div>
            <FlowArrow d={1.2} inView={inView} />
            <div className="grid grid-cols-2 gap-2">
              {t.outputs.map((x, i) => (
                <motion.span key={x} {...lit(1.4 + i * 0.1)} className="rounded-xl border border-white/15 bg-white/5 px-3 py-2.5 text-center text-[13.5px] text-white">
                  {x}
                </motion.span>
              ))}
            </div>
            <FlowArrow d={1.9} inView={inView} />
            <motion.div {...lit(2.1)} className="rounded-2xl bg-white p-5 text-center">
              <SlidersHorizontal className="mx-auto size-5 text-brand" aria-hidden />
              <p className="mt-2 text-[15px] font-medium text-ink">{t.result}</p>
            </motion.div>
          </div>
        </div>

        <div className="mt-12 grid gap-10 lg:grid-cols-2">
          <Reveal>
            <h3 className="text-[24px] font-medium leading-[1.35] text-ink">{t.controlTitle}</h3>
            <p className="mt-3 text-[16px] leading-[1.7] text-grey">{t.controlBody}</p>
          </Reveal>
          <Reveal delay={0.08}>
            <p dir="ltr" className="text-[24px] font-medium tracking-[-0.02em] text-accent rtl:text-end">
              {t.tagline}
            </p>
            <p className="mt-3 text-[16px] leading-[1.7] text-grey">{t.closing}</p>
          </Reveal>
        </div>
      </div>
    </Section>
  );
}

function FlowArrow({ d, inView }: { d: number; inView: boolean }) {
  const reduce = useReducedMotion();
  return (
    <div aria-hidden className="flex justify-center">
      <svg viewBox="0 0 48 16" className="h-4 w-12 rotate-90 lg:rotate-0">
        <motion.path
          d="M2 8 H40 M34 2 L42 8 L34 14"
          fill="none"
          stroke="#7393ff"
          strokeWidth="1.6"
          strokeLinecap="round"
          strokeLinejoin="round"
          initial={reduce ? false : { pathLength: 0 }}
          animate={inView ? { pathLength: 1 } : {}}
          transition={{ delay: d, duration: 0.5 }}
        />
      </svg>
    </div>
  );
}

/* ================================================================
   08 — Getting Started: a timeline lit by scroll
   ================================================================ */
export function GettingStarted() {
  const site = useT();
  const t = site.start;
  const ref = useRef<HTMLOListElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start 75%', 'end 45%'] });
  const fill = useSpring(scrollYProgress, { stiffness: 120, damping: 30 });
  const height = useTransform(fill, v => `${Math.min(100, Math.max(0, v * 100))}%`);
  const [lit, setLit] = useState(0);

  useEffect(() => scrollYProgress.on('change', v => setLit(Math.round(v * (t.steps.length - 1) + 0.49))), [scrollYProgress, t.steps.length]);

  return (
    <Section id="getting-started" label="start-title">
      <div className={cn(frame, 'grid gap-12 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:gap-20')}>
        <div className="lg:sticky lg:top-32 lg:self-start">
          <Head id="start-title" eyebrow={t.eyebrow} title={t.title} />
          <Reveal delay={0.12}>
            <p className="mt-6 max-w-[48ch] text-[17px] leading-[1.7] text-grey">{t.closing}</p>
            <CtaButton href={href(site.locale, 'demo')} className="mt-8">
              {site.cta}
            </CtaButton>
          </Reveal>
        </div>

        <ol ref={ref} className="relative grid gap-4 ps-14 sm:ps-16">
          <span aria-hidden className="absolute top-6 bottom-6 start-[23px] w-px bg-line sm:start-[27px]" />
          <motion.span aria-hidden style={{ height }} className="absolute top-6 start-[23px] w-px origin-top bg-accent sm:start-[27px]" />
          {t.steps.map((s, i) => {
            const on = i <= lit;
            return (
              <li key={s} className="relative">
                <span
                  className={cn(
                    'absolute -start-14 top-1/2 grid size-12 -translate-y-1/2 place-items-center rounded-full border font-mono text-[13px] transition-all duration-500 sm:-start-16 sm:size-14',
                    on ? 'border-accent bg-accent text-white shadow-[0_10px_30px_-8px_rgb(27_82_232/0.7)]' : 'border-line bg-white text-grey',
                  )}
                >
                  {String(i + 1).padStart(2, '0')}
                </span>
                <div
                  className={cn(
                    'rounded-2xl border px-6 py-6 transition-all duration-500 sm:px-8 sm:py-7',
                    on ? 'border-ink/10 bg-white shadow-[0_18px_40px_-28px_rgb(11_23_54/0.35)]' : 'border-transparent bg-transparent',
                  )}
                >
                  <p dir="ltr" className={cn('text-[19px] font-medium tracking-[-0.01em] transition-colors duration-500 sm:text-[22px] rtl:text-end', on ? 'text-ink' : 'text-grey/70')}>
                    {s}
                  </p>
                </div>
              </li>
            );
          })}
        </ol>
      </div>
    </Section>
  );
}

/* ================================================================
   09 — Data & Security
   ================================================================ */
const SEC_ICONS = [FileLock2, UserCheck, KeyRound, ShieldCheck];

export function Security() {
  const site = useT();
  const t = site.security;
  const reduce = useReducedMotion();
  return (
    <Section id="security" tone="dark" label="sec-title">
      <div className={cn(frame, 'grid items-center gap-14 lg:grid-cols-2 lg:gap-20')}>
        <div>
          <Head id="sec-title" tone="dark" eyebrow={t.eyebrow} title={t.title} body={t.body} />
          <ul className="mt-10 grid gap-3 sm:grid-cols-2">
            {t.items.map((x, i) => {
              const Icon = SEC_ICONS[i];
              return (
                <Reveal as="li" key={x.title} delay={i * 0.06}>
                  <div onPointerMove={spot} className="bx-spot bx-glass h-full rounded-2xl p-5">
                    <Icon className="size-5 text-[#7393ff]" strokeWidth={1.6} aria-hidden />
                    <p dir="ltr" className="mt-4 text-[16px] font-medium text-white rtl:text-end">
                      {x.title}
                    </p>
                    <p className="mt-1 text-[14.5px] text-white/60">{x.body}</p>
                  </div>
                </Reveal>
              );
            })}
          </ul>
          <Reveal delay={0.2} className="mt-8 flex flex-wrap gap-x-6 gap-y-2 text-[14px]">
            <a href={href(site.locale, 'privacy')} className="text-white/70 underline decoration-white/25 underline-offset-4 transition-colors hover:text-white">
              {site.footer.privacy}
            </a>
            <a href={href(site.locale, 'deletion')} className="text-white/70 underline decoration-white/25 underline-offset-4 transition-colors hover:text-white">
              {site.footer.deletion}
            </a>
          </Reveal>
        </div>

        <Reveal className="relative mx-auto aspect-square w-full max-w-[480px]">
          <div dir="ltr" className="absolute inset-0">
            <svg viewBox="0 0 400 400" className="absolute inset-0 size-full" aria-hidden>
              <circle cx="200" cy="200" r="170" fill="none" stroke="rgb(255 255 255 / 0.08)" />
              <circle cx="200" cy="200" r="120" fill="none" stroke="rgb(115 147 255 / 0.25)" strokeDasharray="3 6" className="bx-spin-slow" />
              <circle cx="200" cy="200" r="76" fill="rgb(27 82 232 / 0.12)" />
              <path
                d="M200 128 L252 148 V200 C252 236 230 258 200 272 C170 258 148 236 148 200 V148 Z"
                fill="rgb(27 82 232 / 0.25)"
                stroke="#7393ff"
                strokeWidth="1.5"
              />
            </svg>
            <div className="absolute start-1/2 top-1/2 grid size-14 -translate-x-1/2 -translate-y-1/2 place-items-center rounded-2xl bg-white text-ink shadow-[0_0_60px_rgb(79_116_255/0.6)]">
              <Lock className="size-6" />
            </div>
            <motion.div
              className="absolute inset-0"
              animate={reduce ? {} : { rotate: 360 }}
              transition={{ duration: 60, repeat: Infinity, ease: 'linear' }}
            >
              {t.protects.map((p, i) => {
                const a = (i / t.protects.length) * Math.PI * 2 - Math.PI / 4;
                return (
                  <motion.span
                    key={p}
                    className="bx-glass absolute -translate-x-1/2 -translate-y-1/2 rounded-full px-3.5 py-2 text-[12.5px] whitespace-nowrap text-white"
                    style={{ left: `${50 + 42.5 * Math.cos(a)}%`, top: `${50 + 42.5 * Math.sin(a)}%` }}
                    animate={reduce ? {} : { rotate: -360 }}
                    transition={{ duration: 60, repeat: Infinity, ease: 'linear' }}
                  >
                    {p}
                  </motion.span>
                );
              })}
            </motion.div>
          </div>
          <p dir="ltr" className="absolute inset-x-0 -bottom-4 text-center text-[20px] font-medium tracking-[-0.01em] text-white">
            {t.tagline}
          </p>
        </Reveal>
      </div>
    </Section>
  );
}

/* ================================================================
   10 — FAQs
   ================================================================ */
export function Faq() {
  const site = useT();
  const t = site.faq;
  const [open, setOpen] = useState<number | null>(0);
  return (
    <Section id="faq" tone="white" label="faq-title">
      <div className={cn(frame, 'grid gap-12 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)] lg:gap-20')}>
        <div className="lg:sticky lg:top-32 lg:self-start">
          <Head id="faq-title" eyebrow={t.eyebrow} title={t.title} />
          <Reveal delay={0.12}>
            <p className="mt-8 text-[17px] leading-[1.7] text-grey">{t.more}</p>
            <CtaButton href={href(site.locale, 'demo')} className="mt-6">
              {site.cta}
            </CtaButton>
          </Reveal>
        </div>

        <ul className="divide-y divide-line border-y border-line">
          {t.items.map(([q, a], i) => {
            const on = open === i;
            return (
              <li key={q}>
                <h3>
                  <button
                    type="button"
                    id={`faq-q-${i}`}
                    aria-expanded={on}
                    aria-controls={`faq-a-${i}`}
                    onClick={() => setOpen(on ? null : i)}
                    className="group flex w-full items-start gap-5 py-6 text-start"
                  >
                    <span className={cn('mt-1 font-mono text-[12px] transition-colors', on ? 'text-accent' : 'text-grey/60')}>{String(i + 1).padStart(2, '0')}</span>
                    <span className="flex-1 text-[17px] leading-[1.5] font-medium text-ink sm:text-[18px]">{q}</span>
                    <span
                      className={cn(
                        'grid size-8 shrink-0 place-items-center rounded-full border transition-all duration-300',
                        on ? 'rotate-180 border-accent bg-accent text-white' : 'border-line text-ink group-hover:border-ink/40',
                      )}
                    >
                      {on ? <Minus className="size-4" /> : <Plus className="size-4" />}
                    </span>
                  </button>
                </h3>
                <AnimatePresence initial={false}>
                  {on && (
                    <motion.div
                      id={`faq-a-${i}`}
                      role="region"
                      aria-labelledby={`faq-q-${i}`}
                      initial={{ height: 0, opacity: 0 }}
                      animate={{ height: 'auto', opacity: 1 }}
                      exit={{ height: 0, opacity: 0 }}
                      transition={{ duration: 0.4, ease: EASE }}
                      className="overflow-hidden"
                    >
                      <p className="max-w-[60ch] ps-10 pe-12 pb-7 text-[16px] leading-[1.75] text-grey">{a}</p>
                    </motion.div>
                  )}
                </AnimatePresence>
              </li>
            );
          })}
        </ul>
      </div>
    </Section>
  );
}

/* ================================================================
   11 — Final CTA (also used, button-only, at the end of inner pages)
   ================================================================ */
export function FinalCta({ minimal }: { minimal?: boolean }) {
  const site = useT();
  const t = site.final;
  const reduce = useReducedMotion();
  return (
    <Section id="book" tone="dark" label={minimal ? undefined : 'final-title'} className={minimal ? 'py-20 sm:py-24 lg:py-28' : undefined}>
      <div aria-hidden className="pointer-events-none absolute left-1/2 top-1/2 -z-10 -translate-x-1/2 -translate-y-1/2">
        {[0, 1, 2].map(i => (
          <motion.span
            key={i}
            className="absolute left-1/2 top-1/2 block -translate-x-1/2 -translate-y-1/2 rounded-full border border-[#7393ff]/20"
            style={{ width: 360 + i * 220, height: 360 + i * 220 }}
            animate={reduce ? {} : { scale: [1, 1.04, 1], opacity: [0.5, 1, 0.5] }}
            transition={{ duration: 6, repeat: Infinity, delay: i * 1.2, ease: 'easeInOut' }}
          />
        ))}
      </div>
      <div className={cn(frame, 'relative flex flex-col items-center text-center')}>
        {!minimal && (
          <>
            <Reveal>
              <p dir="ltr" className="text-[12.5px] font-medium tracking-[0.22em] text-[#7393ff] uppercase">
                {t.kicker}
              </p>
            </Reveal>
            <Reveal delay={0.06}>
              <h2 id="final-title" className="bx-h1 mt-6 max-w-[18ch] font-normal text-white">
                {t.title}
              </h2>
            </Reveal>
            <Reveal delay={0.12}>
              <p className="mt-6 max-w-[56ch] text-[17px] leading-[1.7] text-white/65">{t.body}</p>
            </Reveal>
          </>
        )}
        <Reveal delay={0.18} className={minimal ? '' : 'mt-10'}>
          <CtaButton href={href(site.locale, 'demo')} className="h-16 px-9 text-[17px]">
            {site.cta}
          </CtaButton>
        </Reveal>
        {!minimal && (
          <>
            <Reveal delay={0.24} className="mt-6 flex items-center gap-3 text-[13px] text-white/60">
              {t.pills.map((p, i) => (
                <span key={p} className="inline-flex items-center gap-3">
                  {i > 0 && <span aria-hidden className="size-1 rounded-full bg-white/30" />}
                  {p}
                </span>
              ))}
            </Reveal>
            <Reveal delay={0.3} className="mt-16 flex flex-col items-center gap-2">
              <p dir="ltr" className="text-[18px] font-medium text-white">
                {t.commitment}
              </p>
              <p dir="ltr" className="text-[13px] text-white/45">
                Bondx — Clinic Growth Technology
              </p>
            </Reveal>
          </>
        )}
      </div>
    </Section>
  );
}
