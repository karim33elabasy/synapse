'use client';

import { useRef } from 'react';
import { motion, useInView, useReducedMotion } from 'motion/react';
import { BarChart3, Bot, ClipboardCheck, Database, Filter, Fingerprint, LayoutTemplate, MessagesSquare, SlidersHorizontal, Sparkles, Stethoscope, TrendingUp, Workflow } from 'lucide-react';
import { BoGuide } from '@/components/BoGuide';
import { useT } from '@/lib/i18n';
import { cn } from '@/lib/utils';
import { Mark } from '../Logo';
import { Reveal } from '../Reveal';
import { RecallSimSlot } from '../slots';
import { Section, SectionHead } from './shared';
import { Bi, EASE } from './homeB-kit';

const BULLET_ICONS = [ClipboardCheck, Workflow, MessagesSquare, LayoutTemplate, Bot, BarChart3];
const INPUT_ICONS = [Stethoscope, Database, Fingerprint, TrendingUp];
const OUTPUT_ICONS = [Workflow, MessagesSquare, Filter, Bot];

const BO = {
  en: 'One example of what the team sets up: a follow-up plan per treatment, sent in your clinic’s name. Yours is built around your own services.',
  ar: 'مثال من اللي الفريق بيجهزه: خطة متابعة لكل علاج، بتتبعت باسم عيادتك. وبتاعتك بتتبني على خدماتك إنت.',
};

/** 07. Bondx Signature: the done-with-you setup service. */
export function Signature() {
  const t = useT().signature;
  const reduce = useReducedMotion();
  const flow = useRef<HTMLDivElement>(null);
  const seen = useInView(flow, { once: true, amount: 0.35 });
  const run = useInView(flow, { amount: 0.2 });
  const on = seen || !!reduce;
  const lit = (d: number) => ({
    initial: false as const,
    animate: { opacity: on ? 1 : 0.2, y: on ? 0 : 6 },
    transition: { duration: reduce ? 0 : 0.6, delay: reduce ? 0 : d, ease: EASE },
  });

  return (
    <Section id="signature" className="relative overflow-hidden border-t border-line bg-white">
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-[520px] bg-[radial-gradient(60%_100%_at_85%_0%,rgb(107_78_235/0.09),transparent_70%)]" />

      <div className="relative grid gap-10 lg:grid-cols-12 lg:gap-16">
        <div className="lg:col-span-5">
          <SectionHead eyebrow={t.eyebrow} title={t.title} lead={t.body} />
          <Reveal delay={0.15}>
            <p className="mt-8 inline-flex items-center gap-2.5 rounded-full border border-violet/25 bg-gradient-to-r from-blue/[0.07] to-violet/[0.09] px-4 py-2 text-[14px] font-medium text-navy">
              <Sparkles aria-hidden className="size-4 text-violet" strokeWidth={1.7} />
              <Bi>{t.tagline}</Bi>
            </p>
          </Reveal>
        </div>

        <Reveal className="lg:col-span-7" delay={0.1}>
          <ul className="grid border-s border-t border-line sm:grid-cols-2">
            {t.bullets.map((b, i) => {
              const Icon = BULLET_ICONS[i];
              return (
                <li key={b.title} className="group relative flex gap-4 border-b border-e border-line bg-white p-5 transition-colors duration-300 hover:bg-[#f8f9ff] sm:block sm:p-6">
                  <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-control bg-tint text-navy transition-colors duration-300 group-hover:bg-blue group-hover:text-white">
                    <Icon className="size-5" strokeWidth={1.6} aria-hidden />
                  </span>
                  <span dir="ltr" aria-hidden className="absolute end-5 top-5 hidden font-mono text-[11px] text-muted/60 sm:block">{String(i + 1).padStart(2, '0')}</span>
                  <div className="min-w-0">
                    <h3 className="font-display text-[18px] font-semibold tracking-[-0.01em] sm:mt-5"><Bi>{b.title}</Bi></h3>
                    <p className="mt-1.5 text-[14.5px] leading-relaxed text-muted sm:mt-2">{b.body}</p>
                  </div>
                </li>
              );
            })}
          </ul>
        </Reveal>
      </div>

      {/* Built Around Your Clinic: what goes in, who builds it, what comes out */}
      <div ref={flow} className="relative mt-12 rounded-panel bg-gradient-to-br from-blue/40 via-line to-violet/40 p-px shadow-[0_40px_80px_-50px_rgb(20_39_90/0.5)] lg:mt-16">
        <div className="relative overflow-hidden rounded-[23px] bg-white px-5 py-7 sm:px-8 lg:px-10 lg:py-10">
          <div aria-hidden className="hair-grid pointer-events-none absolute inset-0 [mask-image:radial-gradient(70%_90%_at_50%_50%,black,transparent)]" />
          <p className="eyebrow relative flex items-center gap-3">
            <span aria-hidden className="h-px w-8 bg-line" />
            <Bi>{t.flowTitle}</Bi>
          </p>

          <div className="relative mt-7 grid items-center gap-3 lg:mt-9 lg:grid-cols-[1fr_52px_1.1fr_52px_1.15fr_52px_1.05fr] lg:gap-0">
            <ul className="grid grid-cols-2 gap-2 lg:grid-cols-1">
              {t.inputs.map((x, i) => {
                const Icon = INPUT_ICONS[i];
                return (
                  <motion.li key={x} {...lit(0.05 + i * 0.1)} className="flex items-center gap-2.5 rounded-control border border-line bg-page px-3 py-2.5 text-[13.5px] font-medium text-ink/80">
                    <Icon aria-hidden className="size-4 shrink-0 text-muted" strokeWidth={1.6} />
                    <Bi>{x}</Bi>
                  </motion.li>
                );
              })}
            </ul>

            <Link2 on={on} run={run && !reduce} delay={0.5} />

            <motion.div {...lit(0.7)} className="relative">
              <span aria-hidden className={cn('absolute -inset-3 rounded-[28px] bg-[radial-gradient(closest-side,rgb(107_78_235/0.28),transparent)]', run && !reduce && 'animate-[bx-pulse_3.2s_ease-in-out_infinite]')} />
              <div className="relative rounded-card bg-gradient-to-br from-blue to-violet p-px">
                <div className="rounded-[15px] bg-white px-5 py-6 text-center">
                  <Mark className="mx-auto h-8 w-auto" />
                  <p className="mt-3 font-display text-[18px] font-semibold tracking-[-0.01em] text-ink"><Bi>{t.core}</Bi></p>
                  <p className="mt-1 text-[12.5px] leading-snug text-muted"><Bi>{t.coreSub}</Bi></p>
                </div>
              </div>
            </motion.div>

            <Link2 on={on} run={run && !reduce} delay={1.0} />

            <ul className="grid grid-cols-2 gap-2">
              {t.outputs.map((x, i) => {
                const Icon = OUTPUT_ICONS[i];
                return (
                  <motion.li key={x} {...lit(1.2 + i * 0.1)} className="flex items-center gap-2.5 rounded-control border border-blue/25 bg-tint px-3 py-3 text-[13.5px] font-medium text-navy">
                    <Icon aria-hidden className="size-4 shrink-0 text-blue" strokeWidth={1.6} />
                    <Bi>{x}</Bi>
                  </motion.li>
                );
              })}
            </ul>

            <Link2 on={on} run={run && !reduce} delay={1.7} />

            <motion.div {...lit(1.9)} className="rounded-card bg-gradient-to-br from-navy to-deep p-5 text-center shadow-[0_24px_44px_-24px_rgb(10_16_48/0.9)]">
              <span className="mx-auto grid size-9 place-items-center rounded-full bg-white/10 text-white">
                <Sparkles aria-hidden className="size-[18px]" strokeWidth={1.6} />
              </span>
              <p className="mt-3 font-display text-[16.5px] font-semibold leading-snug text-white"><Bi>{t.result}</Bi></p>
            </motion.div>
          </div>
        </div>
      </div>

      {/* a customised follow-up flow, as the team would set it up */}
      <div className="mt-12 lg:mt-16">
        <BoGuide text={BO} size={52} className="mb-6" />
        <Reveal delay={0.1}>
          <RecallSimSlot />
        </Reveal>
      </div>

      <div className="mt-12 grid gap-10 border-t border-line pt-10 lg:mt-16 lg:grid-cols-2 lg:gap-16 lg:pt-12">
        <Reveal className="flex gap-5">
          <span className="inline-flex size-11 shrink-0 items-center justify-center rounded-control bg-tint text-navy">
            <SlidersHorizontal aria-hidden className="size-5" strokeWidth={1.6} />
          </span>
          <div>
            <h3 className="font-display text-[22px] font-semibold leading-snug tracking-[-0.01em] lg:text-[24px]">{t.controlTitle}</h3>
            <p className="mt-3 max-w-[48ch] text-[16px] leading-relaxed text-muted">{t.controlBody}</p>
          </div>
        </Reveal>
        <Reveal delay={0.1}>
          <p className="max-w-[52ch] font-display text-[20px] font-medium leading-snug tracking-[-0.01em] text-ink lg:text-[22px]">{t.closing}</p>
        </Reveal>
      </div>
    </Section>
  );
}

/** Connector between two stages of the flow: a hairline with a bead travelling along it. */
function Link2({ on, run, delay }: { on: boolean; run: boolean; delay: number }) {
  return (
    <div aria-hidden className="flex h-8 items-center justify-center lg:h-auto">
      <div className="relative h-px w-10 rotate-90 lg:w-full lg:rotate-0 rtl:lg:-scale-x-100">
        <motion.span
          className="absolute inset-0 origin-left bg-gradient-to-r from-blue/30 to-blue"
          initial={false}
          animate={{ scaleX: on ? 1 : 0 }}
          transition={{ duration: 0.5, delay, ease: EASE }}
        />
        {run && (
          <motion.span
            className="absolute -top-[3px] left-0 size-[7px] rounded-full bg-blue shadow-[0_0_10px_rgb(45_116_245/0.9)]"
            animate={{ left: ['0%', '100%'], opacity: [0, 1, 1, 0] }}
            transition={{ duration: 1.6, delay, repeat: Infinity, repeatDelay: 0.8, ease: 'easeInOut' }}
          />
        )}
        <span className="absolute -right-px top-1/2 size-[7px] -translate-y-1/2 rotate-45 border-r border-t border-blue" />
      </div>
    </div>
  );
}
