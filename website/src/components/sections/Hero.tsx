'use client';

import Link from 'next/link';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { ArrowRight } from 'lucide-react';
import { CHANNELS, RotatingChannelProvider, useRotatingChannel } from '@/lib/channel';
import { HeroSimSlot, OrbSlot } from '../slots';
import { DEMO_HREF } from '@/lib/site';

const EASE = [0.22, 1, 0.36, 1] as const;

function HeroInner() {
  const { channel, index, setPaused, select } = useRotatingChannel();
  const reduce = useReducedMotion();
  const word = CHANNELS[index].word;

  return (
    <section
      id="top"
      className="relative isolate overflow-clip pb-14 pt-[104px] lg:pb-12 lg:pt-[112px]"
      onMouseEnter={() => setPaused(true)}
      onMouseLeave={() => setPaused(false)}
      onFocus={() => setPaused(true)}
      onBlur={() => setPaused(false)}
    >
      <div aria-hidden className="hair-grid absolute inset-0 -z-10 [mask-image:radial-gradient(ellipse_70%_60%_at_70%_45%,#000_10%,transparent_75%)]" />
      <div className="container-x grid items-center gap-2 lg:grid-cols-12 lg:gap-0">
        <div className="relative z-10 lg:col-span-6 lg:pe-6">
          <motion.p
            initial={reduce ? false : { opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.7, ease: EASE }}
            className="eyebrow inline-flex items-center gap-2.5 rounded-full border border-line bg-white px-3.5 py-1.5"
          >
            <span className="size-1.5 rounded-full bg-blue" aria-hidden />
            Built by dentists, for dental clinics
          </motion.p>
          <h1
            aria-label="Bring patients back from WhatsApp, Instagram, your ads, your website, follow-ups"
            className="mt-5 font-display text-[clamp(42px,6.6vw,84px)] lg:mt-7 font-semibold leading-[1.02] tracking-[-0.018em]"
          >
            <span aria-hidden className="block">Bring patients</span>
            <span aria-hidden className="block">back from</span>
            <span aria-hidden className="relative block h-[1.12em] overflow-hidden">
              <AnimatePresence mode="wait" initial={false}>
                <motion.span
                  key={word}
                  initial={reduce ? false : { y: '70%', opacity: 0, filter: 'blur(6px)' }}
                  animate={{ y: 0, opacity: 1, filter: 'blur(0px)' }}
                  exit={reduce ? undefined : { y: '-60%', opacity: 0, filter: 'blur(6px)', transition: { duration: 0.2, ease: EASE } }}
                  transition={{ duration: 0.45, ease: EASE }}
                  className="absolute inset-x-0 top-0 whitespace-nowrap text-blue"
                >
                  {word}
                </motion.span>
              </AnimatePresence>
            </span>
          </h1>
          <p className="mt-4 max-w-[46ch] text-[16.5px] leading-relaxed text-muted lg:mt-7 lg:text-[18px]">
            One system that holds every patient from the first message to the last visit. Built by dentists, for dental clinics.
          </p>
          <div className="mt-6 flex flex-nowrap items-center gap-2.5 lg:mt-9 lg:gap-3">
            <Link href={DEMO_HREF} className="inline-flex h-12 shrink-0 items-center rounded-full bg-blue px-5 text-[15px] sm:px-7 font-medium text-white shadow-[0_1px_0_rgb(255_255_255/0.25)_inset,0_12px_28px_-12px_rgb(45_116_245/0.75)] transition-colors hover:bg-[#1f62e0]">
              Book a demo
            </Link>
            <a href="#platform" className="group inline-flex h-12 shrink-0 items-center gap-2 rounded-full border border-line bg-white px-4 sm:px-6 text-[15px] font-medium text-ink transition-colors hover:border-ink/30">
              See how it works
              <ArrowRight className="size-4 transition-transform group-hover:translate-x-0.5" strokeWidth={1.75} />
            </a>
          </div>
          <div role="tablist" aria-label="Channel shown" className="mt-10 hidden items-center gap-2 lg:flex">
            {CHANNELS.map((c) => (
              <button
                key={c.key}
                role="tab"
                aria-selected={c.key === channel}
                aria-label={c.word}
                onClick={() => select(c.key)}
                className="group py-3"
              >
                <span className={`block h-[3px] rounded-full transition-all duration-500 ${c.key === channel ? 'w-10 bg-blue' : 'w-5 bg-line group-hover:bg-ink/30'}`} />
              </button>
            ))}
          </div>
        </div>

        <div className="relative lg:col-span-6">
          {/* Stage: orb at the upper right, the simulation in front of its lower part, offset to the left. */}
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
  );
}

export function Hero() {
  return (
    <RotatingChannelProvider>
      <HeroInner />
    </RotatingChannelProvider>
  );
}
