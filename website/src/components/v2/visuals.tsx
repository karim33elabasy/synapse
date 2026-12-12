'use client';

import type { ReactNode } from 'react';
import { motion, useReducedMotion } from 'motion/react';
import {
  BadgeCheck,
  Bot,
  CalendarDays,
  CheckCircle2,
  Clock3,
  FileText,
  Filter,
  Globe,
  MessageCircle,
  Receipt,
  Send,
  ShieldCheck,
  Sparkles,
  Star,
  UserRound,
  Users,
  Wand2,
  Workflow,
  Zap,
} from 'lucide-react';
import { cn } from '@/lib/utils';
import { EASE } from './kit';

/**
 * Small coded product views. All names, numbers and dates are placeholders, labelled
 * "Illustrative"; nothing here is real patient data.
 */
export type VisualKey =
  | 'calendar' | 'profile' | 'chart' | 'invoice' | 'team' | 'reports'
  | 'inbox' | 'funnel' | 'workflow' | 'whatsapp' | 'lifecycle' | 'recall' | 'attribution'
  | 'assistant' | 'analysis' | 'scoring' | 'segments' | 'content';

const item = (i: number, reduce: boolean | null) =>
  reduce ? {} : { initial: { opacity: 0, y: 8 }, animate: { opacity: 1, y: 0 }, transition: { delay: 0.15 + i * 0.08, duration: 0.5, ease: EASE } };

function Window({ title, icon, children, label }: { title: string; icon: ReactNode; children: ReactNode; label: string }) {
  return (
    <div dir="ltr" className="bx-card relative overflow-hidden rounded-2xl text-start">
      <div className="flex items-center justify-between border-b border-line bg-page/60 px-4 py-2.5">
        <div className="flex items-center gap-2 text-[12.5px] font-medium text-ink">
          <span className="grid size-6 place-items-center rounded-md bg-accent/10 text-accent">{icon}</span>
          {title}
        </div>
        <span className="rounded-full bg-ink/5 px-2 py-0.5 text-[10.5px] text-grey">{label}</span>
      </div>
      <div className="p-4">{children}</div>
    </div>
  );
}

const Row = ({ i, children, className }: { i: number; children: ReactNode; className?: string }) => {
  const reduce = useReducedMotion();
  return (
    <motion.div {...item(i, reduce)} className={cn('flex items-center gap-3 rounded-xl border border-line bg-white px-3 py-2.5', className)}>
      {children}
    </motion.div>
  );
};

const Dot = ({ c }: { c: string }) => <span aria-hidden className="size-2 shrink-0 rounded-full" style={{ background: c }} />;
const Bar = ({ w, c = '#1b52e8', d = 0 }: { w: number; c?: string; d?: number }) => {
  const reduce = useReducedMotion();
  return (
    <div className="h-1.5 w-full overflow-hidden rounded-full bg-ink/6">
      <motion.div
        className="h-full rounded-full"
        style={{ background: c }}
        initial={reduce ? false : { width: 0 }}
        animate={{ width: `${w}%` }}
        transition={{ delay: 0.3 + d, duration: 0.9, ease: EASE }}
      />
    </div>
  );
};

export function ProductVisual({ k, label }: { k: VisualKey; label: string }) {
  const reduce = useReducedMotion();
  switch (k) {
    case 'calendar': {
      const slots = [
        ['09:00', 'Check-up', '#1b52e8', 'Confirmed'],
        ['10:30', 'Root canal · session 2', '#06215f', 'Arrived'],
        ['12:00', 'Ortho consult', '#1b52e8', 'Reminder sent'],
        ['13:30', 'Crown fitting', '#e3192c', 'No-show → rebook'],
        ['15:00', 'Whitening', '#12b886', 'Confirmed'],
      ];
      return (
        <Window title="Appointments · Today" icon={<CalendarDays className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {slots.map(([h, what, c, st], i) => (
              <Row key={h} i={i}>
                <span className="w-11 font-mono text-[11.5px] text-grey">{h}</span>
                <Dot c={c} />
                <span className="flex-1 truncate text-[13px] text-ink">{what}</span>
                <span className={cn('rounded-full px-2 py-0.5 text-[10.5px]', st.includes('No-show') ? 'bg-brand/10 text-brand' : 'bg-ink/5 text-grey')}>{st}</span>
              </Row>
            ))}
          </div>
        </Window>
      );
    }
    case 'profile':
      return (
        <Window title="Patient #1042" icon={<UserRound className="size-3.5" />} label={label}>
          <div className="flex items-center gap-3">
            <span className="grid size-11 place-items-center rounded-full bg-accent/10 text-[14px] font-semibold text-accent">P</span>
            <div>
              <p className="text-[14px] font-medium text-ink">Patient #1042</p>
              <p className="text-[12px] text-grey">Since 2024 · Source: Instagram ad</p>
            </div>
          </div>
          <div className="mt-4 grid grid-cols-3 gap-2">
            {['History', 'Notes', 'Files'].map((x, i) => (
              <motion.div key={x} {...item(i, reduce)} className="rounded-xl border border-line p-2.5 text-center">
                <FileText className="mx-auto size-4 text-accent" />
                <p className="mt-1 text-[11.5px] text-grey">{x}</p>
              </motion.div>
            ))}
          </div>
          <div className="mt-3 grid gap-2">
            <Row i={3}>
              <span className="text-[12px] text-grey">Medical history</span>
              <span className="ms-auto text-[12px] text-ink">No allergies · Hypertension</span>
            </Row>
            <Row i={4}>
              <span className="text-[12px] text-grey">Last visit</span>
              <span className="ms-auto text-[12px] text-ink">Scaling & polishing</span>
            </Row>
          </div>
        </Window>
      );
    case 'chart': {
      const teeth = Array.from({ length: 16 }, (_, i) => i);
      const state = (i: number) => (i === 4 ? 'done' : i === 5 ? 'pending' : i === 11 ? 'plan' : '');
      return (
        <Window title="Dental chart · Treatment plan" icon={<FileText className="size-3.5" />} label={label}>
          <div className="grid grid-cols-8 gap-1.5">
            {teeth.map(i => (
              <motion.div
                key={i}
                {...item(i * 0.4, reduce)}
                className={cn(
                  'grid h-9 place-items-center rounded-lg border text-[10px]',
                  state(i) === 'done' && 'border-accent bg-accent text-white',
                  state(i) === 'pending' && 'border-brand bg-brand/10 text-brand',
                  state(i) === 'plan' && 'border-amber-400 bg-amber-50 text-amber-700',
                  !state(i) && 'border-line text-grey',
                )}
              >
                {i < 8 ? 18 - i : 21 + (i - 8)}
              </motion.div>
            ))}
          </div>
          <div className="mt-4 grid gap-2">
            <Row i={2}>
              <Dot c="#1b52e8" /> <span className="text-[12.5px] text-ink">14 · Root canal</span>
              <span className="ms-auto text-[11px] text-grey">Done</span>
            </Row>
            <Row i={3}>
              <Dot c="#e3192c" /> <span className="text-[12.5px] text-ink">14 · Crown</span>
              <span className="ms-auto text-[11px] text-brand">Pending → follow-up</span>
            </Row>
          </div>
        </Window>
      );
    }
    case 'invoice':
      return (
        <Window title="Invoice INV-0318" icon={<Receipt className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['Root canal', '2,400'],
              ['Crown (zirconia)', '4,500'],
              ['X-ray', '250'],
            ].map(([a, b], i) => (
              <Row key={a} i={i}>
                <span className="text-[13px] text-ink">{a}</span>
                <span className="ms-auto font-mono text-[12.5px] text-ink">{b}</span>
              </Row>
            ))}
          </div>
          <div className="mt-4 rounded-xl bg-page p-3">
            <div className="flex justify-between text-[12px] text-grey">
              <span>Paid</span>
              <span className="font-mono">2,650 / 7,150 EGP</span>
            </div>
            <div className="mt-2">
              <Bar w={37} c="#12b886" />
            </div>
            <p className="mt-2 text-[11.5px] text-brand">Outstanding balance · reminder scheduled</p>
          </div>
        </Window>
      );
    case 'team':
      return (
        <Window title="Team & permissions" icon={<Users className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['Dr. A · Owner', 'Full access'],
              ['Dr. B · Orthodontist', 'Own patients'],
              ['Reception', 'Bookings, payments'],
              ['Marketing', 'Leads, campaigns'],
            ].map(([a, b], i) => (
              <Row key={a} i={i}>
                <span className="grid size-7 place-items-center rounded-full bg-ink/5 text-[11px] text-ink">{a[0] === 'D' ? a.slice(4, 5) : a[0]}</span>
                <span className="text-[13px] text-ink">{a}</span>
                <span className="ms-auto inline-flex items-center gap-1 text-[11px] text-grey">
                  <ShieldCheck className="size-3.5 text-accent" />
                  {b}
                </span>
              </Row>
            ))}
          </div>
        </Window>
      );
    case 'reports': {
      const bars = [38, 52, 44, 63, 58, 74, 81];
      return (
        <Window title="Revenue & growth" icon={<Zap className="size-3.5" />} label={label}>
          <div className="flex h-36 items-end gap-2.5">
            {bars.map((h, i) => (
              <motion.div
                key={i}
                className="flex-1 rounded-t-md bg-accent/80"
                style={{ background: i === bars.length - 1 ? '#1b52e8' : 'rgb(27 82 232 / 0.25)' }}
                initial={reduce ? false : { height: 0 }}
                animate={{ height: `${h}%` }}
                transition={{ delay: 0.2 + i * 0.07, duration: 0.8, ease: EASE }}
              />
            ))}
          </div>
          <div className="mt-3 grid grid-cols-3 gap-2 text-center">
            {[
              ['Leads', '214'],
              ['Booked', '61%'],
              ['Collected', '↑'],
            ].map(([a, b]) => (
              <div key={a} className="rounded-xl border border-line py-2">
                <p className="font-mono text-[14px] text-ink">{b}</p>
                <p className="text-[11px] text-grey">{a}</p>
              </div>
            ))}
          </div>
        </Window>
      );
    }
    case 'inbox':
      return (
        <Window title="Smart Inbox" icon={<MessageCircle className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['WhatsApp', 'How much is an implant?', 'Implants · hot', '#12b886'],
              ['Instagram', 'Do you do aligners?', 'Ortho · new', '#e3192c'],
              ['Messenger', 'Can I come Saturday?', 'Booking', '#1b52e8'],
              ['Website', 'Whitening offer form', 'Cosmetic', '#06215f'],
            ].map(([src, msg, tag, c], i) => (
              <Row key={msg} i={i}>
                <Dot c={c} />
                <div className="min-w-0 flex-1">
                  <p className="text-[11px] text-grey">{src}</p>
                  <p className="truncate text-[13px] text-ink">{msg}</p>
                </div>
                <span className="rounded-full bg-accent/10 px-2 py-0.5 text-[10.5px] text-accent">{tag}</span>
              </Row>
            ))}
          </div>
        </Window>
      );
    case 'funnel': {
      const steps = [
        ['Ad viewers', 100],
        ['Landing page', 64],
        ['Form submitted', 34],
        ['Booked', 18],
      ] as const;
      return (
        <Window title="Implant offer funnel" icon={<Filter className="size-3.5" />} label={label}>
          <div className="grid gap-2.5">
            {steps.map(([a, w], i) => (
              <div key={a} className="grid gap-1">
                <div className="flex justify-between text-[12px]">
                  <span className="text-ink">{a}</span>
                  <Globe className="size-3.5 text-grey" />
                </div>
                <Bar w={w} d={i * 0.1} c={i === steps.length - 1 ? '#12b886' : '#1b52e8'} />
              </div>
            ))}
          </div>
        </Window>
      );
    }
    case 'workflow':
      return (
        <Window title="Workflow · Crown follow-up" icon={<Workflow className="size-3.5" />} label={label}>
          <div className="relative grid gap-2 ps-4">
            <span aria-hidden className="absolute top-3 bottom-3 start-[7px] w-px bg-accent/30" />
            {[
              ['Trigger', 'Root canal done, crown pending'],
              ['Wait', '3 days'],
              ['Send', 'WhatsApp reminder (approved template)'],
              ['If booked', 'Stop the flow'],
              ['Else', 'Assign call to reception'],
            ].map(([a, b], i) => (
              <Row key={a} i={i} className="relative">
                <span aria-hidden className="absolute -start-[13px] size-2.5 rounded-full border-2 border-white bg-accent" />
                <span className="w-16 text-[11px] font-medium text-accent">{a}</span>
                <span className="text-[12.5px] text-ink">{b}</span>
              </Row>
            ))}
          </div>
        </Window>
      );
    case 'whatsapp':
      return (
        <Window title="WhatsApp broadcast" icon={<Send className="size-3.5" />} label={label}>
          <div className="rounded-xl bg-[#efeae2] p-3">
            <motion.div {...item(0, reduce)} className="max-w-[85%] rounded-xl rounded-ss-sm bg-white px-3 py-2 text-[12.5px] leading-relaxed text-ink shadow-sm">
              Hello, it has been 6 months since your last check-up. Would you like us to book you a visit this week?
            </motion.div>
            <motion.div {...item(2, reduce)} className="ms-auto mt-2 max-w-[60%] rounded-xl rounded-se-sm bg-[#dcf8c6] px-3 py-2 text-[12.5px] text-ink shadow-sm">
              Yes, Thursday please
            </motion.div>
          </div>
          <div className="mt-3 flex flex-wrap gap-1.5">
            {['Segment: recall due', 'Consent ✓', 'Replies → Inbox'].map(x => (
              <span key={x} className="rounded-full bg-ink/5 px-2 py-1 text-[11px] text-grey">
                {x}
              </span>
            ))}
          </div>
        </Window>
      );
    case 'lifecycle':
      return (
        <Window title="Lifecycle messages" icon={<Sparkles className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['Inquiry', 'Welcome + service guide'],
              ['Booked', 'Reminder + directions'],
              ['After treatment', 'Care instructions'],
              ['Completed', 'Review request'],
            ].map(([a, b], i) => (
              <Row key={a} i={i}>
                <span className="w-24 text-[11.5px] font-medium text-accent">{a}</span>
                <span className="text-[12.5px] text-ink">{b}</span>
                <CheckCircle2 className="ms-auto size-4 text-mint" />
              </Row>
            ))}
          </div>
        </Window>
      );
    case 'recall':
      return (
        <Window title="Reactivation" icon={<Clock3 className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['Check-up due (6+ months)', 86],
              ['Unfinished treatment', 41],
              ['Inactive 12+ months', 128],
            ].map(([a, n], i) => (
              <Row key={a as string} i={i}>
                <span className="text-[12.5px] text-ink">{a}</span>
                <span className="ms-auto font-mono text-[12.5px] text-ink">{n}</span>
              </Row>
            ))}
          </div>
          <div className="mt-3 rounded-xl bg-[#ecfaf4] p-3 text-[12px] text-[#0b6b4d]">Returned this month: tracked per patient</div>
        </Window>
      );
    case 'attribution':
      return (
        <Window title="From ad to payment" icon={<Zap className="size-3.5" />} label={label}>
          <div className="flex items-center justify-between gap-1">
            {['Ad', 'Lead', 'Booked', 'Treated', 'Paid'].map((x, i) => (
              <div key={x} className="flex flex-1 items-center">
                <motion.span
                  {...item(i, reduce)}
                  className={cn('grid size-9 shrink-0 place-items-center rounded-full border text-[10px]', i === 4 ? 'border-mint bg-mint text-white' : 'border-accent/40 bg-white text-accent')}
                >
                  {i + 1}
                </motion.span>
                {i < 4 && <span className="mx-1 h-px flex-1 bg-accent/30" />}
              </div>
            ))}
          </div>
          <div className="mt-2 flex justify-between text-[10.5px] text-grey">
            {['Ad', 'Lead', 'Booked', 'Treated', 'Paid'].map(x => (
              <span key={x}>{x}</span>
            ))}
          </div>
          <div className="mt-4 grid gap-2">
            <Row i={5}>
              <span className="text-[12.5px] text-ink">Campaign · Implants</span>
              <span className="ms-auto font-mono text-[12px] text-[#0b8a63]">Collected</span>
            </Row>
          </div>
        </Window>
      );
    case 'assistant':
      return (
        <Window title="AI Assistant" icon={<Bot className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            <motion.div {...item(0, reduce)} className="max-w-[80%] rounded-xl rounded-ss-sm bg-page px-3 py-2 text-[12.5px] text-ink">
              Are you open on Friday?
            </motion.div>
            <motion.div {...item(1.5, reduce)} className="ms-auto max-w-[85%] rounded-xl rounded-se-sm bg-accent px-3 py-2 text-[12.5px] text-white">
              We are open Friday 2–9 pm. Would you like the first available slot?
            </motion.div>
            <motion.div {...item(3, reduce)} className="inline-flex items-center gap-1.5 text-[11px] text-grey">
              <Bot className="size-3.5 text-accent" /> Hands over to reception when needed
            </motion.div>
          </div>
        </Window>
      );
    case 'analysis':
      return (
        <Window title="Conversation analysis" icon={<Sparkles className="size-3.5" />} label={label}>
          <div className="grid gap-2">
            {[
              ['Interest', 'Dental implants'],
              ['Stage', 'Comparing prices'],
              ['Concern', 'Cost & pain'],
              ['Next step', 'Offer a free consultation'],
            ].map(([a, b], i) => (
              <Row key={a} i={i}>
                <span className="w-20 text-[11.5px] text-grey">{a}</span>
                <span className="text-[13px] font-medium text-ink">{b}</span>
              </Row>
            ))}
          </div>
        </Window>
      );
    case 'scoring':
      return (
        <Window title="Lead scoring" icon={<Star className="size-3.5" />} label={label}>
          <div className="grid gap-2.5">
            {[
              ['Lead #2231 · Implants', 92, '#12b886'],
              ['Lead #2219 · Aligners', 74, '#1b52e8'],
              ['Lead #2207 · Whitening', 48, '#c6cddb'],
            ].map(([a, w, c], i) => (
              <div key={a as string} className="grid gap-1">
                <div className="flex justify-between text-[12px]">
                  <span className="text-ink">{a}</span>
                  <span className="font-mono text-grey">{w}</span>
                </div>
                <Bar w={w as number} c={c as string} d={i * 0.1} />
              </div>
            ))}
          </div>
        </Window>
      );
    case 'segments':
      return (
        <Window title="Smart segments" icon={<Users className="size-3.5" />} label={label}>
          <div className="flex flex-wrap gap-2">
            {['Crown pending', 'Implant inquiry · 30 days', 'Check-up due', 'Ortho in progress', 'High intent', 'Referred patients'].map((x, i) => (
              <motion.span key={x} {...item(i, reduce)} className="inline-flex items-center gap-1.5 rounded-full border border-line bg-white px-3 py-1.5 text-[12px] text-ink">
                <BadgeCheck className="size-3.5 text-accent" />
                {x}
              </motion.span>
            ))}
          </div>
        </Window>
      );
    case 'content':
      return (
        <Window title="AI content" icon={<Wand2 className="size-3.5" />} label={label}>
          <div className="rounded-xl border border-dashed border-accent/40 bg-accent/[0.03] p-3">
            <p className="text-[11px] text-accent">Prompt</p>
            <p className="text-[12.5px] text-ink">Awareness post: why a crown after a root canal</p>
          </div>
          <motion.div {...item(2, reduce)} className="mt-3 rounded-xl border border-line p-3 text-[12.5px] leading-relaxed text-ink">
            After a root canal, a tooth becomes more fragile. A crown protects it, so you can chew with confidence for years…
          </motion.div>
          <div className="mt-2 flex gap-1.5">
            {['Edit', 'Clinic tone', 'Approve'].map(x => (
              <span key={x} className="rounded-full bg-ink/5 px-2 py-1 text-[11px] text-grey">
                {x}
              </span>
            ))}
          </div>
        </Window>
      );
  }
}
