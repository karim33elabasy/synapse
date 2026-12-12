'use client';

import { LayoutGroup, motion } from 'framer-motion';
import { BellRing, CalendarDays, MessageCircle, Receipt, Repeat, Stethoscope } from 'lucide-react';
import type { ReactNode } from 'react';
import { SimFrame, useSimStrings, useSimTimeline } from './engine';
import { Avatar, CountUp, EASE, Mixed } from './parts';

const T = [1700, 1800, 1900, 1800, 4800] as const;

/** Stage colours; the stage names are in content/sim-strings.ts (same order). */
const STAGES = [{ color: '#5E6B8C' }, { color: '#2D74F5' }, { color: '#6B4EEB' }, { color: '#B26A00' }, { color: '#14275A' }] as const;

type Entry = { icon: ReactNode; at: number; money?: boolean };

/** When each line of the record appears; the text of line i is life.entries[i] in content/sim-strings.ts. */
const ENTRIES: Entry[] = [
  { at: 0, icon: <MessageCircle size={13} strokeWidth={1.75} /> },
  { at: 1, icon: <CalendarDays size={13} strokeWidth={1.75} /> },
  { at: 2, icon: <Stethoscope size={13} strokeWidth={1.75} /> },
  { at: 2, icon: <Receipt size={13} strokeWidth={1.75} />, money: true },
  { at: 3, icon: <BellRing size={13} strokeWidth={1.75} /> },
  { at: 4, icon: <Repeat size={13} strokeWidth={1.75} /> },
];

function PersonCard({ step, layoutId }: { step: number; layoutId?: string }) {
  const t = useSimStrings().life;
  const total = step >= 4 ? 640 : step >= 2 ? 210 : 0;
  return (
    <motion.div layoutId={layoutId} layout transition={{ duration: 0.8, ease: EASE }} className="bxs-card bxs-person" style={{ ['--stage' as string]: STAGES[step].color }}>
      <div className="bxs-person-top">
        <Avatar name={t.avatar} tone="navy" size={30} />
        <div>
          <b>{t.name}</b>
          <span>{t.sub}</span>
        </div>
        <em className="bxs-stage-pill">{t.stages[step]}</em>
      </div>
      <ul className="bxs-entries">
        {ENTRIES.map((e, i) => ({ e, x: t.entries[i] }))
          .filter(({ e }) => e.at <= step)
          .map(({ e, x }, i) => (
            <motion.li key={i} initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5, ease: EASE, delay: 0.35 }}>
              <i>{e.icon}</i>
              <span>
                <Mixed>{x.pre}</Mixed>
                {x.b && (
                  <b className={e.money ? 'bxs-money' : undefined}>
                    <Mixed>{x.b}</Mixed>
                  </b>
                )}
                <Mixed>{x.post}</Mixed>
              </span>
            </motion.li>
          ))}
      </ul>
      {total > 0 && (
        <div className="bxs-person-total">
          <span>{t.collected}</span>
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
  const s = useSimStrings();
  const names = s.life.stages;
  return (
    <SimFrame title={s.frame.titles.patients} active="people" className={className} label={s.life.label}>
      <div className="bxs-life" ref={ref}>
        <div className="bxs-rail" aria-hidden="true">
          <i style={{ width: `${(step / 4) * 100}%` }} />
        </div>

        <LayoutGroup id="life-board">
          <div className="bxs-board">
            {STAGES.map((s, i) => (
              <div key={i} className={`bxs-col${i === step ? ' is-on' : ''}${i < step ? ' is-past' : ''}`} style={{ ['--stage' as string]: s.color }}>
                <div className="bxs-col-head">
                  <i />
                  <b>{names[i]}</b>
                </div>
                <div className="bxs-lane">{i === step && <PersonCard step={step} layoutId="person" />}</div>
              </div>
            ))}
          </div>
        </LayoutGroup>

        <div className="bxs-steps-narrow">
          <div className="bxs-stepper">
            {STAGES.map((s, i) => (
              <span key={i} className={i === step ? 'is-on' : i < step ? 'is-past' : ''} style={{ ['--stage' as string]: s.color }}>
                <i />
                {i === step && <b>{names[i]}</b>}
              </span>
            ))}
          </div>
          <PersonCard step={step} />
        </div>
      </div>
    </SimFrame>
  );
}
