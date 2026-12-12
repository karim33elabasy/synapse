'use client';

import type { ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowRight, BadgeCheck, Bot, Check, CornerDownRight, FileText, GitBranch, Hourglass, Image as ImageIcon, MousePointerClick, PhoneCall, Send, ShieldCheck, Sparkles, StickyNote, Zap } from 'lucide-react';
import { SimFrame, type SideKey } from '@/components/sim/engine';
import { Avatar, Bubble, ChannelTag, Mixed, type Channel } from '@/components/sim/parts';
import { useLocale } from '@/lib/i18n';
import { VISUAL_STRINGS } from './features-visuals-strings';
import { AdsSimSlot, InboxSimSlot, LifecycleSimSlot, RecallSimSlot } from '@/components/slots';

/**
 * Small coded product views for the Features page, drawn in the same window chrome as the live
 * simulations (`SimFrame`). All names, numbers and dates are placeholders and every window carries
 * the "Illustrative" tag; nothing here is real patient data.
 */
export type VisualKey =
  | 'calendar' | 'profile' | 'chart' | 'invoice' | 'team' | 'reports'
  | 'inbox' | 'funnel' | 'workflow' | 'whatsapp' | 'lifecycle' | 'recall' | 'attribution'
  | 'assistant' | 'analysis' | 'scoring' | 'segments' | 'content';

const EASE = [0.22, 1, 0.36, 1] as const;
const BLUE = '#2d74f5';
const VIOLET = '#6b4eeb';
const NAVY = '#14275a';
const OK = '#1e8e5a';
const WARN = '#b26a00';
const GRAD = 'linear-gradient(100deg,#5b45e8 0%,#7557f2 50%,#2377f8 100%)';

/** Groups whose best visual is one of the live, self-playing product simulations. */
const LIVE: Partial<Record<VisualKey, () => ReactNode>> = {
  inbox: () => <InboxSimSlot />,
  lifecycle: () => <LifecycleSimSlot />,
  attribution: () => <AdsSimSlot />,
  recall: () => <RecallSimSlot />,
};
export const isLiveVisual = (k: string) => k in LIVE;

/** The visual for a feature group: a live simulation where one exists, otherwise a mini product view. */
export function FeatureVisual({ k, label, ai }: { k: VisualKey; label: string; ai?: boolean }) {
  const live = LIVE[k];
  if (live) {
    return (
      <div className="relative">
        {live()}
      </div>
    );
  }
  return <ProductVisual k={k} label={label} ai={ai} />;
}

/* ------------------------------------------------------------------ */
/* Parts                                                                */
/* ------------------------------------------------------------------ */

function useItem() {
  const reduce = useReducedMotion();
  return (i: number) =>
    reduce ? {} : { initial: { opacity: 0, y: 10 }, animate: { opacity: 1, y: 0 }, transition: { delay: 0.12 + i * 0.08, duration: 0.5, ease: EASE } };
}

function Win({ title, active, label, desc, children }: { title: string; active: SideKey; label: string; desc: string; children: ReactNode }) {
  return (
    <div className="fv-win">
      <style>{`.fv-win .bxs-window{aspect-ratio:auto}.fv-win .bxs-main{padding:14px}`}</style>
      <SimFrame title={title} active={active} tag={label} noSide label={`${desc} ${label}.`}>
        <div className="flex min-h-[300px] flex-col gap-2.5">{children}</div>
      </SimFrame>
    </div>
  );
}

function Row({ i, children, className = '' }: { i: number; children: ReactNode; className?: string }) {
  const item = useItem();
  return (
    <motion.div {...item(i)} className={`flex min-h-[44px] items-center gap-3 rounded-xl border border-line bg-white px-3 py-2 text-[13px] ${className}`}>
      {children}
    </motion.div>
  );
}

const Dot = ({ c }: { c: string }) => <span aria-hidden className="size-2 shrink-0 rounded-full" style={{ background: c }} />;

function Pill({ children, tone = 'muted' }: { children: ReactNode; tone?: 'muted' | 'blue' | 'ok' | 'warn' | 'violet' }) {
  const tones = {
    muted: 'border-line bg-page text-muted',
    blue: 'border-transparent bg-tint text-blue',
    ok: 'border-transparent bg-[#e7f5ee] text-success',
    warn: 'border-transparent bg-[#fbf1df] text-warn',
    violet: 'border-transparent bg-[#efebfe] text-violet',
  } as const;
  return <span className={`inline-flex shrink-0 items-center gap-1 whitespace-nowrap rounded-full border px-2 py-[3px] text-[11.5px] font-semibold ${tones[tone]}`}>{children}</span>;
}

function Bar({ w, c = BLUE, d = 0, h = 6 }: { w: number; c?: string; d?: number; h?: number }) {
  const reduce = useReducedMotion();
  return (
    <div className="w-full overflow-hidden rounded-full bg-tint" style={{ height: h }}>
      <motion.div
        className="h-full origin-left rounded-full rtl:origin-right"
        style={{ background: c, width: `${w}%` }}
        initial={reduce ? false : { scaleX: 0 }}
        animate={{ scaleX: 1 }}
        transition={{ delay: 0.3 + d, duration: 0.9, ease: EASE }}
      />
    </div>
  );
}

const Mono = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <bdi dir="ltr" className={`font-mono text-[12.5px] font-semibold tabular-nums tracking-[-0.02em] ${className}`}>{children}</bdi>
);
const Head = ({ a, b }: { a: ReactNode; b?: ReactNode }) => (
  <div className="flex items-baseline justify-between gap-3 px-1 pb-0.5 text-[13px] font-semibold text-ink">
    <span>{a}</span>
    {b && <span className="text-[12px] font-medium text-muted">{b}</span>}
  </div>
);

/* ------------------------------------------------------------------ */
/* The 18 views                                                         */
/* ------------------------------------------------------------------ */

export function ProductVisual({ k, label, ai }: { k: VisualKey; label: string; ai?: boolean }) {
  const reduce = useReducedMotion();
  const item = useItem();
  const V = VISUAL_STRINGS[useLocale()];
  const m = (x: string) => <Mixed>{x}</Mixed>;

  switch (k) {
    case 'calendar': {
      const v = V.calendar;
      const tones = ['ok', 'blue', 'muted', 'warn', 'ok'] as const;
      return (
        <Win title={v.title} active="calendar" label={label} desc={v.desc}>
          <div className="flex items-center gap-1.5 px-1">
            {v.doctors.map((d, i) => (
              <span key={d} className={`whitespace-nowrap rounded-full px-2.5 py-1 text-[12px] font-semibold ${i === 2 ? 'hidden @[400px]/bxsim:inline' : ''} ${i === 0 ? 'bg-navy text-white' : 'border border-line bg-white text-muted'}`}>{d}</span>
            ))}
            <span className="ms-auto text-[12px] font-medium text-muted">{v.day}</span>
          </div>
          {v.slots.map(([h, who, what, st], i) => (
            <Row key={h} i={i}>
              <time className="w-[58px] shrink-0 text-[12px] tabular-nums text-muted">{m(h)}</time>
              <span className="min-w-0 flex-1 truncate text-muted">
                <b className="text-ink">{who}</b> {m(what)}
              </span>
              <Pill tone={tones[i]}>{st}</Pill>
            </Row>
          ))}
        </Win>
      );
    }

    case 'profile': {
      const v = V.profile;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <motion.div {...item(0)} className="flex items-center gap-3 rounded-xl border border-line bg-white p-3">
            <Avatar name={v.avatar} tone="grad" size={40} />
            <div className="min-w-0">
              <p className="text-[14px] font-semibold text-ink">{v.name}</p>
              <p className="truncate text-[12px] text-muted">{m(v.sub)}</p>
            </div>
            <span className="ms-auto"><ChannelTag ch="Instagram" /></span>
          </motion.div>
          <div className="grid grid-cols-3 gap-2.5">
            {[FileText, StickyNote, ImageIcon].map((Icon, i) => (
              <motion.div key={i} {...item(1 + i)} className={`rounded-xl border p-3 ${i === 0 ? 'border-[#c9c2fb] bg-white shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : 'border-line bg-white'}`}>
                <span className="grid size-7 place-items-center rounded-lg bg-tint text-blue"><Icon size={14} strokeWidth={1.75} /></span>
                <p className="mt-2 text-[12.5px] font-semibold text-ink">{v.tabs[i]}</p>
              </motion.div>
            ))}
          </div>
          {v.rows.map(([a, b], i) => (
            <Row key={a} i={4 + i}>
              <span className="shrink-0 text-[12px] text-muted">{a}</span>
              <span className="ms-auto truncate text-end font-medium text-ink">{m(b)}</span>
            </Row>
          ))}
        </Win>
      );
    }

    case 'chart': {
      const v = V.chart;
      const upper = [18, 17, 16, 15, 14, 13, 12, 11, 21, 22, 23, 24, 25, 26, 27, 28];
      const lower = [48, 47, 46, 45, 44, 43, 42, 41, 31, 32, 33, 34, 35, 36, 37, 38];
      const state: Record<number, 'done' | 'pending' | 'plan'> = { 14: 'pending', 26: 'done', 36: 'plan', 46: 'done' };
      const tooth = (n: number, i: number) => {
        const s = state[n];
        return (
          <motion.span
            key={n}
            initial={reduce ? false : { opacity: 0, scale: 0.7 }}
            animate={{ opacity: 1, scale: 1 }}
            transition={{ delay: 0.1 + i * 0.025, duration: 0.4, ease: EASE }}
            className={`grid aspect-[4/5] place-items-center rounded-[7px] border text-[9.5px] font-semibold tabular-nums ${
              s === 'done' ? 'border-transparent bg-navy text-white' : s === 'pending' ? 'border-transparent text-white shadow-[0_8px_16px_-8px_rgb(91_69_232/0.8)]' : s === 'plan' ? 'border-[#e9c98a] bg-[#fbf1df] text-warn' : 'border-line bg-white text-muted'
            }`}
            style={s === 'pending' ? { background: 'linear-gradient(180deg,#5b45e8,#2377f8)' } : undefined}
          >
            {n}
          </motion.span>
        );
      };
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <div className="rounded-xl border border-line bg-white p-3">
            <div dir="ltr" className="grid grid-cols-[repeat(16,minmax(0,1fr))] gap-[3px]">{upper.map(tooth)}</div>
            <div className="my-2 h-px bg-line" />
            <div dir="ltr" className="grid grid-cols-[repeat(16,minmax(0,1fr))] gap-[3px]">{lower.map((n, i) => tooth(n, i + 16))}</div>
            <div className="mt-3 flex flex-wrap gap-x-4 gap-y-1 text-[11.5px] text-muted">
              <span className="inline-flex items-center gap-1.5"><Dot c={NAVY} />{v.legend[0]}</span>
              <span className="inline-flex items-center gap-1.5"><Dot c={VIOLET} />{v.legend[1]}</span>
              <span className="inline-flex items-center gap-1.5"><Dot c="#e0a94a" />{v.legend[2]}</span>
            </div>
          </div>
          <Head a={m(v.plan)} b={v.by} />
          <Row i={4}>
            <span className="grid size-5 place-items-center rounded-full bg-navy text-white"><Check size={11} strokeWidth={3} /></span>
            <span className="font-medium text-ink">{v.rootCanal}</span>
            <span className="ms-auto text-[12px] text-muted">{m(v.sessions)}</span>
            <Pill>{v.done}</Pill>
          </Row>
          <Row i={5} className="!border-[#c9c2fb]">
            <span className="grid size-5 place-items-center rounded-full border-2 border-violet" />
            <span className="font-medium text-ink">{v.crown}</span>
            <Pill tone="violet">{v.pending}</Pill>
          </Row>
        </Win>
      );
    }

    case 'invoice': {
      const v = V.invoice;
      return (
        <Win title={v.title} active="billing" label={label} desc={v.desc}>
          <Head a={m(v.head)} b={v.patient} />
          {v.lines.map(([a, b], i) => (
            <Row key={a} i={i}>
              <span className="font-medium text-ink">{a}</span>
              <Mono className="ms-auto text-ink">{b}</Mono>
            </Row>
          ))}
          <motion.div {...item(3)} className="mt-auto rounded-xl border border-line bg-white p-3">
            <div className="flex items-baseline justify-between text-[12px] text-muted">
              <span>{v.paid}</span>
              <span><Mono className="text-success">$265</Mono> <span className="text-muted">{v.of}</span> <Mono className="text-ink">$715</Mono></span>
            </div>
            <div className="mt-2"><Bar w={37} c={OK} h={8} /></div>
            <div className="mt-3 flex items-center justify-between gap-2">
              <span className="text-[12px] text-muted">{v.outstanding} <Mono className="text-ink">$450</Mono></span>
              <Pill tone="warn">{v.reminder}</Pill>
            </div>
          </motion.div>
        </Win>
      );
    }

    case 'team': {
      const v = V.team;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <Head a={v.head} b={m(v.users)} />
          {v.people.map(([n, shown, role, perm], i) => (
            <Row key={n} i={i}>
              <Avatar name={n} tone={i === 0 ? 'navy' : 'tint'} />
              <span className="min-w-0 flex-1">
                <b className="block truncate text-ink">{shown}</b>
                <span className="block truncate text-[12px] text-muted">{role}</span>
              </span>
              <span className="inline-flex items-center gap-1 text-[12px] font-medium text-muted">
                <ShieldCheck size={14} strokeWidth={1.75} className="text-blue" />
                {perm}
              </span>
            </Row>
          ))}
          <div className="mt-auto flex flex-wrap gap-1.5 px-1">
            {v.specs.map(x => <Pill key={x}>{x}</Pill>)}
          </div>
        </Win>
      );
    }

    case 'reports': {
      const bars = [38, 52, 44, 63, 58, 74, 86];
      const v = V.reports;
      return (
        <Win title={v.title} active="billing" label={label} desc={v.desc}>
          <div className="grid grid-cols-3 gap-2.5">
            {v.kpis.map(([a, b], i) => (
              <motion.div key={a} {...item(i)} className="rounded-xl border border-line bg-white px-3 py-2.5">
                <p className="text-[12px] text-muted">{a}</p>
                <p dir="ltr" className="font-mono text-[18px] font-semibold tracking-[-0.03em] text-ink rtl:text-end">{b}</p>
              </motion.div>
            ))}
          </div>
          <div className="flex flex-1 flex-col rounded-xl border border-line bg-white p-3">
            <Head a={v.chart} b={v.sample} />
            <div className="mt-2 flex h-[132px] items-end gap-2.5">
              {bars.map((h, i) => (
                <motion.span
                  key={i}
                  className="flex-1 origin-bottom rounded-t-md"
                  style={{ height: `${h}%`, background: i === bars.length - 1 ? 'linear-gradient(180deg,#5b45e8,#2377f8)' : '#dfe6fb' }}
                  initial={reduce ? false : { scaleY: 0 }}
                  animate={{ scaleY: 1 }}
                  transition={{ delay: 0.25 + i * 0.07, duration: 0.8, ease: EASE }}
                />
              ))}
            </div>
            <div className="mt-1.5 flex gap-2.5 border-t border-line pt-1.5">
              {v.months.map(x => <span key={x} className="min-w-0 flex-1 truncate text-center text-[11px] text-muted">{x}</span>)}
            </div>
          </div>
        </Win>
      );
    }

    case 'inbox': {
      const v = V.inbox;
      const chans: Channel[] = ['WhatsApp', 'Instagram', 'Messenger', 'Website'];
      return (
        <Win title={v.title} active="inbox" label={label} desc={v.desc}>
          <Head a={v.head} b="4" />
          {v.rows.map(([n, msg, tag], i) => (
            <Row key={n} i={i} className={i === 0 ? '!border-[#c9c2fb] shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : ''}>
              <Avatar name={n} tone={i === 0 ? 'grad' : 'tint'} />
              <span className="min-w-0 flex-1">
                <b className="block text-ink">{n}</b>
                <span className="block truncate text-[12.5px] text-muted">{msg}</span>
                <ChannelTag ch={chans[i]} />
              </span>
              <Pill tone={i === 0 ? 'violet' : 'blue'}>{tag}</Pill>
            </Row>
          ))}
        </Win>
      );
    }

    case 'funnel': {
      const v = V.funnel;
      const steps: [number, string][] = [[100, '1,240'], [72, '893'], [38, '471'], [19, '236']];
      return (
        <Win title={v.title} active="ads" label={label} desc={v.desc}>
          <div className="grid flex-1 grid-cols-1 gap-2.5 @[440px]/bxsim:grid-cols-[minmax(0,0.85fr)_minmax(0,1fr)]">
            <motion.div {...item(0)} className="flex flex-col overflow-hidden rounded-xl border border-line bg-white">
              <div className="flex items-center gap-1 border-b border-line bg-page px-2.5 py-1.5">
                <i className="size-1.5 rounded-full bg-line" /><i className="size-1.5 rounded-full bg-line" /><i className="size-1.5 rounded-full bg-line" />
                <span dir="ltr" className="ms-1.5 truncate text-[10.5px] text-muted">smilestudio.example/implants</span>
              </div>
              <div className="flex flex-1 flex-col gap-2 p-3">
                <div className="rounded-lg p-3 text-white" style={{ background: 'linear-gradient(160deg,#14275a,#2d74f5)' }}>
                  <p className="text-[10px] font-semibold uppercase tracking-[0.08em] opacity-70">{v.clinic}</p>
                  <p className="mt-1 font-display text-[14px] font-semibold leading-tight">{v.offer}</p>
                </div>
                <span className="h-7 rounded-lg border border-line bg-page px-2 text-[11px] leading-7 text-muted">{v.f1}</span>
                <span className="h-7 rounded-lg border border-line bg-page px-2 text-[11px] leading-7 text-muted">{v.f2}</span>
                <span className="mt-auto inline-flex h-8 items-center justify-center gap-1.5 rounded-lg text-[12px] font-semibold text-white" style={{ background: GRAD }}>
                  <MousePointerClick size={13} strokeWidth={2} /> {v.cta}
                </span>
              </div>
            </motion.div>
            <div className="flex flex-col gap-2 rounded-xl border border-line bg-white p-3">
              <Head a={v.head} b={m(v.source)} />
              {steps.map(([w, n], i) => (
                <motion.div key={n} {...item(1 + i)} className="grid gap-1">
                  <div className="flex justify-between gap-2 text-[12px]">
                    <span className="truncate text-ink">{v.steps[i]}</span>
                    <Mono className={i === 3 ? 'text-success' : 'text-muted'}>{n}</Mono>
                  </div>
                  <Bar w={w} d={i * 0.12} c={i === 3 ? OK : i === 0 ? NAVY : BLUE} h={8} />
                </motion.div>
              ))}
              <p className="mt-auto text-[11.5px] text-muted">{v.note}</p>
            </div>
          </div>
        </Win>
      );
    }

    case 'workflow': {
      const v = V.workflow;
      const nodes: [typeof Zap, string][] = [[Zap, VIOLET], [Hourglass, '#8a94b0'], [Send, BLUE], [GitBranch, NAVY]];
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          {ai && (
            <motion.div {...item(0)} className="rounded-xl border border-dashed border-[#b9c6f7] bg-tint/50 px-3 py-2">
              <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-blue"><Sparkles size={12} /> {v.plain}</p>
              <p className="mt-0.5 text-[13px] font-medium text-ink">{v.plainText}</p>
            </motion.div>
          )}
          <Head a={v.name} b={ai ? <span className="inline-flex items-center gap-1.5"><Dot c={WARN} />{v.draft}</span> : <span className="inline-flex items-center gap-1.5"><Dot c={OK} />{v.active}</span>} />
          <div className="relative flex flex-col gap-2.5 ps-7">
            <motion.span
              aria-hidden
              className="absolute bottom-4 start-[11px] top-4 w-[2px] origin-top rounded-full"
              style={{ background: 'linear-gradient(180deg,#5b45e8,#2377f8)' }}
              initial={reduce ? false : { scaleY: 0 }}
              animate={{ scaleY: 1 }}
              transition={{ duration: 1.3, ease: EASE, delay: 0.15 }}
            />
            {nodes.map(([Icon, c], i) => (
              <Row key={i} i={i} className="relative">
                <span aria-hidden className="absolute -start-[22px] grid size-[14px] place-items-center rounded-full border-2 border-white" style={{ background: c }} />
                <span className="grid size-7 shrink-0 place-items-center rounded-lg bg-tint" style={{ color: c }}><Icon size={14} strokeWidth={1.9} /></span>
                <span className="min-w-0">
                  <span className="block text-[11px] font-semibold uppercase tracking-[0.06em] text-muted">{v.nodes[i][0]}</span>
                  <span className="block truncate font-medium text-ink">{m(v.nodes[i][1])}</span>
                </span>
              </Row>
            ))}
            <div className="grid grid-cols-2 gap-2.5">
              <motion.div {...item(4)} className="rounded-xl border border-transparent bg-[#e7f5ee] px-3 py-2">
                <span className="flex items-center gap-1 text-[11px] font-semibold uppercase tracking-[0.06em] text-success"><CornerDownRight size={12} className="rtl:-scale-x-100" />{v.yes}</span>
                <span className="block text-[12.5px] font-medium text-ink">{v.stop}</span>
              </motion.div>
              <motion.div {...item(5)} className="rounded-xl border border-line bg-white px-3 py-2">
                <span className="flex items-center gap-1 text-[11px] font-semibold uppercase tracking-[0.06em] text-muted"><CornerDownRight size={12} className="rtl:-scale-x-100" />{v.no}</span>
                <span className="flex items-center gap-1 text-[12.5px] font-medium text-ink"><PhoneCall size={12} className="text-blue" />{v.call}</span>
              </motion.div>
            </div>
          </div>
        </Win>
      );
    }

    case 'whatsapp': {
      const v = V.whatsapp;
      return (
        <Win title={v.title} active="inbox" label={label} desc={v.desc}>
          <motion.div {...item(0)} className="flex flex-wrap items-center gap-1.5 rounded-xl border border-line bg-white p-2.5">
            <span className="text-[12px] text-muted">{v.to}</span>
            <Pill tone="blue">{v.segment}</Pill>
            <Pill tone="ok"><Check size={11} strokeWidth={3} />{v.consent}</Pill>
            <Pill>{v.template}</Pill>
          </motion.div>
          <div className="flex flex-1 flex-col gap-2.5 rounded-xl border border-line bg-white p-3">
            <Bubble side="out" signed={v.signed} meta={v.t1}>
              {v.hello} <b className="rounded bg-white/70 px-1 text-violet">{v.variable}</b>{m(v.msg)}
            </Bubble>
            <motion.div {...item(5)} className="contents">
              <Bubble side="in" meta={v.t2}>{v.reply}</Bubble>
            </motion.div>
          </div>
          <motion.p {...item(7)} className="flex items-center gap-1.5 px-1 text-[12px] font-medium text-muted">
            <ArrowRight size={13} className="text-blue rtl:-scale-x-100" /> {v.note}
          </motion.p>
        </Win>
      );
    }

    case 'lifecycle': {
      const v = V.lifecycle;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <Head a={v.head} b={v.by} />
          {v.rows.map(([a, b], i) => (
            <Row key={a} i={i}>
              <span className="w-[104px] shrink-0 text-[12px] font-semibold text-blue">{a}</span>
              <span className="min-w-0 flex-1 truncate font-medium text-ink">{b}</span>
              <span className="grid size-5 place-items-center rounded-full bg-[#e7f5ee] text-success"><Check size={11} strokeWidth={3} /></span>
            </Row>
          ))}
        </Win>
      );
    }

    case 'recall': {
      const v = V.recall;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <Head a={v.head} b={v.sample} />
          {([[86, 62], [41, 30], [128, 92]] as const).map(([n, w], i) => (
            <motion.div key={n} {...item(i)} className="rounded-xl border border-line bg-white px-3 py-2.5">
              <div className="flex justify-between text-[13px]"><span className="font-medium text-ink">{m(v.rows[i])}</span><Mono className="text-ink">{n}</Mono></div>
              <div className="mt-2"><Bar w={w} d={i * 0.1} c={i === 1 ? VIOLET : BLUE} /></div>
            </motion.div>
          ))}
          <motion.div {...item(3)} className="mt-auto flex items-center gap-2 rounded-xl bg-[#e7f5ee] px-3 py-2.5 text-[12.5px] font-medium text-success">
            <BadgeCheck size={15} /> {v.note}
          </motion.div>
        </Win>
      );
    }

    case 'attribution': {
      const v = V.attribution;
      const steps = v.steps;
      return (
        <Win title={v.title} active="ads" label={label} desc={v.desc}>
          <Head a={v.head} b={v.campaign} />
          <div className="rounded-xl border border-line bg-white px-3 py-5">
            <div className="flex items-center">
              {steps.map((x, i) => (
                <div key={x} className={`flex items-center ${i < 4 ? 'flex-1' : ''}`}>
                  <motion.span {...item(i * 1.6)} className={`grid size-9 shrink-0 place-items-center rounded-full text-[11px] font-semibold ${i === 4 ? 'bg-success text-white' : 'border border-[#c9d6fb] bg-tint text-blue'}`}>
                    {i === 4 ? <Check size={14} strokeWidth={3} /> : i + 1}
                  </motion.span>
                  {i < 4 && (
                    <motion.span className="mx-1 h-[2px] flex-1 origin-left rounded-full rtl:origin-right bg-blue/40" initial={reduce ? false : { scaleX: 0 }} animate={{ scaleX: 1 }} transition={{ delay: 0.3 + i * 0.13, duration: 0.4 }} />
                  )}
                </div>
              ))}
            </div>
            <div className="mt-2 flex justify-between text-[11.5px] font-medium text-muted">{steps.map(x => <span key={x} className="w-9 whitespace-nowrap text-center">{x}</span>)}</div>
          </div>
          {v.rows.map(([a, b], i) => (
            <Row key={a} i={6 + i}>
              <span className="text-muted">{a}</span>
              {i ? <Mono className="ms-auto text-success">{b}</Mono> : <span className="ms-auto font-medium text-ink">{m(b)}</span>}
            </Row>
          ))}
        </Win>
      );
    }

    case 'assistant': {
      const v = V.assistant;
      return (
        <Win title={v.title} active="inbox" label={label} desc={v.desc}>
          <div className="flex items-center gap-2.5 rounded-xl border border-line bg-white px-3 py-2">
            <Avatar name={v.name} tone="grad" size={30} />
            <span><b className="block text-[13px] text-ink">{v.name}</b><ChannelTag ch="Messenger" /></span>
            <span className="ms-auto inline-flex items-center gap-1 text-[12px] font-semibold text-violet"><Bot size={14} /> {v.on}</span>
          </div>
          <div className="flex flex-1 flex-col gap-2.5 rounded-xl border border-line bg-white p-3">
            <Bubble side="in" meta={v.t1}>{v.q}</Bubble>
            <motion.div {...item(5)} className="contents">
              <Bubble side="out" badge meta={v.t1}>{m(v.a)}</Bubble>
            </motion.div>
            <motion.div {...item(11)} className="contents">
              <Bubble side="in" meta={v.t2}>{v.yes}</Bubble>
            </motion.div>
          </div>
          <p className="px-1 text-[12px] text-muted">{v.note}</p>
        </Win>
      );
    }

    case 'analysis': {
      const v = V.analysis;
      const tones = ['blue', 'muted', 'warn'] as const;
      return (
        <Win title={v.title} active="inbox" label={label} desc={v.desc}>
          <motion.div {...item(0)} className="rounded-xl border border-line bg-white p-3">
            <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-violet"><Sparkles size={12} /> {v.summary}</p>
            <p className="mt-1 text-[13px] leading-relaxed text-ink">{v.summaryText}</p>
          </motion.div>
          {v.rows.map(([a, b], i) => (
            <Row key={a} i={1 + i}>
              <span className="w-[72px] shrink-0 text-[12px] text-muted">{a}</span>
              <span className="font-medium text-ink">{b}</span>
              <span className="ms-auto"><Pill tone={tones[i]}>{v.detected}</Pill></span>
            </Row>
          ))}
          <motion.div {...item(4)} className="flex items-center gap-2 rounded-xl px-3 py-2.5 text-[13px] font-semibold text-white" style={{ background: GRAD }}>
            <ArrowRight size={14} className="rtl:-scale-x-100" /> {v.next}
          </motion.div>
        </Win>
      );
    }

    case 'scoring': {
      const v = V.scoring;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <Head a={v.head} b={v.sub} />
          {([[92, VIOLET], [74, BLUE], [48, '#aab4d0']] as const).map(([w, c], i) => { const [n, what] = v.leads[i]; return (
            <motion.div key={n} {...item(i)} className={`flex items-center gap-3 rounded-xl border bg-white px-3 py-2.5 ${i === 0 ? 'border-[#c9c2fb] shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : 'border-line'}`}>
              <Avatar name={n} tone={i === 0 ? 'grad' : 'tint'} />
              <div className="min-w-0 flex-1">
                <div className="flex items-baseline justify-between gap-2 text-[13px]">
                  <span><b className="text-ink">{n}</b> <span className="text-muted">{what}</span></span>
                  <span className="font-mono text-[15px] font-semibold tracking-[-0.03em]" style={{ color: i === 2 ? '#5e6b8c' : c }}>{w}</span>
                </div>
                <div className="mt-1.5"><Bar w={w} c={c} d={i * 0.12} /></div>
              </div>
            </motion.div>
          ); })}
          <motion.p {...item(3)} className="mt-auto flex items-center gap-1.5 px-1 text-[12px] font-medium text-muted">
            <PhoneCall size={13} className="text-violet" /> {v.note}
          </motion.p>
        </Win>
      );
    }

    case 'segments': {
      const v = V.segments;
      return (
        <Win title={v.title} active="people" label={label} desc={v.desc}>
          <Head a={v.head} b={v.sub} />
          <div className="grid grid-cols-2 gap-2.5">
            {[41, 63, 86, 27, 19, 34].map((n, i) => (
              <motion.div key={i} {...item(i)} className={`rounded-xl border bg-white px-3 py-2.5 ${i === 0 ? 'border-[#c9c2fb] shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : 'border-line'}`}>
                <p className="flex items-center gap-1.5 text-[12.5px] font-medium text-ink"><BadgeCheck size={14} className="shrink-0 text-blue" /><span className="truncate">{m(v.segs[i])}</span></p>
                <p className="mt-1 text-[12px] text-muted"><Mono className="text-ink">{n}</Mono> {v.patients}</p>
              </motion.div>
            ))}
          </div>
          <motion.div {...item(6)} className="mt-auto flex items-center justify-between gap-2 rounded-xl border border-line bg-white px-3 py-2">
            <span className="truncate text-[12.5px] text-muted">{v.segs[0]}</span>
            <span className="inline-flex h-7 items-center gap-1.5 rounded-lg px-2.5 text-[12px] font-semibold text-white" style={{ background: GRAD }}><Send size={12} className="rtl:-scale-x-100" /> {v.use}</span>
          </motion.div>
        </Win>
      );
    }

    case 'content': {
      const v = V.content;
      return (
        <Win title={v.title} active="ads" label={label} desc={v.desc}>
          <motion.div {...item(0)} className="rounded-xl border border-dashed border-[#b9c6f7] bg-tint/50 p-3">
            <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-blue"><Sparkles size={12} /> {v.prompt}</p>
            <p className="mt-1 text-[13px] font-medium text-ink">{v.promptText}</p>
          </motion.div>
          <motion.div {...item(3)} className="flex-1 rounded-xl border border-line bg-white p-3">
            <div className="flex items-center gap-1.5">
              <Pill tone="violet">{v.draft}</Pill><Pill>{v.tone}</Pill>
            </div>
            <p className="mt-2 text-[13px] leading-relaxed text-ink">{v.body}</p>
          </motion.div>
          <motion.div {...item(5)} className="flex items-center justify-end gap-2">
            <span className="inline-flex h-8 items-center rounded-lg border border-line bg-white px-3 text-[12.5px] font-semibold text-ink">{v.edit}</span>
            <span className="inline-flex h-8 items-center gap-1.5 rounded-lg px-3 text-[12.5px] font-semibold text-white" style={{ background: GRAD }}><Check size={13} strokeWidth={3} /> {v.approve}</span>
          </motion.div>
        </Win>
      );
    }
  }
}
