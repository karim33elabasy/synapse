'use client';

import { Fragment, useId, type CSSProperties, type ReactNode } from 'react';
import { motion } from 'motion/react';
import {
  BLOCK_TOKENS,
  blockFrame,
  CtaLink,
  Reveal,
  SectionHeader,
  useBlockReducedMotion,
  type BlockLink,
} from '@/components/ui/marketing-feature-bento-utils/marketing-kit';
import { cn } from '@/lib/utils';

// Adapted from "Marketing Feature Bento" on 21st.dev (isaiahbjork): BondX tokens, logical (RTL-safe)
// positioning, and three visuals for the clinic: lifecycle flow, unified inbox, ad-to-till attribution.

export interface BentoSpan {
  label: string;
  /** Start offset, in the same unit as `total`. */
  start: number;
  duration: number;
  /** The step being sent now: accent bar and a tag. */
  current?: boolean;
}

export type BentoVisual =
  | { type: 'flow'; spans: BentoSpan[]; total: number; ticks: string[]; currentTag: string }
  | {
      type: 'inbox';
      messages: { channel: 'whatsapp' | 'messenger' | 'instagram'; channelLabel: string; text: string; meta: string }[];
      file: { label: string; title: string; status: string };
    }
  | {
      type: 'attribution';
      steps: { label: string; value: string; share: number }[];
      currency: string;
      caption: string;
    }
  | { type: 'custom'; node: ReactNode };

export interface BentoFeature {
  id: string;
  title: string;
  description: string;
  visual: BentoVisual;
  /** Width on the six-column grid: sm is a third, md a half, lg two thirds, full the whole row. */
  size?: 'sm' | 'md' | 'lg' | 'full' | 'tall';
}

export interface MarketingFeatureBentoProps {
  id?: string;
  eyebrow?: string;
  title: ReactNode;
  description?: ReactNode;
  cta?: BlockLink;
  features: BentoFeature[];
  animate?: boolean;
  className?: string;
}

const SIZE_CLASS: Record<NonNullable<BentoFeature['size']>, string> = {
  sm: '@2xl:col-span-1 @5xl:col-span-2',
  md: '@2xl:col-span-1 @5xl:col-span-3',
  lg: '@2xl:col-span-2 @5xl:col-span-4',
  full: '@2xl:col-span-2 @5xl:col-span-6',
  tall: '@2xl:col-span-1 @5xl:col-span-2 @5xl:row-span-2',
};

export function MarketingFeatureBento({ id, eyebrow, title, description, cta, features, animate = true, className }: MarketingFeatureBentoProps) {
  const titleId = useId();

  return (
    <section
      id={id}
      aria-labelledby={titleId}
      style={BLOCK_TOKENS as CSSProperties}
      className={cn('@container w-full scroll-mt-20 bg-[var(--bjork-bg)] py-20 text-[color:var(--bjork-text)] @3xl:py-32', className)}
    >
      <div className={blockFrame}>
        <div className="grid gap-6 @4xl:grid-cols-[minmax(0,1.25fr)_minmax(0,1fr)] @4xl:items-end @4xl:gap-16">
          <SectionHeader id={titleId} eyebrow={eyebrow} title={title} />
          <Reveal delay={0.08} className="flex flex-col items-start gap-6">
            {description ? (
              <p className="max-w-[46ch] text-pretty text-[16px] leading-7 text-[color:var(--bjork-text-medium)] @xl:text-[17px]">
                {description}
              </p>
            ) : null}
            {cta ? <CtaLink link={cta} /> : null}
          </Reveal>
        </div>

        <ul className="mt-12 grid grid-cols-1 gap-3 @2xl:grid-cols-2 @3xl:mt-16 @5xl:grid-cols-6">
          {features.map((feature, index) => (
            <FeatureCard key={feature.id} feature={feature} index={index} animate={animate} />
          ))}
        </ul>
      </div>
    </section>
  );
}

function FeatureCard({ feature, index, animate }: { feature: BentoFeature; index: number; animate: boolean }) {
  const titleId = useId();
  const size = SIZE_CLASS[feature.size ?? 'sm'];

  return (
    <Reveal as="li" delay={Math.min(index, 4) * 0.08} className={size}>
      <article
        aria-labelledby={titleId}
        className="group/card relative flex h-full flex-col overflow-hidden rounded-[22px] border border-[color:var(--bjork-border)] bg-[var(--bjork-surface)] shadow-[var(--bjork-shadow-panel)] transition-[border-color,box-shadow] duration-300 hover:border-[color:var(--bjork-border-strong)]"
      >
        <div aria-hidden className="relative flex min-h-[220px] flex-1 items-center justify-center overflow-hidden px-5 pt-6 @xl:min-h-[250px]">
          <Visual visual={feature.visual} animate={animate} />
        </div>
        <div className="px-6 pb-6 pt-5 @xl:px-7 @xl:pb-7">
          <h3 id={titleId} className="text-[17px] font-semibold tracking-[-0.02em] text-[color:var(--bjork-text)] rtl:tracking-normal">
            {feature.title}
          </h3>
          <p className="mt-1.5 max-w-[52ch] text-[15px] leading-6 text-[color:var(--bjork-text-muted)]">{feature.description}</p>
        </div>
      </article>
    </Reveal>
  );
}

function Visual({ visual, animate }: { visual: BentoVisual; animate: boolean }) {
  switch (visual.type) {
    case 'flow':
      return <Flow {...visual} animate={animate} />;
    case 'inbox':
      return <Inbox messages={visual.messages} file={visual.file} />;
    case 'attribution':
      return <Attribution {...visual} animate={animate} />;
    case 'custom':
      return <>{visual.node}</>;
  }
}

/* Visuals. All decorative (the card hides them from assistive tech); the card text carries the meaning. */

function useGrow(animate: boolean) {
  const reduce = useBlockReducedMotion();
  return (delay: number) =>
    animate && !reduce
      ? {
          initial: { scaleX: 0 },
          whileInView: { scaleX: 1 },
          viewport: { once: true, amount: 0.6 },
          transition: { type: 'spring' as const, stiffness: 180, damping: 26, mass: 0.9, delay },
        }
      : {};
}

/** The waterfall, re-read as a patient's message timeline from consult to six-month recall. */
function Flow({ spans, total, ticks, currentTag, animate }: { spans: BentoSpan[]; total: number; ticks: string[]; currentTag: string; animate: boolean }) {
  const grow = useGrow(animate);
  const step = 1 / (ticks.length - 1);

  return (
    <div className="w-full max-w-[680px] self-stretch rounded-[16px] border border-[color:var(--bjork-border)] bg-[var(--bjork-panel)] p-4 @xl:p-5">
      <div className="grid grid-cols-[112px_minmax(0,1fr)] gap-x-3 @md:grid-cols-[150px_minmax(0,1fr)]">
        <span />
        <div className="relative mb-2 h-4 text-[11.5px] text-[color:var(--bjork-text-soft)]">
          {ticks.map((tick, i) => (
            <span
              key={tick}
              className={cn(
                'absolute top-0 whitespace-nowrap',
                i > 0 && i < ticks.length - 1 && 'hidden @xl:block',
                i === 0 ? '' : i === ticks.length - 1 ? '-translate-x-full rtl:translate-x-full' : '-translate-x-1/2 rtl:translate-x-1/2',
              )}
              style={{ insetInlineStart: `${i * step * 100}%` }}
            >
              {tick}
            </span>
          ))}
        </div>
        {spans.map((span, index) => (
          <Fragment key={span.label}>
            <span
              className={cn(
                'truncate py-[6px] text-[12px] leading-4',
                span.current ? 'font-medium text-[color:var(--bjork-text)]' : 'text-[color:var(--bjork-text-muted)]',
              )}
            >
              {span.label}
            </span>
            <div className="relative py-[6px]">
              <div
                className="absolute inset-0 rtl:-scale-x-100"
                style={{
                  backgroundImage: 'linear-gradient(to right, var(--bjork-border) 1px, transparent 1px)',
                  backgroundSize: `${step * 100}% 100%`,
                }}
              />
              <div
                className="relative h-4"
                style={{ marginInlineStart: `${(span.start / total) * 100}%`, width: `${(span.duration / total) * 100}%` }}
              >
                <motion.div
                  {...grow(0.1 + index * 0.08)}
                  className={cn(
                    'h-full rounded-[4px] ltr:origin-left rtl:origin-right',
                    span.current
                      ? 'bg-[color:var(--bjork-accent)] shadow-[0_0_0_3px_var(--bjork-accent-soft)]'
                      : 'bg-[color:var(--bjork-text-faint)] transition-colors duration-200 group-hover/card:bg-[color:var(--bjork-text-soft)]',
                  )}
                />
                {span.current ? (
                  <span className="absolute top-1/2 ms-2 -translate-y-1/2 whitespace-nowrap rounded-full bg-[var(--bjork-accent-soft)] px-2 py-px text-[11px] font-medium text-[color:var(--bjork-accent)] [inset-inline-start:100%]">
                    {currentTag}
                  </span>
                ) : null}
              </div>
            </div>
          </Fragment>
        ))}
      </div>
    </div>
  );
}

const CHANNEL_COLOR = { whatsapp: '#25D366', messenger: '#0A7CFF', instagram: '#E1306C' } as const;

/** The alert stack, re-read as incoming patient messages, each landing in the patient's file. */
function Inbox({
  messages,
  file,
}: {
  messages: { channel: keyof typeof CHANNEL_COLOR; channelLabel: string; text: string; meta: string }[];
  file: { label: string; title: string; status: string };
}) {
  const stack = messages.slice(0, 3);
  return (
    <div className="flex w-full max-w-[320px] flex-col">
    <div className="relative h-[200px] w-full">
      {stack.map((msg, depth) => (
        <div
          key={msg.text}
          className="absolute inset-x-0 top-0 rounded-[14px] border border-[color:var(--bjork-border)] bg-[var(--bjork-surface)] p-3 shadow-[var(--bjork-shadow-menu)] transition-transform duration-500 ease-[cubic-bezier(0.23,1,0.32,1)] [transform:translateY(calc(var(--depth)*64px))_scale(calc(1-var(--depth)*0.04))] group-hover/card:[transform:translateY(calc(var(--depth)*72px))_scale(1)] motion-reduce:transition-none"
          style={{ zIndex: stack.length - depth, ['--depth' as string]: depth }}
        >
          <div className="flex items-start gap-2.5">
            <span className="mt-[5px] size-2 shrink-0 rounded-full" style={{ background: CHANNEL_COLOR[msg.channel] }} />
            <span className="min-w-0">
              <span className="block truncate text-[13px] font-medium text-[color:var(--bjork-text)]">{msg.text}</span>
              <span className="block truncate text-[11.5px] text-[color:var(--bjork-text-soft)]">
                {msg.channelLabel}, {msg.meta}
              </span>
            </span>
          </div>
        </div>
      ))}
    </div>
      <span aria-hidden className="ms-6 h-8 w-px bg-[linear-gradient(var(--bjork-border-strong),var(--bjork-accent))]" />
      <div className="flex items-center gap-3 rounded-[14px] border border-[color:var(--bjork-border)] bg-[var(--bjork-panel)] p-3">
        <span className="grid size-9 shrink-0 place-items-center rounded-[10px] bg-[var(--bjork-surface)] text-[color:var(--bjork-accent)] shadow-[var(--bjork-shadow-menu)]">
          <svg viewBox="0 0 20 20" className="size-4" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round">
            <path d="M5 2.5h6.5L15 6v11.5H5z" strokeLinejoin="round" />
            <path d="M11.5 2.5V6H15M7.5 10h5M7.5 13h3.5" />
          </svg>
        </span>
        <span className="min-w-0 flex-1">
          <span className="block text-[11.5px] text-[color:var(--bjork-text-soft)]">{file.label}</span>
          <span className="block truncate text-[13px] font-medium text-[color:var(--bjork-text)]">{file.title}</span>
        </span>
        <span className="shrink-0 rounded-full bg-[var(--bjork-accent-soft)] px-2 py-0.5 text-[11px] font-medium text-[color:var(--bjork-accent)]">
          {file.status}
        </span>
      </div>
    </div>
  );
}

/** The cost histogram, re-read as the journey from ad spend to money collected at the clinic. */
function Attribution({
  steps,
  currency,
  caption,
  animate,
}: {
  steps: { label: string; value: string; share: number }[];
  currency: string;
  caption: string;
  animate: boolean;
}) {
  const reduce = useBlockReducedMotion();
  const last = steps.length - 1;
  const play = animate && !reduce;
  return (
    <div className="w-full max-w-[520px]">
      <ol className="relative grid gap-3.5">
        <span aria-hidden className="absolute bottom-3 top-3 w-px bg-[color:var(--bjork-border)] [inset-inline-start:5px]" />
        <motion.span
          aria-hidden
          initial={play ? { scaleY: 0 } : false}
          whileInView={{ scaleY: 1 }}
          viewport={{ once: true, amount: 0.7 }}
          transition={{ duration: 1.4, ease: [0.22, 1, 0.36, 1], delay: 0.2 }}
          className="absolute bottom-3 top-3 w-px origin-top bg-[color:var(--bjork-accent)] [inset-inline-start:5px]"
        />
        {steps.map((step, i) => (
          <motion.li
            key={step.label}
            initial={play ? { opacity: 0, x: 0, y: 6 } : false}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, amount: 0.7 }}
            transition={{ duration: 0.6, ease: [0.22, 1, 0.36, 1], delay: 0.25 + i * 0.28 }}
            className={cn(
              'relative grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 ps-7',
              i === last && 'mt-1 rounded-[14px] border border-[color:var(--bjork-border)] bg-[var(--bjork-panel)] py-3 pe-4',
            )}
          >
            <span
              className={cn(
                'absolute top-1/2 size-[11px] -translate-y-1/2 rounded-full border-2 border-[color:var(--bjork-surface)] [inset-inline-start:0]',
                i === last ? 'bg-[color:var(--bjork-accent)] shadow-[0_0_0_4px_var(--bjork-accent-soft)]' : 'bg-[color:var(--bjork-text-faint)]',
              )}
            />
            <span className={cn('text-[13px]', i === last ? 'font-medium text-[color:var(--bjork-text)]' : 'text-[color:var(--bjork-text-muted)]')}>
              {step.label}
            </span>
            <span
              className={cn(
                'tabular-nums',
                i === last ? 'text-[26px] font-semibold tracking-[-0.03em] text-[color:var(--bjork-text)]' : 'text-[14px] text-[color:var(--bjork-text-medium)]',
              )}
            >
              {step.value}
              {i === 0 || i === last ? <span className="ms-1 text-[11px] font-normal text-[color:var(--bjork-text-soft)]">{currency}</span> : null}
            </span>
          </motion.li>
        ))}
      </ol>
      <p className="mt-3 ps-7 text-[11px] text-[color:var(--bjork-text-soft)]">{caption}</p>
    </div>
  );
}

export default MarketingFeatureBento;
