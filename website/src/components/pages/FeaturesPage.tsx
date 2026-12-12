'use client';

import { useEffect, useRef, useState } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowDown, BarChart3, Check, ChevronDown, ClipboardList, Sparkles } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { Reveal } from '@/components/Reveal';
import { FinalCta } from '@/components/sections/FinalCta';
import PlatformDevice from '@/components/ui/platform-device';
import { useT } from '@/lib/i18n';
import { AiInAction } from './features-ai-action';
import { FeatureVisual, isLiveVisual, type VisualKey } from './features-visuals';

const EASE = [0.22, 1, 0.36, 1] as const;
const ICONS = { mgmt: ClipboardList, mkt: BarChart3, ai: Sparkles } as const;

/** One Bo line per section, at most. */
const BO: Record<string, { en: string; ar: string }> = {
  mgmt: { en: 'Pick a group to see how it looks inside Bondx. Every screen here uses sample data.', ar: 'اختار أي مجموعة وشوف شكلها جوه بوندكس. كل الشاشات هنا ببيانات توضيحية.' },
  mkt: { en: 'Some of these screens play by themselves. Open Tracking & Attribution to follow an ad all the way to a payment.', ar: 'في شاشات هنا بتشتغل لوحدها. افتح Tracking & Attribution وتابع الإعلان لحد ما يتحول لدفعة.' },
};

type Sec = ReturnType<typeof useT>['featuresPage']['sections'][number];

export function FeaturesPage() {
  const site = useT();
  const t = site.featuresPage;
  const [current, setCurrent] = useState<string>(t.sections[0].key);
  const navRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const els = t.sections.map(s => document.getElementById(s.key)).filter(Boolean) as HTMLElement[];
    const io = new IntersectionObserver(entries => entries.forEach(e => e.isIntersecting && setCurrent(e.target.id)), { rootMargin: '-35% 0px -60% 0px' });
    els.forEach(el => io.observe(el));
    return () => io.disconnect();
  }, [t.sections]);

  // keep the active pill visible when the sub-nav scrolls sideways on phones
  useEffect(() => {
    const nav = navRef.current;
    const el = nav?.querySelector<HTMLElement>('[aria-current="true"]');
    if (!nav || !el) return;
    nav.scrollTo({ left: el.offsetLeft - (nav.clientWidth - el.offsetWidth) / 2, behavior: 'smooth' });
  }, [current]);

  return (
    <main className="pt-[72px]">
      {/* hero */}
      <section className="relative overflow-hidden">
        <div aria-hidden className="hair-grid pointer-events-none absolute inset-0 [mask-image:radial-gradient(90%_80%_at_50%_0%,#000_25%,transparent_78%)]" />
        <div aria-hidden className="pointer-events-none absolute -top-48 start-1/2 size-[640px] -translate-x-1/2 rounded-full bg-[radial-gradient(closest-side,rgb(107_78_235/0.16),transparent)]" />
        <div className="container-x relative pb-10 pt-12 md:pb-14 md:pt-20">
          <Reveal>
            <p className="eyebrow flex items-center gap-3">
              <span className="text-blue">01</span>
              <span aria-hidden className="h-px w-8 bg-line" />
              <span dir="auto">{site.nav.features}</span>
            </p>
            <h1 className="mt-6 max-w-[21ch] text-balance font-display text-[clamp(36px,5.4vw,68px)] font-semibold leading-[1.04] tracking-[-0.02em]">{t.title}</h1>
            <p className="mt-6 max-w-[62ch] text-[17px] leading-relaxed text-muted md:text-[18px]">{t.body}</p>
          </Reveal>
          <ul className="mt-10 grid gap-3 sm:grid-cols-3 md:mt-14">
            {t.sections.map((s, i) => {
              const Icon = ICONS[s.key as keyof typeof ICONS];
              return (
                <li key={s.key}>
                  <Reveal delay={0.15 + i * 0.08} className="h-full">
                    <a
                      href={`#${s.key}`}
                      className="group flex h-full items-center gap-4 rounded-card border border-line bg-white p-4 shadow-[0_1px_2px_rgb(10_16_48/0.04)] transition-[transform,box-shadow,border-color] duration-300 hover:-translate-y-0.5 hover:border-[#c9c2fb] hover:shadow-[0_18px_36px_-22px_rgb(91_69_232/0.55)] sm:flex-col sm:items-start sm:gap-8 sm:p-5"
                    >
                      <span className="flex shrink-0 items-center justify-between sm:w-full">
                        <span className="grid size-11 place-items-center rounded-control bg-tint text-navy transition-colors group-hover:bg-navy group-hover:text-white">
                          <Icon className="size-5" strokeWidth={1.6} aria-hidden />
                        </span>
                        <span className="hidden font-mono text-[12px] text-muted sm:block">{s.num}</span>
                      </span>
                      <span className="flex flex-1 items-center justify-between gap-3 sm:w-full">
                        <span dir="auto" className="font-display text-[18px] font-semibold tracking-[-0.01em] text-ink">{s.label}</span>
                        <ArrowDown className="size-[18px] shrink-0 text-blue transition-transform duration-300 group-hover:translate-y-1" aria-hidden />
                      </span>
                    </a>
                  </Reveal>
                </li>
              );
            })}
          </ul>
        </div>
      </section>

      <div>
      {/* sticky section switcher; this wrapper ends before the final CTA so the bar un-sticks there */}
      <nav aria-label={site.nav.features} className="sticky top-[72px] z-40 border-y border-line bg-page/85 backdrop-blur-xl">
        <div ref={navRef} className="container-x relative flex gap-1 overflow-x-auto py-2 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
          {t.sections.map(s => {
            const on = current === s.key;
            return (
              <a
                key={s.key}
                href={`#${s.key}`}
                aria-current={on ? 'true' : undefined}
                className={`relative inline-flex h-11 shrink-0 items-center gap-2 rounded-full px-4 text-[14.5px] font-medium transition-colors ${on ? 'text-white' : 'text-muted hover:text-ink'}`}
              >
                {on && <motion.span layoutId="fp-pill" className="absolute inset-0 rounded-full bg-navy" transition={{ duration: 0.4, ease: EASE }} />}
                <span className="relative font-mono text-[11px] opacity-60">{s.num}</span>
                <span dir="auto" className="relative whitespace-nowrap">{s.label}</span>
              </a>
            );
          })}
        </div>
      </nav>

      {t.sections.map((s, i) => (
        <FeatureSection key={s.key} s={s} white={i % 2 === 1} />
      ))}
      </div>

      <FinalCta minimal />
    </main>
  );
}

function FeatureSection({ s, white }: { s: Sec; white: boolean }) {
  const site = useT();
  const reduce = useReducedMotion();
  const [g, setG] = useState(0);
  const touched = useRef(false);
  const btns = useRef<(HTMLButtonElement | null)[]>([]);
  const n = s.groups.length;
  const withDevice = s.key === 'mgmt';

  // phones: the open panel sits under its own header, so bring that header back into view after switching
  useEffect(() => {
    if (!touched.current) return;
    const el = btns.current[g];
    if (!el || window.matchMedia('(min-width: 1024px)').matches) return;
    const top = el.getBoundingClientRect().top;
    if (top < 132 || top > window.innerHeight * 0.6) window.scrollTo({ top: window.scrollY + top - 140, behavior: reduce ? 'auto' : 'smooth' });
  }, [g, reduce]);

  return (
    <section id={s.key} aria-labelledby={`${s.key}-title`} className={`scroll-mt-[128px] overflow-x-clip py-14 md:py-20 lg:py-24 ${white ? 'border-y border-line bg-white' : ''}`}>
      <div className="container-x">
        <div className={withDevice ? 'grid items-center gap-10 lg:grid-cols-12 lg:gap-8' : ''}>
          <Reveal className={withDevice ? 'lg:col-span-6' : ''}>
            <p className="eyebrow flex items-center gap-3">
              <span className="text-blue">{s.num}</span>
              <span aria-hidden className="h-px w-8 bg-line" />
              <span dir="auto">{s.label}</span>
            </p>
            <h2 id={`${s.key}-title`} className="mt-5 max-w-[24ch] text-balance font-display text-[clamp(30px,4vw,50px)] font-semibold leading-[1.07] tracking-[-0.018em]">{s.title}</h2>
            <p className="mt-6 max-w-[60ch] text-[17px] leading-relaxed text-muted">{s.body}</p>
            {BO[s.key] && <BoGuide text={BO[s.key]} size={56} className="mt-8" />}
          </Reveal>
          {withDevice && (
            <Reveal delay={0.1} className="lg:col-span-6">
              <div dir="ltr" className="mx-auto max-w-[520px] lg:-me-10 lg:max-w-none">
                <PlatformDevice />
              </div>
            </Reveal>
          )}
        </div>

        {/* groups: a side menu on desktop, an accordion on phones (same markup) */}
        <div
          role="group"
          aria-label={site.featuresPage.groupsLabel}
          className="mt-10 overflow-hidden rounded-card border border-line bg-white lg:mt-14 lg:grid lg:min-h-[540px] lg:grid-cols-[18rem_minmax(0,1fr)] lg:gap-x-10 lg:overflow-visible lg:rounded-none lg:border-0 lg:bg-transparent"
          style={{ gridTemplateRows: `repeat(${n}, auto) 1fr` }}
        >
          {s.groups.map((x, i) => {
            const on = g === i;
            const live = isLiveVisual(x.visual);
            return (
              <div key={x.name} className="border-b border-line last:border-b-0 lg:contents">
                <h3 className="lg:col-start-1" style={{ gridRow: i + 1 }}>
                  <button
                    ref={el => { btns.current[i] = el; }}
                    type="button"
                    aria-expanded={on}
                    aria-controls={`${s.key}-panel-${i}`}
                    onClick={() => { touched.current = true; setG(i); }}
                    className={`group relative flex min-h-[56px] w-full items-center gap-3 px-4 py-3 text-start font-sans text-[15.5px] font-medium tracking-normal transition-colors lg:mb-1 lg:min-h-[52px] lg:rounded-xl lg:border lg:text-[15px] ${
                      on ? 'text-ink lg:border-line lg:bg-white lg:shadow-[0_10px_30px_-22px_rgb(10_16_48/0.5)]' : 'text-muted hover:text-ink lg:border-transparent'
                    } ${white && on ? 'lg:!bg-page' : ''}`}
                  >
                    <span aria-hidden className={`absolute inset-y-3 start-0 hidden w-[3px] rounded-full bg-[linear-gradient(180deg,#5b45e8,#2377f8)] transition-opacity lg:block ${on ? 'opacity-100' : 'opacity-0'}`} />
                    <span className={`font-mono text-[11px] ${on ? 'text-blue' : 'text-muted/70'}`}>{String(i + 1).padStart(2, '0')}</span>
                    <span className="flex-1"><bdi>{x.name}</bdi></span>
                    <ChevronDown aria-hidden className={`size-[18px] shrink-0 transition-transform duration-300 lg:hidden ${on ? 'rotate-180 text-blue' : ''}`} />
                  </button>
                </h3>
                {on && (
                  <motion.div
                    id={`${s.key}-panel-${i}`}
                    role="region"
                    aria-label={x.name}
                    initial={reduce ? false : { opacity: 0, y: 12 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.45, ease: EASE }}
                    className={`min-w-0 px-4 pb-5 lg:col-start-2 lg:px-0 lg:pb-0 ${live ? '' : 'lg:grid lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)] lg:items-start lg:gap-10'}`}
                    style={{ gridRow: `1 / span ${n + 1}` }}
                  >
                    <div>
                      <p aria-hidden className="hidden font-display text-[28px] font-semibold leading-tight tracking-[-0.015em] text-ink lg:block"><bdi>{x.name}</bdi></p>
                      <ul className={`grid gap-x-6 gap-y-3 lg:mt-6 ${live ? 'sm:grid-cols-2 xl:grid-cols-4' : ''}`}>
                        {x.items.map((it, k) => (
                          <motion.li
                            key={it}
                            initial={reduce ? false : { opacity: 0, y: 6 }}
                            animate={{ opacity: 1, y: 0 }}
                            transition={{ delay: 0.08 + k * 0.05, duration: 0.4, ease: EASE }}
                            className="flex items-start gap-3 text-[15.5px] leading-snug text-ink"
                          >
                            <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-tint text-blue">
                              <Check className="size-3" strokeWidth={3} aria-hidden />
                            </span>
                            <span><bdi>{it}</bdi></span>
                          </motion.li>
                        ))}
                      </ul>
                    </div>
                    <div className={live ? 'mt-6 lg:mt-8' : 'mt-6 lg:mt-0'}>
                      <FeatureVisual k={x.visual as VisualKey} label={site.illustrative} ai={s.key === 'ai'} />
                    </div>
                  </motion.div>
                )}
              </div>
            );
          })}
        </div>

        {s.key === 'ai' && <AiInAction />}
      </div>
    </section>
  );
}
