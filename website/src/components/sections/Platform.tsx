'use client';

import { motion } from 'framer-motion';
import { BarChart3, CalendarCheck, Inbox, MessageCircle, Sparkles, WifiOff, Workflow } from 'lucide-react';
import type { ReactNode } from 'react';
import type { Dict } from '@/content';
import { SectionHeader } from '../ui/Button';
import { EASE, Stagger } from '../ui/motion';
import { SpotlightCard } from '../ui/Spotlight';

function Head({ icon, title, body }: { icon: ReactNode; title: string; body: string }) {
  return (
    <div>
      <span className="grid h-9 w-9 place-items-center rounded-xl border border-line-strong bg-white/[0.03] text-navy-300">{icon}</span>
      <h3 className="mt-5 text-xl font-semibold tracking-[-0.01em] text-fg">{title}</h3>
      <p className="mt-2 max-w-md text-[15px] leading-relaxed text-fg-2">{body}</p>
    </div>
  );
}

function LifecycleViz({ steps }: { steps: string[] }) {
  return (
    <div className="relative mt-8" dir="ltr">
      <div className="absolute inset-x-6 top-5 h-px bg-line-strong" />
      <motion.div
        className="absolute top-[17px] h-[7px] w-[7px] rounded-full bg-navy-400 shadow-[0_0_14px_#7393FF]"
        animate={{ left: ['6%', '92%'] }}
        transition={{ duration: 5, repeat: Infinity, ease: 'easeInOut', repeatType: 'reverse' }}
      />
      <ol className="relative grid grid-cols-4 gap-2">
        {steps.map((s, i) => (
          <li key={s} className="flex flex-col items-center gap-3 text-center">
            <span className="grid h-10 w-10 place-items-center rounded-full border border-line-strong bg-ink-850 text-navy-300">
              <MessageCircle className="h-4 w-4" />
            </span>
            <span className="text-[12px] text-fg-3" dir="auto">{s}</span>
            <span className="h-14 w-full rounded-xl border border-line bg-white/[0.02] p-2">
              <span className="block h-1.5 w-4/5 rounded-full bg-white/10" />
              <span className="mt-1.5 block h-1.5 rounded-full bg-white/[0.06]" style={{ width: `${55 + i * 8}%` }} />
            </span>
          </li>
        ))}
      </ol>
    </div>
  );
}

function AttributionViz({ rows }: { rows: { label: string; value: string }[] }) {
  const widths = [100, 62, 86];
  return (
    <div className="mt-8 space-y-3">
      {rows.map((r, i) => (
        <div key={r.label}>
          <div className="flex items-center justify-between text-[13px]">
            <span className="text-fg-3">{r.label}</span>
            <span className={`num ${i === 2 ? 'text-mint-400' : 'text-fg'}`} dir="ltr">{r.value}</span>
          </div>
          <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-white/[0.05]">
            <motion.div
              className={`h-full rounded-full ${i === 2 ? 'bg-mint-400' : i === 1 ? 'bg-navy-400' : 'bg-brand-500'}`}
              initial={{ width: 0 }}
              whileInView={{ width: `${widths[i]}%` }}
              viewport={{ once: true }}
              transition={{ duration: 1.3, delay: 0.2 + i * 0.2, ease: EASE }}
            />
          </div>
        </div>
      ))}
    </div>
  );
}

function InboxViz({ messages }: { messages: { ch: string; text: string }[] }) {
  return (
    <ul className="mt-8 space-y-2">
      {messages.map((m, i) => (
        <motion.li
          key={m.ch}
          className="flex items-center gap-3 rounded-2xl border border-line bg-white/[0.025] px-3 py-2.5"
          initial={{ opacity: 0, x: 12 }}
          whileInView={{ opacity: 1, x: 0 }}
          viewport={{ once: true }}
          transition={{ delay: 0.2 + i * 0.15, duration: 0.6, ease: EASE }}
        >
          <span className="w-[74px] shrink-0 rounded-full bg-navy-500/10 px-2 py-0.5 text-center text-[11px] text-navy-300" dir="ltr">{m.ch}</span>
          <span className="truncate text-[13px] text-fg-2">{m.text}</span>
        </motion.li>
      ))}
    </ul>
  );
}

function OfflineViz({ status }: { status: string }) {
  return (
    <div className="mt-8 rounded-2xl border border-line bg-white/[0.025] p-4">
      <div className="flex items-center gap-2 text-[13px] text-amber-400">
        <WifiOff className="h-4 w-4" />
        {status}
      </div>
      <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-white/[0.06]">
        <motion.div
          className="h-full w-1/3 rounded-full bg-gradient-to-r from-transparent via-navy-400 to-transparent"
          animate={{ x: ['-100%', '300%'] }}
          transition={{ duration: 2.2, repeat: Infinity, ease: 'easeInOut' }}
        />
      </div>
    </div>
  );
}

function IntelViz({ insight }: { insight: string }) {
  const bars = [38, 54, 46, 70, 62, 88, 76, 94];
  return (
    <div className="mt-8 grid items-end gap-5 sm:grid-cols-[1fr_1.2fr]">
      <div className="rounded-2xl border border-navy-500/25 bg-navy-500/[0.07] p-4">
        <div className="flex items-center gap-2 text-[12px] text-navy-300">
          <Sparkles className="h-3.5 w-3.5" /> AI
        </div>
        <p className="mt-2 text-[14px] leading-snug text-fg">{insight}</p>
      </div>
      <div className="flex h-24 items-end gap-1.5" dir="ltr">
        {bars.map((h, i) => (
          <motion.span
            key={i}
            className={`flex-1 rounded-t-md ${i === bars.length - 1 ? 'bg-mint-400' : 'bg-white/[0.09]'}`}
            initial={{ height: 0 }}
            whileInView={{ height: `${h}%` }}
            viewport={{ once: true }}
            transition={{ duration: 0.9, delay: 0.1 + i * 0.06, ease: EASE }}
          />
        ))}
      </div>
    </div>
  );
}

export function Platform({ t }: { t: Dict['platform'] }) {
  const c = t.cards;
  return (
    <section id="platform" className="section scroll-mt-20">
      <div className="container">
        <SectionHeader eyebrow={t.eyebrow} title={t.title} lead={t.lead} />
        <Stagger className="mt-14 grid gap-4 md:grid-cols-6">
          <SpotlightCard className="p-7 md:col-span-4 md:p-8">
            <Head icon={<Workflow className="h-4 w-4" />} title={c.lifecycle.title} body={c.lifecycle.body} />
            <LifecycleViz steps={c.lifecycle.steps} />
          </SpotlightCard>
          <SpotlightCard className="p-7 md:col-span-2 md:p-8">
            <Head icon={<BarChart3 className="h-4 w-4" />} title={c.attribution.title} body={c.attribution.body} />
            <AttributionViz rows={c.attribution.rows} />
          </SpotlightCard>
          <SpotlightCard className="p-7 md:col-span-3 md:p-8">
            <Head icon={<Inbox className="h-4 w-4" />} title={c.inbox.title} body={c.inbox.body} />
            <InboxViz messages={c.inbox.messages} />
          </SpotlightCard>
          <SpotlightCard className="p-7 md:col-span-3 md:p-8">
            <Head icon={<CalendarCheck className="h-4 w-4" />} title={c.clinic.title} body={c.clinic.body} />
            <ul className="mt-8 grid grid-cols-3 gap-2">
              {c.clinic.chips.map((chip) => (
                <li key={chip} className="rounded-xl border border-line bg-white/[0.025] px-3 py-3 text-center text-[13px] text-fg-2 transition-colors hover:border-navy-500/40 hover:text-fg">
                  {chip}
                </li>
              ))}
            </ul>
          </SpotlightCard>
          <SpotlightCard className="p-7 md:col-span-2 md:p-8">
            <Head icon={<WifiOff className="h-4 w-4" />} title={c.offline.title} body={c.offline.body} />
            <OfflineViz status={c.offline.status} />
          </SpotlightCard>
          <SpotlightCard className="p-7 md:col-span-4 md:p-8">
            <Head icon={<Sparkles className="h-4 w-4" />} title={c.intel.title} body={c.intel.body} />
            <IntelViz insight={c.intel.insight} />
          </SpotlightCard>
        </Stagger>
      </div>
    </section>
  );
}
