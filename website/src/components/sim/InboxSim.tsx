'use client';

import { AnimatePresence, motion } from 'framer-motion';
import { CalendarCheck, HandHelping } from 'lucide-react';
import { SimFrame, useSimStrings, useSimTimeline } from './engine';
import { Avatar, Bubble, ChannelTag, EASE, Mixed, Typing, useDir, type Channel } from './parts';

const T = [1000, 1000, 1800, 1300, 1000, 1500, 4800] as const;

/** Channel of each row in the conversation list; the people and messages are sample copy in content/sim-strings.ts. */
const LIST_CH: Channel[] = ['WhatsApp', 'Messenger', 'Instagram', 'WhatsApp'];
/** Index of the schedule slot the new booking lands in. */
const NEW_SLOT = 1;

export function InboxSim({ className }: { className?: string }) {
  const { ref, step } = useSimTimeline(T);
  const booked = step >= 6;
  const s = useSimStrings();
  const t = s.inbox;
  const d = useDir();
  return (
    <SimFrame title={s.frame.titles.inbox} active="inbox" className={className} label={t.label}>
      <div className="bxs-inbox" ref={ref}>
        <aside className="bxs-list">
          <div className="bxs-pane-title">
            {t.conversations} <span>{t.list.length}</span>
          </div>
          {t.list.map((c, i) => (
            <div key={c.name} className={`bxs-row${i === 0 ? ' is-on' : ''}`}>
              <Avatar name={c.name} tone={i === 0 ? 'grad' : 'tint'} />
              <div className="bxs-row-main">
                <div className="bxs-row-top">
                  <b>{c.name}</b>
                  <span>{c.time}</span>
                </div>
                <div className="bxs-row-text">
                  <Mixed>{i === 0 && booked ? t.bookedRow : c.text}</Mixed>
                </div>
                <ChannelTag ch={LIST_CH[i]} />
              </div>
            </div>
          ))}
        </aside>

        <section className="bxs-thread">
          <div className="bxs-thread-head">
            <Avatar name={t.list[0].name} tone="grad" size={32} />
            <div className="bxs-thread-who">
              <b>{t.list[0].name}</b>
              <ChannelTag ch="WhatsApp" />
            </div>
            <span className="bxs-btn is-ghost">
              <HandHelping size={14} strokeWidth={1.75} /> {t.handover}
            </span>
          </div>
          <div className="bxs-disclose">{t.disclose}</div>
          <div className="bxs-msgs">
            <div className="bxs-day">{t.today}</div>
            {step >= 0 && <Bubble side="in" meta={t.t1}>{t.m1}</Bubble>}
            <AnimatePresence initial={false}>{step === 1 && <Typing key="t1" />}</AnimatePresence>
            {step >= 2 && (
              <Bubble side="out" badge meta={t.t1}>
                {t.m2}
              </Bubble>
            )}
            {step >= 3 && <Bubble side="in" meta={t.t2}>{t.m3}</Bubble>}
            <AnimatePresence initial={false}>{step === 4 && <Typing key="t2" />}</AnimatePresence>
            {step >= 5 && (
              <Bubble side="out" badge meta={t.t2}>
                {t.m4}
              </Bubble>
            )}
            {booked && (
              <motion.div className="bxs-card bxs-booking" initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5, ease: EASE }} layout="position">
                <span className="bxs-booking-ic">
                  <CalendarCheck size={16} strokeWidth={1.75} />
                </span>
                <div>
                  <b>{t.bookingTitle}</b>
                  <span>
                    <Mixed>{t.bookingSub}</Mixed>
                  </span>
                </div>
                <em>{t.bookingFrom}</em>
              </motion.div>
            )}
          </div>
        </section>

        <aside className="bxs-sched">
          <div className="bxs-pane-title">
            {t.doctor} <span>{t.day}</span>
          </div>
          {t.slots.map((s, si) => {
            const isNew = si === NEW_SLOT;
            return (
              <div key={s.t} className="bxs-slot">
                <time>{s.t}</time>
                <div className="bxs-slot-cell">
                  {s.who && (
                    <span className="bxs-appt">
                      <b>{s.who}</b> {s.what}
                    </span>
                  )}
                  {isNew && (
                    <AnimatePresence>
                      {booked && (
                        <motion.span
                          className="bxs-appt is-new"
                          initial={{ opacity: 0, scale: 0.92, x: -12 * d }}
                          animate={{ opacity: 1, scale: 1, x: 0 }}
                          transition={{ duration: 0.55, ease: EASE }}
                        >
                          <b>{t.newAppt.who}</b> {t.newAppt.what}
                        </motion.span>
                      )}
                    </AnimatePresence>
                  )}
                </div>
              </div>
            );
          })}
        </aside>
      </div>
    </SimFrame>
  );
}
