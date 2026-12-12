'use client';

import { AnimatePresence, motion } from 'framer-motion';
import { CalendarCheck, HandHelping } from 'lucide-react';
import { SimFrame, useSimTimeline } from './engine';
import { Avatar, Bubble, ChannelTag, EASE, Typing, type Channel } from './parts';

const T = [1000, 1000, 1800, 1300, 1000, 1500, 4800] as const;

const LIST: { name: string; ch: Channel; text: string; time: string }[] = [
  { name: 'Dina', ch: 'WhatsApp', text: 'How much is teeth whitening?', time: '11:04 PM' },
  { name: 'Youssef', ch: 'Messenger', text: 'Is the clinic open on Friday?', time: '10:41 PM' },
  { name: 'Hala', ch: 'Instagram', text: 'Thank you, see you on Sunday', time: '9:12 PM' },
  { name: 'Omar', ch: 'WhatsApp', text: 'Booked: check-up, Thursday 5:00 PM', time: '6:30 PM' },
];

const SLOTS = [
  { t: '9:00 AM', who: 'Hana', what: 'Check-up' },
  { t: '10:00 AM', who: '', what: '' },
  { t: '11:00 AM', who: 'Omar', what: 'Cleaning' },
  { t: '12:00 PM', who: '', what: '' },
  { t: '1:00 PM', who: 'Rami', what: 'Filling' },
];

export function InboxSim({ className }: { className?: string }) {
  const { ref, step } = useSimTimeline(T);
  const booked = step >= 6;
  return (
    <SimFrame title="Inbox" active="inbox" className={className} label="Simulation of the BondX unified inbox: a patient asks the price of teeth whitening at 11:04 PM, the automated assistant answers and offers two times, the patient picks one and a booking appears in the doctor's schedule. Illustrative data.">
      <div className="bxs-inbox" ref={ref}>
        <aside className="bxs-list">
          <div className="bxs-pane-title">
            Conversations <span>4</span>
          </div>
          {LIST.map((c, i) => (
            <div key={c.name} className={`bxs-row${i === 0 ? ' is-on' : ''}`}>
              <Avatar name={c.name} tone={i === 0 ? 'grad' : 'tint'} />
              <div className="bxs-row-main">
                <div className="bxs-row-top">
                  <b>{c.name}</b>
                  <span>{c.time}</span>
                </div>
                <div className="bxs-row-text">{i === 0 && booked ? 'Booked: Tuesday 10:00 AM' : c.text}</div>
                <ChannelTag ch={c.ch} />
              </div>
            </div>
          ))}
        </aside>

        <section className="bxs-thread">
          <div className="bxs-thread-head">
            <Avatar name="Dina" tone="grad" size={32} />
            <div className="bxs-thread-who">
              <b>Dina</b>
              <ChannelTag ch="WhatsApp" />
            </div>
            <span className="bxs-btn is-ghost">
              <HandHelping size={14} strokeWidth={1.75} /> Hand over to staff
            </span>
          </div>
          <div className="bxs-disclose">The assistant is automated and gives no medical advice. Staff can take over at any time.</div>
          <div className="bxs-msgs">
            <div className="bxs-day">Today</div>
            {step >= 0 && <Bubble side="in" meta="11:04 PM">How much is teeth whitening?</Bubble>}
            <AnimatePresence initial={false}>{step === 1 && <Typing key="t1" />}</AnimatePresence>
            {step >= 2 && (
              <Bubble side="out" badge meta="11:04 PM">
                Whitening at Smile Studio is $120 per session. I can offer Tuesday 10:00 AM or Wednesday 4:30 PM. Which suits you?
              </Bubble>
            )}
            {step >= 3 && <Bubble side="in" meta="11:05 PM">Tuesday 10:00 works.</Bubble>}
            <AnimatePresence initial={false}>{step === 4 && <Typing key="t2" />}</AnimatePresence>
            {step >= 5 && (
              <Bubble side="out" badge meta="11:05 PM">
                Done. You are booked with Dr. Lina on Tuesday at 10:00 AM. We will remind you the day before.
              </Bubble>
            )}
            {booked && (
              <motion.div className="bxs-card bxs-booking" initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5, ease: EASE }} layout="position">
                <span className="bxs-booking-ic">
                  <CalendarCheck size={16} strokeWidth={1.75} />
                </span>
                <div>
                  <b>Booking created</b>
                  <span>Teeth whitening · Tuesday 10:00 AM · Dr. Lina</span>
                </div>
                <em>From WhatsApp</em>
              </motion.div>
            )}
          </div>
        </section>

        <aside className="bxs-sched">
          <div className="bxs-pane-title">
            Dr. Lina <span>Tuesday</span>
          </div>
          {SLOTS.map((s) => {
            const isNew = s.t === '10:00 AM';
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
                          initial={{ opacity: 0, scale: 0.92, x: -12 }}
                          animate={{ opacity: 1, scale: 1, x: 0 }}
                          transition={{ duration: 0.55, ease: EASE }}
                        >
                          <b>Dina</b> Whitening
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
