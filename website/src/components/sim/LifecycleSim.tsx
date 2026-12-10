'use client';

import { LayoutGroup, motion } from 'framer-motion';
import { BellRing, CalendarDays, MessageCircle, Receipt, Repeat, Stethoscope } from 'lucide-react';
import type { ReactNode } from 'react';
import { SimFrame, useSimTimeline } from './engine';
import { Avatar, CountUp, EASE } from './parts';

const T = [1700, 1800, 1900, 1800, 4800] as const;

const STAGES = [
  { name: 'New lead', color: '#5E6B8C' },
  { name: 'Booked', color: '#2D74F5' },
  { name: 'In treatment', color: '#6B4EEB' },
  { name: 'Follow-up due', color: '#B26A00' },
  { name: 'Loyal patient', color: '#14275A' },
] as const;

type Entry = { icon: ReactNode; text: ReactNode; at: number };

const ENTRIES: Entry[] = [
  { at: 0, icon: <MessageCircle size={13} strokeWidth={1.75} />, text: <>First message from <b>Instagram ad</b> “Whitening offer”</> },
  { at: 1, icon: <CalendarDays size={13} strokeWidth={1.75} />, text: <>Appointment <b>Tue 10:00 AM</b></> },
  { at: 2, icon: <Stethoscope size={13} strokeWidth={1.75} />, text: <>Plan: root canal, then crown</> },
  { at: 2, icon: <Receipt size={13} strokeWidth={1.75} />, text: <>Invoice paid <b className="bxs-money">$210</b></> },
  { at: 3, icon: <BellRing size={13} strokeWidth={1.75} />, text: <>Crown reminder sent, day 14</> },
  { at: 4, icon: <Repeat size={13} strokeWidth={1.75} />, text: <>6-month check-up <b>booked</b></> },
];

function PersonCard({ step, layoutId }: { step: number; layoutId?: string }) {
  const total = step >= 4 ? 1240 : step >= 2 ? 210 : 0;
  return (
    <motion.div layoutId={layoutId} layout transition={{ duration: 0.8, ease: EASE }} className="bxs-card bxs-person" style={{ ['--stage' as string]: STAGES[step].color }}>
      <div className="bxs-person-top">
        <Avatar name="Rania K" tone="navy" size={30} />
        <div>
          <b>Rania</b>
          <span>One record</span>
        </div>
        <em className="bxs-stage-pill">{STAGES[step].name}</em>
      </div>
      <ul className="bxs-entries">
        {ENTRIES.filter((e) => e.at <= step).map((e, i) => (
          <motion.li key={i} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5, ease: EASE, delay: 0.35 }}>
            <i>{e.icon}</i>
            <span>{e.text}</span>
          </motion.li>
        ))}
      </ul>
      {total > 0 && (
        <div className="bxs-person-total">
          <span>Collected</span>
          <b className="bxs-num is-money">
            <CountUp to={total} active prefix="$" duration={0.8} />
          </b>
        </div>
      )}
    </motion.div>
  );
}

export function LifecycleSim({ className }: { className?: string }) {
  const { ref, step } = useSimTimeline(T);
  return (
    <SimFrame title="Patients" active="people" className={className} label="Simulation of one person card moving across lifecycle stages: New lead, Booked, In treatment, Follow-up due, Loyal patient, filling up with source, appointment and paid invoice. Illustrative data.">
      <div className="bxs-life" ref={ref}>
        <div className="bxs-rail" aria-hidden="true">
          <i style={{ width: `${(step / 4) * 100}%` }} />
        </div>

        <LayoutGroup id="life-board">
          <div className="bxs-board">
            {STAGES.map((s, i) => (
              <div key={s.name} className={`bxs-col${i === step ? ' is-on' : ''}${i < step ? ' is-past' : ''}`} style={{ ['--stage' as string]: s.color }}>
                <div className="bxs-col-head">
                  <i />
                  <b>{s.name}</b>
                </div>
                <div className="bxs-lane">{i === step && <PersonCard step={step} layoutId="person" />}</div>
              </div>
            ))}
          </div>
        </LayoutGroup>

        <div className="bxs-steps-narrow">
          <div className="bxs-stepper">
            {STAGES.map((s, i) => (
              <span key={s.name} className={i === step ? 'is-on' : i < step ? 'is-past' : ''} style={{ ['--stage' as string]: s.color }}>
                <i />
                {i === step && <b>{s.name}</b>}
              </span>
            ))}
          </div>
          <PersonCard step={step} />
        </div>
      </div>
    </SimFrame>
  );
}
