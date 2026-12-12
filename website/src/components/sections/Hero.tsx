'use client';

import Link from 'next/link';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowRight, CalendarCheck, Wallet, WifiOff } from 'lucide-react';
import { CHANNELS, RotatingChannelProvider, useRotatingChannel, type Channel } from '@/lib/channel';
import { HeroSimSlot, OrbSlot } from '../slots';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';

const EASE = [0.22, 1, 0.36, 1] as const;

/** Small UI labels for the channel switch (not part of the approved copy). */
const CH: Record<Channel, { en: string; ar: string }> = {
  whatsapp: { en: 'WhatsApp', ar: 'واتساب' },
  instagram: { en: 'Instagram', ar: 'إنستجرام' },
  ads: { en: 'Ads', ar: 'الإعلانات' },
  website: { en: 'Website', ar: 'الموقع' },
  followup: { en: 'Follow-ups', ar: 'المتابعة' },
};
const UI = {
  en: { channels: 'Channel shown in the preview', facts: 'Terms in short' },
  ar: { channels: 'القناة المعروضة في المعاينة', facts: 'الشروط باختصار' },
};
const FACT_ICON = { wallet: Wallet, calendar: CalendarCheck, wifi: WifiOff } as const;

function HeroInner() {
  const t = useT();
  const h = t.hero;
  const ui = UI[t.locale];
  const { channel, setPaused, select } = useRotatingChannel();
  const reduce = useReducedMotion();
  const last = h.headline.length - 1;

  return (
    <>
      <section
        id="top"
        className="relative isolate overflow-clip pb-14 pt-[104px] lg:pb-14 lg:pt-[112px]"
        onMouseEnter={() => setPaused(true)}
        onMouseLeave={() => setPaused(false)}
        onFocus={() => setPaused(true)}
        onBlur={() => setPaused(false)}
      >
        <div aria-hidden className="hair-grid absolute inset-0 -z-10 [mask-image:radial-gradient(ellipse_70%_60%_at_70%_45%,#000_10%,transparent_75%)] rtl:[mask-image:radial-gradient(ellipse_70%_60%_at_30%_45%,#000_10%,transparent_75%)]" />
        <div aria-hidden className="pointer-events-none absolute -start-40 top-24 -z-10 size-[520px] rounded-full bg-[radial-gradient(closest-side,rgb(107_78_235/0.10),transparent)]" />
        <div className="container-x grid items-center gap-2 lg:grid-cols-12 lg:gap-0">
          <div className="relative z-10 lg:col-span-6 lg:pe-6">
            <motion.p
              initial={reduce ? false : { opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.7, ease: EASE }}
              className="eyebrow inline-flex items-center gap-2.5 rounded-full border border-line bg-white px-3.5 py-1.5"
              dir="ltr"
            >
              <span className="relative flex size-1.5" aria-hidden>
                <span className="absolute inset-0 animate-ping rounded-full bg-blue/60 motion-reduce:hidden" />
                <span className="relative size-1.5 rounded-full bg-blue" />
              </span>
              {h.eyebrow}
            </motion.p>

            <h1 className="mt-5 font-display text-[clamp(38px,10.6vw,56px)] font-semibold leading-[1.04] tracking-[-0.02em] sm:text-[clamp(56px,7.4vw,64px)] lg:mt-7 lg:text-[clamp(52px,5.15vw,70px)] rtl:leading-[1.3] rtl:tracking-normal">
              {h.headline.map((line, i) => (
                <span key={line} className="block overflow-hidden pb-[0.12em] rtl:pb-[0.2em]">
                  <motion.span
                    initial={reduce ? false : { y: '105%', opacity: 0 }}
                    animate={{ y: 0, opacity: 1 }}
                    transition={{ duration: 0.9, ease: EASE, delay: 0.12 + i * 0.14 }}
                    className={`relative inline-block whitespace-nowrap ${i === last ? 'bg-gradient-to-r from-blue via-[#5562f0] to-violet bg-clip-text text-transparent rtl:bg-gradient-to-l' : ''}`}
                  >
                    {line}
                    {i === last && (
                      <motion.span
                        aria-hidden
                        initial={reduce ? false : { scaleX: 0 }}
                        animate={{ scaleX: 1 }}
                        transition={{ duration: 0.9, ease: EASE, delay: 0.95 }}
                        className="absolute inset-x-0 -bottom-[0.02em] h-[0.055em] origin-left rounded-full bg-gradient-to-r from-blue to-violet opacity-35 rtl:origin-right rtl:bg-gradient-to-l"
                      />
                    )}
                  </motion.span>
                </span>
              ))}
            </h1>

            <motion.p
              initial={reduce ? false : { opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.8, ease: EASE, delay: 0.55 }}
              className="mt-4 max-w-[52ch] text-[16.5px] leading-relaxed text-muted lg:mt-6 lg:text-[17.5px]"
            >
              {h.body}
            </motion.p>

            <motion.div
              initial={reduce ? false : { opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.8, ease: EASE, delay: 0.68 }}
              className="mt-6 flex flex-wrap items-center gap-2.5 lg:mt-8 lg:gap-3"
            >
              <Link
                href={path(t.locale, 'demo')}
                className="inline-flex h-12 shrink-0 items-center rounded-full bg-blue px-5 text-[15px] font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_12px_28px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0] sm:px-7"
              >
                {t.cta}
              </Link>
              <a
                href="#journey"
                className="group inline-flex h-12 shrink-0 items-center gap-2 rounded-full border border-line bg-white px-4 text-[15px] font-medium text-ink transition-colors hover:border-ink/30 sm:px-6"
              >
                {h.secondary}
                <ArrowRight className="size-4 transition-transform group-hover:translate-x-0.5 rtl:-scale-x-100 rtl:group-hover:-translate-x-0.5" strokeWidth={1.75} />
              </a>
            </motion.div>

            <div role="tablist" aria-label={ui.channels} className="mt-8 hidden items-center gap-2 lg:flex">
              {CHANNELS.map((c) => (
                <button
                  key={c.key}
                  role="tab"
                  aria-selected={c.key === channel}
                  aria-label={CH[c.key][t.locale]}
                  onClick={() => select(c.key)}
                  className="group py-3"
                >
                  <span className={`block h-[3px] rounded-full transition-all duration-500 ${c.key === channel ? 'w-10 bg-blue' : 'w-5 bg-line group-hover:bg-ink/30'}`} />
                </button>
              ))}
              <span aria-hidden className="ms-2 font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted rtl:font-sans rtl:text-[12.5px] rtl:tracking-normal">
                {CH[channel][t.locale]}
              </span>
            </div>
          </div>

          <div className="relative lg:col-span-6">
            {/* Stage: orb at the upper end, the simulation in front of its lower part. */}
            <div className="relative mx-auto flex w-full max-w-[560px] flex-col items-center lg:mx-0 lg:ms-auto lg:block lg:aspect-[572/690] lg:max-w-none">
              <div className="relative z-0 -mt-[12%] w-[118%] shrink-0 lg:absolute lg:-end-[1%] lg:top-0 lg:mt-0 lg:w-[101%]">
                <OrbSlot channel={channel} onSelect={select} />
              </div>
              <div className="relative z-10 -mt-[10%] w-full drop-shadow-[0_30px_40px_rgb(10_16_48/0.18)] lg:absolute lg:bottom-0 lg:start-0 lg:mt-0 lg:w-[76%] lg:max-w-[440px]">
                <HeroSimSlot channel={channel} />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* Facts bar */}
      <section aria-label={ui.facts} className="border-y border-line bg-white">
        <div className="container-x">
          <ul className="grid divide-y divide-line sm:grid-cols-3 sm:divide-x sm:divide-y-0 rtl:sm:divide-x-reverse">
            {h.facts.map((f, i) => {
              const Icon = FACT_ICON[f.icon];
              return (
                <motion.li
                  key={f.value}
                  initial={reduce ? false : { opacity: 0, y: 10 }}
                  whileInView={{ opacity: 1, y: 0 }}
                  viewport={{ once: true }}
                  transition={{ duration: 0.6, ease: EASE, delay: i * 0.08 }}
                  className="group flex items-center gap-3.5 py-5 sm:justify-center sm:px-4 lg:py-6"
                >
                  <span className="grid size-10 shrink-0 place-items-center rounded-full border border-line bg-tint/60 text-blue transition-colors group-hover:border-blue/30 group-hover:bg-tint">
                    <Icon className="size-[18px]" strokeWidth={1.6} aria-hidden />
                  </span>
                  <span className="min-w-0">
                    <span className="block font-display text-[16.5px] font-semibold leading-tight text-ink">{f.value}</span>
                    <span className="mt-0.5 block text-[13.5px] leading-snug text-muted">{f.label}</span>
                  </span>
                </motion.li>
              );
            })}
          </ul>
        </div>
      </section>
    </>
  );
}

export function Hero() {
  return (
    <RotatingChannelProvider>
      <HeroInner />
    </RotatingChannelProvider>
  );
}
