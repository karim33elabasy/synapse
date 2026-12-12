'use client';

import type { ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import { ArrowRight, BadgeCheck, Bot, Check, CornerDownRight, FileText, GitBranch, Hourglass, Image as ImageIcon, MousePointerClick, PhoneCall, Send, ShieldCheck, Sparkles, StickyNote, Zap } from 'lucide-react';
import { SimFrame, type SideKey } from '@/components/sim/engine';
import { Avatar, Bubble, ChannelTag, type Channel } from '@/components/sim/parts';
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
export function FeatureVisual({ k, label, caption, ai }: { k: VisualKey; label: string; caption?: boolean; ai?: boolean }) {
  const live = LIVE[k];
  if (live) {
    return (
      <div dir="ltr" className="relative">
        {live()}
        {caption && <p className="mt-3 flex items-center justify-end gap-2 font-mono text-[11.5px] uppercase tracking-[0.08em] text-muted">
          <span aria-hidden className="size-1.5 rounded-full bg-blue" />
          <span dir="auto">{label}</span>
        </p>}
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
    <div dir="ltr" className="fv-win">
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
        className="h-full origin-left rounded-full"
        style={{ background: c, width: `${w}%` }}
        initial={reduce ? false : { scaleX: 0 }}
        animate={{ scaleX: 1 }}
        transition={{ delay: 0.3 + d, duration: 0.9, ease: EASE }}
      />
    </div>
  );
}

const Mono = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <span className={`font-mono text-[12.5px] font-semibold tabular-nums tracking-[-0.02em] ${className}`}>{children}</span>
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

  switch (k) {
    case 'calendar': {
      const slots: [string, string, string, string, 'muted' | 'blue' | 'ok' | 'warn'][] = [
        ['9:00 AM', 'Hana', 'Check-up', 'Confirmed', 'ok'],
        ['10:30 AM', 'Omar', 'Root canal · session 2', 'Arrived', 'blue'],
        ['12:00 PM', 'Mona', 'Ortho consult', 'Reminder sent', 'muted'],
        ['1:30 PM', 'Rami', 'Crown fitting', 'No-show · rebook', 'warn'],
        ['3:00 PM', 'Dina', 'Whitening', 'Confirmed', 'ok'],
      ];
      return (
        <Win title="Appointments" active="calendar" label={label} desc="Sample appointment calendar for one doctor, with a status on every visit.">
          <div className="flex items-center gap-1.5 px-1">
            {['Dr. Lina', 'Dr. Karim', 'Dr. Salma'].map((d, i) => (
              <span key={d} className={`whitespace-nowrap rounded-full px-2.5 py-1 text-[12px] font-semibold ${i === 2 ? 'hidden @[400px]/bxsim:inline' : ''} ${i === 0 ? 'bg-navy text-white' : 'border border-line bg-white text-muted'}`}>{d}</span>
            ))}
            <span className="ms-auto text-[12px] font-medium text-muted">Tuesday</span>
          </div>
          {slots.map(([h, who, what, st, tone], i) => (
            <Row key={h} i={i}>
              <time className="w-[58px] shrink-0 text-[12px] tabular-nums text-muted">{h}</time>
              <span className="min-w-0 flex-1 truncate text-muted">
                <b className="text-ink">{who}</b> {what}
              </span>
              <Pill tone={tone}>{st}</Pill>
            </Row>
          ))}
        </Win>
      );
    }

    case 'profile':
      return (
        <Win title="Patient file" active="people" label={label} desc="Sample patient file with history, notes and documents in one record.">
          <motion.div {...item(0)} className="flex items-center gap-3 rounded-xl border border-line bg-white p-3">
            <Avatar name="Sara M" tone="grad" size={40} />
            <div className="min-w-0">
              <p className="text-[14px] font-semibold text-ink">Sara M.</p>
              <p className="truncate text-[12px] text-muted">File #1042 · Patient since 2024</p>
            </div>
            <span className="ms-auto"><ChannelTag ch="Instagram" /></span>
          </motion.div>
          <div className="grid grid-cols-3 gap-2.5">
            {([['History', FileText], ['Notes', StickyNote], ['Images', ImageIcon]] as const).map(([x, Icon], i) => (
              <motion.div key={x} {...item(1 + i)} className={`rounded-xl border p-3 ${i === 0 ? 'border-[#c9c2fb] bg-white shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : 'border-line bg-white'}`}>
                <span className="grid size-7 place-items-center rounded-lg bg-tint text-blue"><Icon size={14} strokeWidth={1.75} /></span>
                <p className="mt-2 text-[12.5px] font-semibold text-ink">{x}</p>
              </motion.div>
            ))}
          </div>
          <Row i={4}>
            <span className="text-[12px] text-muted">Medical history</span>
            <span className="ms-auto text-end font-medium text-ink">No known allergies</span>
          </Row>
          <Row i={5}>
            <span className="text-[12px] text-muted">Last visit</span>
            <span className="ms-auto text-end font-medium text-ink">Scaling and polishing</span>
          </Row>
          <Row i={6}>
            <span className="text-[12px] text-muted">Clinical note</span>
            <span className="ms-auto truncate text-end font-medium text-ink">Review in 6 months · Dr. Lina</span>
          </Row>
        </Win>
      );

    case 'chart': {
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
        <Win title="Dental chart" active="people" label={label} desc="Sample dental chart with a treatment plan: a finished root canal and a crown still pending.">
          <div className="rounded-xl border border-line bg-white p-3">
            <div className="grid grid-cols-[repeat(16,minmax(0,1fr))] gap-[3px]">{upper.map(tooth)}</div>
            <div className="my-2 h-px bg-line" />
            <div className="grid grid-cols-[repeat(16,minmax(0,1fr))] gap-[3px]">{lower.map((n, i) => tooth(n, i + 16))}</div>
            <div className="mt-3 flex flex-wrap gap-x-4 gap-y-1 text-[11.5px] text-muted">
              <span className="inline-flex items-center gap-1.5"><Dot c={NAVY} />Done</span>
              <span className="inline-flex items-center gap-1.5"><Dot c={VIOLET} />In progress</span>
              <span className="inline-flex items-center gap-1.5"><Dot c="#e0a94a" />Planned</span>
            </div>
          </div>
          <Head a="Treatment plan · tooth 14" b="Set by Dr. Lina" />
          <Row i={4}>
            <span className="grid size-5 place-items-center rounded-full bg-navy text-white"><Check size={11} strokeWidth={3} /></span>
            <span className="font-medium text-ink">Root canal</span>
            <span className="ms-auto text-[12px] text-muted">2 of 2 sessions</span>
            <Pill>Done</Pill>
          </Row>
          <Row i={5} className="!border-[#c9c2fb]">
            <span className="grid size-5 place-items-center rounded-full border-2 border-violet" />
            <span className="font-medium text-ink">Crown</span>
            <Pill tone="violet">Pending · follow-up on</Pill>
          </Row>
        </Win>
      );
    }

    case 'invoice':
      return (
        <Win title="Invoices" active="billing" label={label} desc="Sample invoice with procedures, what was paid and the outstanding balance.">
          <Head a="Invoice INV-0318" b="Sara M." />
          {[['Root canal', '$240'], ['Crown (zirconia)', '$450'], ['X-ray', '$25']].map(([a, b], i) => (
            <Row key={a} i={i}>
              <span className="font-medium text-ink">{a}</span>
              <Mono className="ms-auto text-ink">{b}</Mono>
            </Row>
          ))}
          <motion.div {...item(3)} className="mt-auto rounded-xl border border-line bg-white p-3">
            <div className="flex items-baseline justify-between text-[12px] text-muted">
              <span>Paid</span>
              <span><Mono className="text-success">$265</Mono> <span className="text-muted">of</span> <Mono className="text-ink">$715</Mono></span>
            </div>
            <div className="mt-2"><Bar w={37} c={OK} h={8} /></div>
            <div className="mt-3 flex items-center justify-between gap-2">
              <span className="text-[12px] text-muted">Outstanding <Mono className="text-ink">$450</Mono></span>
              <Pill tone="warn">Reminder scheduled</Pill>
            </div>
          </motion.div>
        </Win>
      );

    case 'team':
      return (
        <Win title="Team" active="people" label={label} desc="Sample team list with a role and permissions for each user.">
          <Head a="Roles and permissions" b="4 users" />
          {[
            ['Lina A', 'Owner · Dentist', 'Full access'],
            ['Karim S', 'Orthodontist', 'Own patients'],
            ['Nour H', 'Reception', 'Bookings, payments'],
            ['Yara T', 'Marketing', 'Leads, campaigns'],
          ].map(([n, role, perm], i) => (
            <Row key={n} i={i}>
              <Avatar name={n} tone={i === 0 ? 'navy' : 'tint'} />
              <span className="min-w-0 flex-1">
                <b className="block truncate text-ink">{i < 2 ? `Dr. ${n.split(' ')[0]}` : n.split(' ')[0]}</b>
                <span className="block truncate text-[12px] text-muted">{role}</span>
              </span>
              <span className="inline-flex items-center gap-1 text-[12px] font-medium text-muted">
                <ShieldCheck size={14} strokeWidth={1.75} className="text-blue" />
                {perm}
              </span>
            </Row>
          ))}
          <div className="mt-auto flex flex-wrap gap-1.5 px-1">
            {['General', 'Orthodontics', 'Implants', 'Cosmetic'].map(x => <Pill key={x}>{x}</Pill>)}
          </div>
        </Win>
      );

    case 'reports': {
      const bars = [38, 52, 44, 63, 58, 74, 86];
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul'];
      return (
        <Win title="Reports" active="billing" label={label} desc="Sample report: collected revenue by month with leads, booking rate and show rate.">
          <div className="grid grid-cols-3 gap-2.5">
            {[['Leads', '214'], ['Booked', '61%'], ['Showed', '84%']].map(([a, b], i) => (
              <motion.div key={a} {...item(i)} className="rounded-xl border border-line bg-white px-3 py-2.5">
                <p className="text-[12px] text-muted">{a}</p>
                <p className="font-mono text-[18px] font-semibold tracking-[-0.03em] text-ink">{b}</p>
              </motion.div>
            ))}
          </div>
          <div className="flex flex-1 flex-col rounded-xl border border-line bg-white p-3">
            <Head a="Collected revenue" b="Sample months" />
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
              {months.map(m => <span key={m} className="flex-1 text-center text-[11px] text-muted">{m}</span>)}
            </div>
          </div>
        </Win>
      );
    }

    case 'inbox':
      return (
        <Win title="Inbox" active="inbox" label={label} desc="Sample unified inbox: conversations from every channel with a label and stage.">
          <Head a="Conversations" b="4" />
          {([
            ['Dina', 'WhatsApp', 'How much is an implant?', 'Implants · hot'],
            ['Hala', 'Instagram', 'Do you do aligners?', 'Ortho · new'],
            ['Youssef', 'Messenger', 'Can I come on Saturday?', 'Booking'],
            ['Mona', 'Website', 'Whitening offer form', 'Cosmetic'],
          ] as [string, Channel, string, string][]).map(([n, ch, msg, tag], i) => (
            <Row key={n} i={i} className={i === 0 ? '!border-[#c9c2fb] shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : ''}>
              <Avatar name={n} tone={i === 0 ? 'grad' : 'tint'} />
              <span className="min-w-0 flex-1">
                <b className="block text-ink">{n}</b>
                <span className="block truncate text-[12.5px] text-muted">{msg}</span>
                <ChannelTag ch={ch} />
              </span>
              <Pill tone={i === 0 ? 'violet' : 'blue'}>{tag}</Pill>
            </Row>
          ))}
        </Win>
      );

    case 'funnel': {
      const steps: [string, number, string][] = [['Ad clicks', 100, '1,240'], ['Landing page visits', 72, '893'], ['Form submitted', 38, '471'], ['Booked', 19, '236']];
      return (
        <Win title="Landing pages" active="ads" label={label} desc="Sample landing page in the clinic's identity and the funnel from ad click to booking.">
          <div className="grid flex-1 grid-cols-1 gap-2.5 @[440px]/bxsim:grid-cols-[minmax(0,0.85fr)_minmax(0,1fr)]">
            <motion.div {...item(0)} className="flex flex-col overflow-hidden rounded-xl border border-line bg-white">
              <div className="flex items-center gap-1 border-b border-line bg-page px-2.5 py-1.5">
                <i className="size-1.5 rounded-full bg-line" /><i className="size-1.5 rounded-full bg-line" /><i className="size-1.5 rounded-full bg-line" />
                <span className="ms-1.5 truncate text-[10.5px] text-muted">smilestudio.example/implants</span>
              </div>
              <div className="flex flex-1 flex-col gap-2 p-3">
                <div className="rounded-lg p-3 text-white" style={{ background: 'linear-gradient(160deg,#14275a,#2d74f5)' }}>
                  <p className="text-[10px] font-semibold uppercase tracking-[0.08em] opacity-70">Smile Studio</p>
                  <p className="mt-1 font-display text-[14px] font-semibold leading-tight">Implant consultation</p>
                </div>
                <span className="h-7 rounded-lg border border-line bg-page px-2 text-[11px] leading-7 text-muted">Name</span>
                <span className="h-7 rounded-lg border border-line bg-page px-2 text-[11px] leading-7 text-muted">WhatsApp number</span>
                <span className="mt-auto inline-flex h-8 items-center justify-center gap-1.5 rounded-lg text-[12px] font-semibold text-white" style={{ background: GRAD }}>
                  <MousePointerClick size={13} strokeWidth={2} /> Request a call
                </span>
              </div>
            </motion.div>
            <div className="flex flex-col gap-2 rounded-xl border border-line bg-white p-3">
              <Head a="Funnel" b="Source: Instagram" />
              {steps.map(([a, w, n], i) => (
                <motion.div key={a} {...item(1 + i)} className="grid gap-1">
                  <div className="flex justify-between gap-2 text-[12px]">
                    <span className="truncate text-ink">{a}</span>
                    <Mono className={i === 3 ? 'text-success' : 'text-muted'}>{n}</Mono>
                  </div>
                  <Bar w={w} d={i * 0.12} c={i === 3 ? OK : i === 0 ? NAVY : BLUE} h={8} />
                </motion.div>
              ))}
              <p className="mt-auto text-[11.5px] text-muted">Every form creates a lead with its source.</p>
            </div>
          </div>
        </Win>
      );
    }

    case 'workflow': {
      const nodes: [string, string, typeof Zap, string][] = [
        ['Trigger', 'Root canal done, crown pending', Zap, VIOLET],
        ['Wait', '3 days', Hourglass, '#8a94b0'],
        ['Send', 'WhatsApp reminder (approved template)', Send, BLUE],
        ['Branch', 'Did the patient book?', GitBranch, NAVY],
      ];
      return (
        <Win title="Workflows" active="people" label={label} desc="Sample workflow: trigger, wait, send a reminder, then stop if the patient books or assign a call if not.">
          {ai && (
            <motion.div {...item(0)} className="rounded-xl border border-dashed border-[#b9c6f7] bg-tint/50 px-3 py-2">
              <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-blue"><Sparkles size={12} /> Described in plain words</p>
              <p className="mt-0.5 text-[13px] font-medium text-ink">Follow up root canal patients who still need the crown their doctor planned</p>
            </motion.div>
          )}
          <Head a="Crown follow-up" b={ai ? <span className="inline-flex items-center gap-1.5"><Dot c={WARN} />Draft · review to activate</span> : <span className="inline-flex items-center gap-1.5"><Dot c={OK} />Active</span>} />
          <div className="relative flex flex-col gap-2.5 ps-7">
            <motion.span
              aria-hidden
              className="absolute bottom-4 start-[11px] top-4 w-[2px] origin-top rounded-full"
              style={{ background: 'linear-gradient(180deg,#5b45e8,#2377f8)' }}
              initial={reduce ? false : { scaleY: 0 }}
              animate={{ scaleY: 1 }}
              transition={{ duration: 1.3, ease: EASE, delay: 0.15 }}
            />
            {nodes.map(([a, b, Icon, c], i) => (
              <Row key={a} i={i} className="relative">
                <span aria-hidden className="absolute -start-[22px] grid size-[14px] place-items-center rounded-full border-2 border-white" style={{ background: c }} />
                <span className="grid size-7 shrink-0 place-items-center rounded-lg bg-tint" style={{ color: c }}><Icon size={14} strokeWidth={1.9} /></span>
                <span className="min-w-0">
                  <span className="block text-[11px] font-semibold uppercase tracking-[0.06em] text-muted">{a}</span>
                  <span className="block truncate font-medium text-ink">{b}</span>
                </span>
              </Row>
            ))}
            <div className="grid grid-cols-2 gap-2.5">
              <motion.div {...item(4)} className="rounded-xl border border-transparent bg-[#e7f5ee] px-3 py-2">
                <span className="flex items-center gap-1 text-[11px] font-semibold uppercase tracking-[0.06em] text-success"><CornerDownRight size={12} />Yes</span>
                <span className="block text-[12.5px] font-medium text-ink">Stop the workflow</span>
              </motion.div>
              <motion.div {...item(5)} className="rounded-xl border border-line bg-white px-3 py-2">
                <span className="flex items-center gap-1 text-[11px] font-semibold uppercase tracking-[0.06em] text-muted"><CornerDownRight size={12} />No</span>
                <span className="flex items-center gap-1 text-[12.5px] font-medium text-ink"><PhoneCall size={12} className="text-blue" />Assign a call</span>
              </motion.div>
            </div>
          </div>
        </Win>
      );
    }

    case 'whatsapp':
      return (
        <Win title="WhatsApp broadcast" active="inbox" label={label} desc="Sample WhatsApp broadcast to a consented segment; the reply lands in the inbox.">
          <motion.div {...item(0)} className="flex flex-wrap items-center gap-1.5 rounded-xl border border-line bg-white p-2.5">
            <span className="text-[12px] text-muted">To</span>
            <Pill tone="blue">Segment: check-up due</Pill>
            <Pill tone="ok"><Check size={11} strokeWidth={3} />Consent</Pill>
            <Pill>Template: recall</Pill>
          </motion.div>
          <div className="flex flex-1 flex-col gap-2.5 rounded-xl border border-line bg-white p-3">
            <Bubble side="out" signed="Smile Studio" meta="10:00 AM">
              Hello <b className="rounded bg-white/70 px-1 text-violet">{'{{first name}}'}</b>, it has been 6 months since your last check-up. Would you like us to book you a visit this week?
            </Bubble>
            <motion.div {...item(5)} className="contents">
              <Bubble side="in" meta="10:12 AM">Yes, Thursday please</Bubble>
            </motion.div>
          </div>
          <motion.p {...item(7)} className="flex items-center gap-1.5 px-1 text-[12px] font-medium text-muted">
            <ArrowRight size={13} className="text-blue" /> Reply opened as a conversation in the Inbox
          </motion.p>
        </Win>
      );

    case 'lifecycle':
      return (
        <Win title="Lifecycle messages" active="people" label={label} desc="Sample lifecycle messages for each stage of the patient journey.">
          <Head a="Journey messages" b="Sent by the clinic" />
          {[
            ['Inquiry', 'Welcome and service guide'],
            ['Booked', 'Reminder and directions'],
            ['After treatment', 'Care instructions'],
            ['Completed', 'Review request'],
          ].map(([a, b], i) => (
            <Row key={a} i={i}>
              <span className="w-[104px] shrink-0 text-[12px] font-semibold text-blue">{a}</span>
              <span className="min-w-0 flex-1 truncate font-medium text-ink">{b}</span>
              <span className="grid size-5 place-items-center rounded-full bg-[#e7f5ee] text-success"><Check size={11} strokeWidth={3} /></span>
            </Row>
          ))}
        </Win>
      );

    case 'recall':
      return (
        <Win title="Reactivation" active="people" label={label} desc="Sample reactivation lists: patients due for a check-up, with unfinished treatment or inactive.">
          <Head a="Patients to bring back" b="Sample counts" />
          {([['Check-up due (6+ months)', 86, 62], ['Unfinished treatment', 41, 30], ['Inactive 12+ months', 128, 92]] as const).map(([a, n, w], i) => (
            <motion.div key={a} {...item(i)} className="rounded-xl border border-line bg-white px-3 py-2.5">
              <div className="flex justify-between text-[13px]"><span className="font-medium text-ink">{a}</span><Mono className="text-ink">{n}</Mono></div>
              <div className="mt-2"><Bar w={w} d={i * 0.1} c={i === 1 ? VIOLET : BLUE} /></div>
            </motion.div>
          ))}
          <motion.div {...item(3)} className="mt-auto flex items-center gap-2 rounded-xl bg-[#e7f5ee] px-3 py-2.5 text-[12.5px] font-medium text-success">
            <BadgeCheck size={15} /> Returned patients are tracked one by one
          </motion.div>
        </Win>
      );

    case 'attribution': {
      const steps = ['Ad', 'Lead', 'Booked', 'Treated', 'Paid'];
      return (
        <Win title="Attribution" active="ads" label={label} desc="Sample attribution path from an ad to a collected payment.">
          <Head a="From ad to collected payment" b="Campaign: Implants" />
          <div className="rounded-xl border border-line bg-white px-3 py-5">
            <div className="flex items-center">
              {steps.map((x, i) => (
                <div key={x} className={`flex items-center ${i < 4 ? 'flex-1' : ''}`}>
                  <motion.span {...item(i * 1.6)} className={`grid size-9 shrink-0 place-items-center rounded-full text-[11px] font-semibold ${i === 4 ? 'bg-success text-white' : 'border border-[#c9d6fb] bg-tint text-blue'}`}>
                    {i === 4 ? <Check size={14} strokeWidth={3} /> : i + 1}
                  </motion.span>
                  {i < 4 && (
                    <motion.span className="mx-1 h-[2px] flex-1 origin-left rounded-full bg-blue/40" initial={reduce ? false : { scaleX: 0 }} animate={{ scaleX: 1 }} transition={{ delay: 0.3 + i * 0.13, duration: 0.4 }} />
                  )}
                </div>
              ))}
            </div>
            <div className="mt-2 flex justify-between text-[11.5px] font-medium text-muted">{steps.map(x => <span key={x} className="w-9 text-center">{x}</span>)}</div>
          </div>
          {[['Source on the lead', 'Instagram ad'], ['Collected from this campaign', '$3,150']].map(([a, b], i) => (
            <Row key={a} i={6 + i}>
              <span className="text-muted">{a}</span>
              {i ? <Mono className="ms-auto text-success">{b}</Mono> : <span className="ms-auto font-medium text-ink">{b}</span>}
            </Row>
          ))}
        </Win>
      );
    }

    case 'assistant':
      return (
        <Win title="AI Assistant" active="inbox" label={label} desc="Sample chat: the automated assistant answers a question about opening hours and offers a slot.">
          <div className="flex items-center gap-2.5 rounded-xl border border-line bg-white px-3 py-2">
            <Avatar name="Youssef" tone="grad" size={30} />
            <span><b className="block text-[13px] text-ink">Youssef</b><ChannelTag ch="Messenger" /></span>
            <span className="ms-auto inline-flex items-center gap-1 text-[12px] font-semibold text-violet"><Bot size={14} /> Assistant on</span>
          </div>
          <div className="flex flex-1 flex-col gap-2.5 rounded-xl border border-line bg-white p-3">
            <Bubble side="in" meta="11:41 PM">Are you open on Friday?</Bubble>
            <motion.div {...item(5)} className="contents">
              <Bubble side="out" badge meta="11:41 PM">We are open on Friday from 2:00 PM to 9:00 PM. Would you like the first available time?</Bubble>
            </motion.div>
            <motion.div {...item(11)} className="contents">
              <Bubble side="in" meta="11:42 PM">Yes please</Bubble>
            </motion.div>
          </div>
          <p className="px-1 text-[12px] text-muted">Automated, no medical advice. Hands over to your team when needed.</p>
        </Win>
      );

    case 'analysis':
      return (
        <Win title="Conversation analysis" active="inbox" label={label} desc="Sample conversation analysis: treatment of interest, stage, concern and suggested next step.">
          <motion.div {...item(0)} className="rounded-xl border border-line bg-white p-3">
            <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-violet"><Sparkles size={12} /> Summary</p>
            <p className="mt-1 text-[13px] leading-relaxed text-ink">Asked about implant prices twice, compared two clinics, worried about pain. Has not booked.</p>
          </motion.div>
          {([['Interest', 'Dental implants', 'blue'], ['Stage', 'Comparing prices', 'muted'], ['Concern', 'Cost and pain', 'warn']] as const).map(([a, b, tone], i) => (
            <Row key={a} i={1 + i}>
              <span className="w-[72px] shrink-0 text-[12px] text-muted">{a}</span>
              <span className="font-medium text-ink">{b}</span>
              <span className="ms-auto"><Pill tone={tone}>Detected</Pill></span>
            </Row>
          ))}
          <motion.div {...item(4)} className="flex items-center gap-2 rounded-xl px-3 py-2.5 text-[13px] font-semibold text-white" style={{ background: GRAD }}>
            <ArrowRight size={14} /> Next step: offer a consultation visit
          </motion.div>
        </Win>
      );

    case 'scoring':
      return (
        <Win title="Lead scoring" active="people" label={label} desc="Sample lead scores ranking leads by intent, with who to call first.">
          <Head a="Who to call first" b="Updates as chats continue" />
          {([['Dina', 'Implants', 92, VIOLET], ['Hala', 'Aligners', 74, BLUE], ['Mona', 'Whitening', 48, '#aab4d0']] as const).map(([n, what, w, c], i) => (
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
          ))}
          <motion.p {...item(3)} className="mt-auto flex items-center gap-1.5 px-1 text-[12px] font-medium text-muted">
            <PhoneCall size={13} className="text-violet" /> Dina is at the top of today&apos;s follow-up list
          </motion.p>
        </Win>
      );

    case 'segments':
      return (
        <Win title="Segments" active="people" label={label} desc="Sample smart segments built from records and conversations, ready to use in campaigns.">
          <Head a="Smart segments" b="Always up to date" />
          <div className="grid grid-cols-2 gap-2.5">
            {([['Crown pending', 41], ['Implant inquiry · 30 days', 63], ['Check-up due', 86], ['Ortho in progress', 27], ['High intent', 19], ['Referred patients', 34]] as const).map(([x, n], i) => (
              <motion.div key={x} {...item(i)} className={`rounded-xl border bg-white px-3 py-2.5 ${i === 0 ? 'border-[#c9c2fb] shadow-[0_10px_22px_-14px_rgb(91_69_232/0.6)]' : 'border-line'}`}>
                <p className="flex items-center gap-1.5 text-[12.5px] font-medium text-ink"><BadgeCheck size={14} className="shrink-0 text-blue" /><span className="truncate">{x}</span></p>
                <p className="mt-1 text-[12px] text-muted"><Mono className="text-ink">{n}</Mono> patients</p>
              </motion.div>
            ))}
          </div>
          <motion.div {...item(6)} className="mt-auto flex items-center justify-between gap-2 rounded-xl border border-line bg-white px-3 py-2">
            <span className="text-[12.5px] text-muted">Crown pending</span>
            <span className="inline-flex h-7 items-center gap-1.5 rounded-lg px-2.5 text-[12px] font-semibold text-white" style={{ background: GRAD }}><Send size={12} /> Use in a campaign</span>
          </motion.div>
        </Win>
      );

    case 'content':
      return (
        <Win title="AI content" active="ads" label={label} desc="Sample AI content draft: an awareness post written from a short prompt, waiting for approval.">
          <motion.div {...item(0)} className="rounded-xl border border-dashed border-[#b9c6f7] bg-tint/50 p-3">
            <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-blue"><Sparkles size={12} /> Prompt</p>
            <p className="mt-1 text-[13px] font-medium text-ink">Awareness post: why a crown after a root canal</p>
          </motion.div>
          <motion.div {...item(3)} className="flex-1 rounded-xl border border-line bg-white p-3">
            <div className="flex items-center gap-1.5">
              <Pill tone="violet">Draft</Pill><Pill>Clinic tone</Pill>
            </div>
            <p className="mt-2 text-[13px] leading-relaxed text-ink">After a root canal, a tooth can become more fragile. A crown protects it, so you can chew with confidence. Ask your dentist what suits your case.</p>
          </motion.div>
          <motion.div {...item(5)} className="flex items-center justify-end gap-2">
            <span className="inline-flex h-8 items-center rounded-lg border border-line bg-white px-3 text-[12.5px] font-semibold text-ink">Edit</span>
            <span className="inline-flex h-8 items-center gap-1.5 rounded-lg px-3 text-[12.5px] font-semibold text-white" style={{ background: GRAD }}><Check size={13} strokeWidth={3} /> Approve</span>
          </motion.div>
        </Win>
      );
  }
}
