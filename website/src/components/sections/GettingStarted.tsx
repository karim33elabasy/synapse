'use client';

import { useRef, useState } from 'react';
import Link from 'next/link';
import { motion, useMotionValueEvent, useReducedMotion, useScroll, useSpring } from 'motion/react';
import { CalendarCheck, GraduationCap, Rocket, Search, Workflow } from 'lucide-react';
import { useT } from '@/lib/i18n';
import { path } from '@/lib/site';
import { cn } from '@/lib/utils';
import { Reveal } from '../Reveal';
import { Section, SectionHead } from './shared';
import { Bi, DemoButton } from './homeB-kit';

const ICONS = [CalendarCheck, Search, Workflow, GraduationCap, Rocket];

/** 08. Getting Started: five steps on a line that lights up as you scroll. */
export function GettingStarted() {
  const site = useT();
  const t = site.start;
  const reduce = useReducedMotion();
  const ref = useRef<HTMLOListElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start 78%', 'end 55%'] });
  const fill = useSpring(scrollYProgress, { stiffness: 120, damping: 26, restDelta: 0.001 });
  const n = t.steps.length;
  const [reached, setReached] = useState(-1);
  useMotionValueEvent(fill, 'change', (v) => {
    const k = Math.min(n - 1, Math.floor(v * (n - 1) + 0.08));
    setReached(v <= 0.005 ? -1 : k);
  });
  const done = (i: number) => !!reduce || i <= reached;

  return (
    <Section id="start">
      <SectionHead eyebrow={t.eyebrow} title={t.title} />

      <ol ref={ref} className="relative mt-12 grid gap-0 lg:mt-20 lg:grid-cols-5">
        {/* the rail: vertical on phones, horizontal on desktop */}
        <span aria-hidden className="absolute bottom-7 start-[27px] top-7 w-px bg-line lg:inset-x-[10%] lg:bottom-auto lg:top-[27px] lg:h-px lg:w-auto" />
        <motion.span
          aria-hidden
          style={reduce ? undefined : { scaleY: fill }}
          className="absolute bottom-7 start-[27px] top-7 w-[2px] origin-top -translate-x-[0.5px] bg-gradient-to-b from-blue to-violet lg:hidden"
        />
        <motion.span
          aria-hidden
          style={reduce ? undefined : { scaleX: fill }}
          className="absolute inset-x-[10%] top-[26px] hidden h-[3px] origin-left rounded-full bg-gradient-to-r from-blue to-violet lg:block rtl:origin-right rtl:bg-gradient-to-l"
        />

        {t.steps.map((s, i) => {
          const Icon = ICONS[i];
          const on = done(i);
          const body = (
            <>
              <span
                className={cn(
                  'relative z-10 grid size-14 shrink-0 place-items-center rounded-full border transition-all duration-500',
                  on ? 'border-transparent bg-gradient-to-br from-blue to-violet text-white shadow-[0_14px_30px_-12px_rgb(45_116_245/0.8)]' : 'border-line bg-white text-muted',
                )}
              >
                <Icon aria-hidden className="size-6" strokeWidth={1.6} />
                {on && i === reached && !reduce && <span aria-hidden className="absolute inset-0 animate-ping rounded-full bg-blue/30 [animation-duration:1.8s]" />}
              </span>
              <span className="min-w-0 lg:mt-6 lg:block">
                <span dir="ltr" className={cn('block font-mono text-[12px] tracking-[0.08em] transition-colors duration-500 rtl:text-end lg:rtl:text-center', on ? 'text-blue' : 'text-muted/70')}>{String(i + 1).padStart(2, '0')}</span>
                <span className={cn('mt-1 block font-display text-[19px] font-semibold leading-snug tracking-[-0.01em] transition-colors duration-500 lg:mx-auto lg:max-w-[13ch] lg:text-[20px]', on ? 'text-ink' : 'text-ink/45')}>
                  <Bi>{s}</Bi>
                </span>
              </span>
            </>
          );
          const cls = 'flex items-center gap-5 py-4 lg:flex-col lg:items-center lg:gap-0 lg:px-3 lg:py-0 lg:text-center';
          return (
            <li key={s}>
              {i === 0 ? (
                <Link href={path(site.locale, 'demo')} className={cn(cls, 'group rounded-card')}>{body}</Link>
              ) : (
                <div className={cls}>{body}</div>
              )}
            </li>
          );
        })}
      </ol>

      <Reveal className="mt-10 flex flex-col items-start gap-7 border-t border-line pt-10 lg:mt-20 lg:flex-row lg:items-center lg:justify-between lg:pt-12">
        <p className="max-w-[56ch] font-display text-[20px] font-medium leading-snug tracking-[-0.01em] text-ink lg:text-[22px]">{t.closing}</p>
        <DemoButton className="shrink-0" />
      </Reveal>
    </Section>
  );
}
